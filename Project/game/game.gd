extends Node2D

# The game: plays the floors of the mode the main menu chose (App.mode), from the floor it
# chose (App.start_floor), one after another. What happens between floors depends on the
# mode (see GameMode):
#   Story     the floor's story is told before and after it, and its coworker can be talked
#             to. Clearing a floor shows how many turns it took. Being caught offers to take
#             the losing turn back or to start the floor again.
#   Speedrun  a clock runs; a cleared floor goes straight on to the next. Being caught
#             starts the floor again, and the clock keeps running.
#   Hardcore  being caught ends the run; the next one starts from floor 1. No restarts.
# A finished speedrun, and a hardcore run once it ends, goes into the mode's high scores if
# it is good enough; the end of the run then asks for the player's name (see SaveData).
# R starts the floor again (where the mode allows it) and Escape pauses. The How to play
# pages open before the first floor the first time the game is played.

const INTRO := preload("res://intro/intro.tscn")

@onready var floor_label: Label = $Hud/FloorLabel
@onready var turn_label: Label = $Hud/TurnLabel
@onready var clock_label: Label = $Hud/ClockLabel
@onready var restart_button: Button = %RestartButton
@onready var menu_button: Button = %MenuButton

# Seconds between the end of a combat and its result.
var pause := 0.6
var mode: GameMode
var stages: Array[PackedScene] = []
# Which of `stages` is being played.
var stage := 0
var arena: Arena
# The floor's story in story mode; null otherwise or if the floor has none.
var story: FloorStory
# Whether the How to play pages may open before the first floor (they do once).
var show_intro := true
# The window over the game: a floor's result or the pause menu. null if none is open.
var dialog: Dialog
# The dialogue being told; null if none.
var dialogue: DialogueBox
# The speedrun's clock, in seconds, and whether it is running.
var run_time := 0.0
var clock_running := false
# The turns taken on the floors cleared so far in this run.
var run_turns := 0


func _ready() -> void:
	restart_button.pressed.connect(restart)
	menu_button.pressed.connect(open_pause_menu)
	mode = App.mode
	stages = mode.stages()
	restart_button.visible = mode.can_restart
	clock_label.visible = mode.timed
	if stages.is_empty():
		floor_label.text = tr("This mode has no floors to play. Check the stage list.")
		return
	stage = clampi(App.start_floor, 0, stages.size() - 1)
	SaveData.ensure_loaded()
	App.language_changed.connect(_on_language_changed)
	if show_intro and not SaveData.intro_seen:
		await open_intro().closed
		SaveData.intro_seen = true
		SaveData.save()
	start_stage()


func open_intro() -> Intro:
	var intro: Intro = INTRO.instantiate()
	intro.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(intro)
	return intro


# Starts the floor. Its story is told when it is entered, not when it is started again.
func start_stage(again := false) -> void:
	close_dialog()
	if arena:
		arena.queue_free()
	arena = stages[stage].instantiate()
	arena.has_story = mode.story
	arena.introduces_pieces = mode.introduces_pieces
	arena.combat_finished.connect(_on_combat_finished)
	arena.turn_ended.connect(update_hud)
	arena.taken_back.connect(update_hud)
	arena.talked.connect(_on_talked)
	add_child(arena)
	update_hud()
	story = FloorStory.of(stages[stage]) if mode.story else null
	if mode.timed:
		clock_running = true
	if story and not again:
		tell(story.before)


func update_hud() -> void:
	floor_label.text = tr("Floor %d of %d: %s") % [stage + 1, stages.size(), StageList.stage_title(stages[stage])]
	turn_label.text = tr("Turn %d") % (arena.turns_taken + 1)
	if mode.story and SaveData.best(stages[stage]) > 0:
		turn_label.text += "   " + tr_n("(best: %d turn)", "(best: %d turns)", SaveData.best(stages[stage])) % SaveData.best(stages[stage])
	elif mode.timed and SaveData.speedrun_best > 0:
		turn_label.text += "   " + tr("(best run: %s)") % SaveData.clock(SaveData.speedrun_best)
	elif mode.loss_ends_run and SaveData.hardcore_best > 0:
		turn_label.text += "   " + tr_n("(record: %d floor)", "(record: %d floors)", SaveData.hardcore_best) % SaveData.hardcore_best
	clock_label.text = SaveData.clock(run_time)


# The clock runs only while the game isn't paused: this isn't called then.
func _process(delta: float) -> void:
	if clock_running:
		run_time += delta
		clock_label.text = SaveData.clock(run_time)


# ---- The story ----

