extends Node2D

# The game: plays the stages one after another, from the floor the main menu chose
# (App.start_floor). Clearing a floor shows how many turns it took and goes on to the next;
# being caught offers to take the last turn back or to try the floor again. Z takes a turn
# back at any time, R starts the floor again and Escape pauses.
# The stages and their order come from stages/stage_list.tres, which the Combat stages dock
# edits. The How to play pages open before the first floor the first time the game is played.

const INTRO := preload("res://intro/intro.tscn")

@onready var floor_label: Label = $Hud/FloorLabel
@onready var turn_label: Label = $Hud/TurnLabel
@onready var undo_button: Button = %UndoButton
@onready var restart_button: Button = %RestartButton
@onready var menu_button: Button = %MenuButton

# Seconds between the end of a combat and its result.
var pause := 0.6
var stages := StageList.load_list().playable()
# Which of `stages` is being played.
var stage := 0
var arena: Arena
# Whether the How to play pages may open before the first floor (they do once).
var show_intro := true
# The window over the game: a floor's result or the pause menu. null if none is open.
var dialog: Dialog


func _ready() -> void:
	undo_button.pressed.connect(undo)
	restart_button.pressed.connect(restart)
	menu_button.pressed.connect(open_pause_menu)
	if stages.is_empty():
		floor_label.text = "No stage is turned on in the stage list."
		return
	stage = clampi(App.start_floor, 0, stages.size() - 1)
	SaveData.ensure_loaded()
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


func start_stage() -> void:
	close_dialog()
	if arena:
		arena.queue_free()
	arena = stages[stage].instantiate()
	arena.combat_finished.connect(_on_combat_finished)
	arena.turn_ended.connect(update_hud)
	arena.undone.connect(update_hud)
	add_child(arena)
	update_hud()


func update_hud() -> void:
	floor_label.text = "Floor %d of %d: %s" % [stage + 1, stages.size(), StageList.stage_title(stages[stage])]
	var best := SaveData.best(stages[stage])
	turn_label.text = "Turn %d" % (arena.turns_taken + 1)
	if best > 0:
		turn_label.text += "   (best: %d turns)" % best
	undo_button.disabled = not arena.can_undo()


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


func floor_cleared() -> void:
	var turns := arena.turns_taken
	var old_best := SaveData.best(stages[stage])
	var new_best := SaveData.record_clear(stages[stage], turns)
	var how := "%s Cleared in %d %s." % [arena.end_text, turns, "turn" if turns == 1 else "turns"]
	if new_best and old_best > 0:
		how += " A new best!"
	elif not new_best:
		how += " Your best is %d." % old_best
	if stage == stages.size() - 1:
		App.sound("victory")
		var ending := open_dialog("You got the job!", how + "\n\nYou made it through every floor of the office. Kela has nothing more to ask of you.")
		ending.add_button("Main menu", App.open_menu, "ui_accept")
		ending.add_button("Play this floor again", restart, "restart")
		return
	var result := open_dialog("Floor cleared!", how)
	result.add_button("Next floor", next_floor, "ui_accept")
	result.add_button("Play it again (R)", restart, "restart")
	result.add_button("Main menu", App.open_menu)


func caught() -> void:
	var result := open_dialog("Caught!", arena.end_text + " Take your last turn back, or start the floor again.")
	result.add_button("Undo last turn (Z)", undo, "undo")
	result.add_button("Start again (R)", restart, "restart")
	result.add_button("Main menu", App.open_menu)


func next_floor() -> void:
	stage = mini(stage + 1, stages.size() - 1)
	start_stage()


# ---- Undo, restart, pause ----

func undo() -> void:
	if arena and arena.can_undo() and not get_tree().paused:
		close_dialog()
		arena.undo()


func restart() -> void:
	if arena:
		start_stage()


func open_pause_menu() -> void:
	if arena == null or dialog:
		return
	var menu := open_dialog("Paused", floor_label.text)
	get_tree().paused = true
	menu.add_button("Resume", close_dialog, "ui_cancel")
	menu.add_button("Start the floor again", restart)
	menu.add_button("How to play", func(): show_over(menu, open_intro().closed))
	menu.add_button("Settings", func(): show_over(menu, open_settings().closed))
	menu.add_button("Main menu", App.open_menu)
	menu.add_button("Quit game", get_tree().quit)


# Hides the menu until the window over it closes, then gives it back the focus.
func show_over(menu: Dialog, over_closed: Signal) -> void:
	menu.hide()
	await over_closed
	if is_instance_valid(menu) and menu == dialog:
		menu.open()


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


func _unhandled_input(event: InputEvent) -> void:
	if arena == null or dialog:
		return
	if event.is_action_pressed("ui_cancel"):
		open_pause_menu()
	elif event.is_action_pressed("undo"):
		undo()
	elif event.is_action_pressed("restart"):
		restart()
	else:
		return
	get_viewport().set_input_as_handled()