# Tells the dialogue over the game and waits until it is over. Nothing to tell: no wait.
func tell(text: String) -> void:
	if FloorStory.parse(text).is_empty():
		return
	if dialogue:
		dialogue.close()
	var box := DialogueBox.new(text)
	dialogue = box
	add_child(box)
	await box.finished
	if dialogue == box:
		dialogue = null


func _on_talked(_npc: Npc) -> void:
	if story:
		tell(story.coworker)


# ---- The end of a floor ----

func _on_combat_finished(won: bool) -> void:
	App.sound("cleared" if won else "caught")
	var finished := arena
	await get_tree().create_timer(pause).timeout
	# The player may have taken the turn back or started again meanwhile.
	if arena != finished or not arena.finished:
		return
	if won:
		floor_cleared()
	else:
		caught()


func is_last_floor() -> bool:
	return stage == stages.size() - 1


func floor_cleared() -> void:
	run_turns += arena.turns_taken
	if mode.timed:
		if is_last_floor():
			speedrun_finished()
		else:
			next_floor()
		return
	var turns := arena.turns_taken
	var how := arena.end_text + " " + tr_n("Cleared in %d turn.", "Cleared in %d turns.", turns) % turns
	if mode.story:
		var old_best := SaveData.best(stages[stage])
		var new_best := SaveData.record_clear(stages[stage], turns)
		if new_best and old_best > 0:
			how += " " + tr("New personal best!")
		elif not new_best:
			how += " " + tr("Your best is %d.") % old_best
	if story:
		var cleared := arena
		await tell(story.after)
		if arena != cleared:
			return
	if is_last_floor():
		game_won(how)
		return
	var result := open_dialog(tr("Floor cleared!"), how)
	result.add_button(tr("Next floor"), next_floor, "ui_accept")
	if mode.can_restart:
		result.add_button(tr("Replay floor (R)"), restart, "restart")
	result.add_button(tr("Main menu"), App.open_menu)


# The last floor is cleared.
func game_won(how: String) -> void:
	App.sound("victory")
	var place := -1
	if mode.loss_ends_run:
		SaveData.record_hardcore(stages.size(), true)
		place = SaveData.add_hardcore_score(stages.size(), run_turns)
		how += "\n\n" + tr("Every floor in a single run, without being caught once. Hardcore cleared!")
	else:
		how += "\n\n" + tr("Joona reached the Owner, switched off the virus and gave Kela back to the people.")
	var ending := open_dialog(tr("Kela is taken apart!"), how)
	add_name_entry(ending, SaveData.HARDCORE, place)
	if mode.loss_ends_run:
		send_online(ending, SaveData.HARDCORE, stages.size())
	ending.add_button(tr("Main menu"), App.open_menu, "ui_accept")
	if mode.loss_ends_run:
		ending.add_button(tr("New run"), start_over)
	else:
		ending.add_button(tr("Replay this floor"), restart, "restart")


func speedrun_finished() -> void:
	clock_running = false
	App.sound("victory")
	var old_best := SaveData.speedrun_best
	var new_best := SaveData.record_speedrun(run_time)
	var place := SaveData.add_speedrun_score(run_time, stages.size(), run_turns)
	var how := tr_n("%d floor in %s.", "%d floors in %s.", stages.size()) % [stages.size(), SaveData.clock(run_time)]
	if new_best and old_best > 0:
		how += " " + tr("New personal best!")
	elif not new_best:
		how += " " + tr("Your best is %s.") % SaveData.clock(old_best)
	var result := open_dialog(tr("Speedrun complete!"), how)
	add_name_entry(result, SaveData.SPEEDRUN, place)
	send_online(result, SaveData.SPEEDRUN, stages.size(), run_time)
	result.add_button(tr("Run again"), start_over, "ui_accept")
	result.add_button(tr("Main menu"), App.open_menu)


func caught() -> void:
	if mode.loss_ends_run:
		var record := SaveData.record_hardcore(stage, false)
		var place := SaveData.add_hardcore_score(stage, run_turns)
		var how := arena.end_text + " " + tr("The run is over. You cleared %d of %d floors.") % [stage, stages.size()]
		how += " " + (tr("New record!") if record else tr("Your record is %d.") % SaveData.hardcore_best)
		var over := open_dialog(tr("Caught!"), how)
		add_name_entry(over, SaveData.HARDCORE, place)
		send_online(over, SaveData.HARDCORE, stage)
		over.add_button(tr("Start over from floor 1"), start_over, "ui_accept")
		over.add_button(tr("Main menu"), App.open_menu)
		return
	var can_take_back := mode.can_take_back and arena.can_take_back()
	var next := tr("Restart the floor.")
	if can_take_back:
		next = tr("Undo your last turn, or restart the floor.")
	elif mode.timed:
		next = tr("Restart the floor, or restart the whole speedrun.")
	var result := open_dialog(tr("Caught!"), arena.end_text + " " + next)
	if can_take_back:
		result.add_button(tr("Undo last turn"), take_back)
	result.add_button(tr("Restart floor (R)"), restart, "restart")
	if mode.timed:
		result.add_button(tr("Restart speedrun"), start_over)
	result.add_button(tr("Main menu"), App.open_menu)


func next_floor() -> void:
	stage = mini(stage + 1, stages.size() - 1)
	start_stage()


# A new run from the first floor, with the clock back at 0.
func start_over() -> void:
	stage = 0
	run_time = 0.0
	run_turns = 0
	start_stage()


# A run that made the high scores: says its place, and asks whose it is. The name typed is
# saved as it is typed. Nothing if the run didn't make it (place -1).
func add_name_entry(result: Dialog, table: String, place: int) -> void:
	if place < 0:
		return
	result.text_label.text += "\n\n" + tr("New high score: #%d!") % (place + 1)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = tr("Name")
	row.add_child(label)
	var field := LineEdit.new()
	field.name = "NameField"
	field.text = SaveData.scores(table)[place].name
	field.max_length = SaveData.NAME_LENGTH
	field.custom_minimum_size.x = 200
	field.select_all_on_focus = true
	field.text_changed.connect(func(text: String): SaveData.rename_score(table, place, text))
	# Enter takes the keyboard back to the buttons.
	field.text_submitted.connect(func(_text: String): result.focus_first())
	row.add_child(field)
	result.add_content(row)


# Sends a finished run to the online high scores (see the Online autoload) once its window
# closes, under the name typed in it. A hardcore run that cleared no floor isn't sent.
func send_online(result: Dialog, table: String, floors: int, seconds := 0.0) -> void:
	if floors <= 0:
		return
	var turns := run_turns
	var date := SaveData.today()
	result.tree_exiting.connect(func(): Online.send(table, SaveData.score_of(SaveData.player_name, floors, turns, seconds, date)))


# ---- Take back, restart, pause ----

# Story mode only: the turn that lost the floor is taken back.
func take_back() -> void:
	if arena and mode.can_take_back and arena.can_take_back() and not get_tree().paused:
		close_dialog()
		arena.take_back()


func restart() -> void:
	if arena and mode.can_restart:
		start_stage(true)


func open_pause_menu() -> void:
	if arena == null or dialog:
		return
	var menu := open_dialog(tr("Paused"), floor_label.text)
	get_tree().paused = true
	# No planning on a stopped clock.
	if mode.timed:
		arena.hide()
	menu.add_button(tr("Resume"), close_dialog, "ui_cancel")
	if mode.can_restart:
		menu.add_button(tr("Restart floor"), restart)
	if mode.timed:
		menu.add_button(tr("Restart speedrun"), start_over)
	menu.add_button(tr("How to play"), func(): show_over(menu, open_intro().closed))
	menu.add_button(tr("Settings"), func(): show_over(menu, open_settings().closed))
	menu.add_button(tr("Main menu"), App.open_menu)
	if not App.is_mobile():
		menu.add_button(tr("Quit game"), get_tree().quit)


# Hides the menu until the window over it closes, then gives it back the focus. If the
# language changed meanwhile, the menu comes back in the new one.
func show_over(menu: Dialog, over_closed: Signal) -> void:
	menu.hide()
	var language := SaveData.language
	await over_closed
	if is_instance_valid(menu) and menu == dialog:
		if language == SaveData.language:
			menu.open()
		else:
			dialog = null
			menu.queue_free()
			open_pause_menu()


# The texts put together in the old language are put together again.
func _on_language_changed() -> void:
	if arena:
		update_hud()
		arena.view.refresh()


func open_settings() -> Dialog:
	var settings := Dialog.new("Settings")
	settings.layer = 6
	settings.add_content(SettingsPanel.new())
	settings.add_button("Back", settings.close, "ui_cancel")
	settings.closed.connect(settings.queue_free)
	add_child(settings)
	settings.open()
	return settings


func open_dialog(title: String, text: String) -> Dialog:
	close_dialog()
	dialog = Dialog.new(title, text)
	add_child(dialog)
	dialog.open.call_deferred()
	return dialog


func close_dialog() -> void:
	if dialog:
		dialog.queue_free()
		dialog = null
	get_tree().paused = false
	if arena:
		arena.show()


func _unhandled_input(event: InputEvent) -> void:
	if arena == null or dialog:
		return
	if event.is_action_pressed("ui_cancel"):
		open_pause_menu()
	elif event.is_action_pressed("restart") and mode.can_restart:
		restart()
	else:
		return
	get_viewport().set_input_as_handled()
