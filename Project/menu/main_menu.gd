extends Control

# The title screen, and the game's main scene. It picks the mode to play (see GameMode)
# and shows each mode's records. Continue goes on with the story from the first floor that
# isn't cleared yet. The Story page starts a new game or selects a floor: Select floor lists
# every floor, locked until the one before it is cleared, with the fewest turns of each
# cleared one. High scores shows the best speedruns and hardcore runs, this device's or
# every player's online (see the Online autoload), and the story's fewest turns on each floor.
#
# A text the menu puts together (like "Continue: floor 2, Open office") is translated when
# it is made, so a change of language builds the menu again (see rebuild).

const INTRO := preload("res://intro/intro.tscn")
const BACKDROP := preload("res://art/title_backdrop.png")
const TEXT_COLOR := Color(1.0, 0.93, 0.62)
const OUTLINE_COLOR := Color(0.07, 0.07, 0.1)
const FLOOR_COLUMNS := 5
const FLOOR_BUTTON := Vector2(196, 66)
const SCORE_ROW_HEIGHT := 22
const SCORE_FONT_SIZE := 15
# The high score tables: each one's columns, and the width of each column.
const SCORE_TABS: Array[String] = [SaveData.SPEEDRUN, SaveData.HARDCORE, "story"]
const SCORE_WIDTHS: Array[int] = [44, 220, 110, 90, 130]
const STORY_WIDTHS: Array[int] = [44, 330, 220]

var story_mode: GameMode = App.MODES.story
var stages := story_mode.stages()
var main_box: VBoxContainer
var main_screen: Control
var floors_screen: Control
# The page of one mode: what it is, its records, and how to start it.
var mode_screen: Control
var mode_title: Label
var mode_text: Label
var mode_record: Label
var mode_buttons: VBoxContainer
var continue_button: Button
var floors_panel: PanelContainer
var floor_grid: GridContainer
var progress_label: Label
var scores_screen: Control
var score_tab_buttons: Dictionary[String, Button] = {}
var score_header: HBoxContainer
var score_rows: VBoxContainer
# The switch between this device's runs and everyone's online, and which one is shown.
var score_places: HBoxContainer
var score_place_buttons: Dictionary[bool, Button] = {}
var scores_online := false
# Counts the tables shown, so an online table that arrives after another was asked for is
# dropped.
var scores_shown := 0


func _ready() -> void:
	SaveData.ensure_loaded()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	build()
	show_main()
	App.language_changed.connect(rebuild)
	# Runs that couldn't be sent before.
	Online.send_unsent()


func build() -> void:
	add_backdrop()
	add_title()
	add_main_buttons()
	add_mode_panel()
	add_floors_panel()
	add_scores_panel()
	add_footer()


# Builds the menu again in the new language, on the same page. The windows over it (like
# the settings) stay open.
func rebuild() -> void:
	var page := "main"
	if mode_screen.visible:
		page = mode_title.get_meta("mode")
	elif floors_screen.visible:
		page = "floors"
	elif scores_screen.visible:
		page = "scores"
	var tab: String = scores_screen.get_meta("tab", SaveData.SPEEDRUN)
	for child in get_children():
		if child is Control:
			remove_child(child)
			child.queue_free()
	build()
	if page == "floors":
		show_floors()
	elif page == "scores":
		show_scores(tab)
	elif page != "main":
		show_mode(App.MODES[page])
	else:
		show_main()


# ---- Building the screen ----

func add_backdrop() -> void:
	var backdrop := TextureRect.new()
	backdrop.texture = BACKDROP
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)


func add_title() -> void:
	var title := outlined_label("Kela-rotta", 84, 18) # The name of the game: not translated.
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 26
	add_child(title)
	var tagline := outlined_label(tr("2060. Kela owns the world. Joona wants it back."), 22, 8)
	tagline.add_theme_color_override("font_color", Color.WHITE)
	tagline.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tagline.offset_top = 138
	add_child(tagline)


func outlined_label(text: String, font_size: int, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", outline)
	return label


# A panel centered below the title.
func centered_panel() -> PanelContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 180
	center.offset_bottom = -40
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	return panel


func margin(around: Control, size := 20) -> Control:
	var box := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		box.add_theme_constant_override("margin_" + side, size)
	box.add_child(around)
	return box


func add_main_buttons() -> void:
	main_box = VBoxContainer.new()
	main_box.add_theme_constant_override("separation", 10)
	main_box.custom_minimum_size.x = 340
	var panel := centered_panel()
	panel.add_child(margin(main_box))
	main_screen = panel.get_parent()
	continue_button = add_button(main_box, tr("Continue"), continue_game)
	for mode in App.MODES.values():
		add_button(main_box, tr(mode.title), show_mode.bind(mode))
	# The rest two to a row.
	var pair := button_pair()
	add_button(pair, tr("High scores"), show_scores)
	add_button(pair, tr("How to play"), open_intro)
	pair = button_pair()
	add_button(pair, tr("Settings"), open_settings)
	if App.can_quit():
		add_button(pair, tr("Quit"), get_tree().quit)


func button_pair() -> HBoxContainer:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 10)
	main_box.add_child(pair)
	return pair


func add_button(parent: Container, text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(on_pressed)
	if parent is HBoxContainer:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button


func add_mode_panel() -> void:
	var panel := centered_panel()
	mode_screen = panel.get_parent()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	rows.custom_minimum_size.x = 420
	panel.add_child(margin(rows, 24))
	mode_title = Label.new()
	mode_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_title.add_theme_font_size_override("font_size", 30)
	rows.add_child(mode_title)
	mode_text = Label.new()
	mode_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(mode_text)
	mode_record = Label.new()
	mode_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_record.add_theme_color_override("font_color", TEXT_COLOR)
	rows.add_child(mode_record)
	mode_buttons = VBoxContainer.new()
	mode_buttons.add_theme_constant_override("separation", 10)
	rows.add_child(mode_buttons)


func add_floors_panel() -> void:
	floors_panel = centered_panel()
	floors_screen = floors_panel.get_parent()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	floors_panel.add_child(margin(rows))
	var heading := Label.new()
	heading.text = tr("Select floor")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 26)
	rows.add_child(heading)
	# Up to three rows of floors show at once; more scroll.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var floor_rows := ceili(stages.size() / float(FLOOR_COLUMNS))
	var shown_rows := clampi(floor_rows, 1, 3)
	scroll.custom_minimum_size = Vector2(FLOOR_COLUMNS * (FLOOR_BUTTON.x + 10) - 10, shown_rows * (FLOOR_BUTTON.y + 10) - 10)
	if floor_rows > shown_rows:
		scroll.custom_minimum_size.x += 14
	rows.add_child(scroll)
	floor_grid = GridContainer.new()
	floor_grid.columns = FLOOR_COLUMNS
	floor_grid.add_theme_constant_override("h_separation", 10)
	floor_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(floor_grid)
	var back := add_button(rows, tr("Back"), show_mode.bind(story_mode))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 200
	back.shortcut = action_shortcut("ui_cancel")


# The high scores: a tab for each table, the table, and Back. The table keeps its height
# whichever tab is shown, and scrolls if it is longer.
func add_scores_panel() -> void:
	var panel := centered_panel()
	scores_screen = panel.get_parent()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	panel.add_child(margin(rows, 14))
	var heading := Label.new()
	heading.text = tr("High scores")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 24)
	rows.add_child(heading)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	rows.add_child(tabs)
	for tab in SCORE_TABS:
		var title: String = App.MODES[tab].title
		var button := add_button(tabs, tr(title), show_scores.bind(tab))
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(150, 36)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		score_tab_buttons[tab] = button
	# This device or online, for the speedrun and hardcore tables. The row keeps its height
	# on the story tab, which has no online table, so the table doesn't move.
	score_places = HBoxContainer.new()
	score_places.alignment = BoxContainer.ALIGNMENT_CENTER
	score_places.add_theme_constant_override("separation", 6)
	score_places.custom_minimum_size.y = 30
	score_places.visible = Online.available()
	rows.add_child(score_places)
	for online in [false, true]:
		var button := add_button(score_places, tr("Online") if online else tr("This device"), show_scores_from.bind(online))
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(130, 30)
		button.add_theme_font_size_override("font_size", 15)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		score_place_buttons[online] = button
	score_header = HBoxContainer.new()
	rows.add_child(score_header)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# A row fewer on a touch screen, where the buttons are taller.
	var shown_rows := SaveData.HIGH_SCORES - (1 if App.has_touch() else 0)
	scroll.custom_minimum_size = Vector2(score_width() + 14, shown_rows * SCORE_ROW_HEIGHT)
	rows.add_child(scroll)
	score_rows = VBoxContainer.new()
	score_rows.add_theme_constant_override("separation", 0)
	scroll.add_child(score_rows)
	var back := add_button(rows, tr("Back"), show_main)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 200
	back.shortcut = action_shortcut("ui_cancel")


static func score_width() -> int:
	var width := 0
	for column in SCORE_WIDTHS:
		width += column
	return width


func add_footer() -> void:
	progress_label = outlined_label("", 16, 6)
	progress_label.add_theme_color_override("font_color", Color.WHITE)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	progress_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	progress_label.offset_left = 20
	progress_label.offset_top = -36
	progress_label.offset_right = 400
	progress_label.offset_bottom = -12
	add_child(progress_label)
	var keys := outlined_label("" if App.is_mobile() else tr("F11: full screen"), 16, 6)
	keys.add_theme_color_override("font_color", Color.WHITE)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	keys.offset_left = -400
	keys.offset_top = -36
	keys.offset_right = -20
	keys.offset_bottom = -12
	add_child(keys)


static func action_shortcut(action: String) -> Shortcut:
	var event := InputEventAction.new()
	event.action = action
	var shortcut := Shortcut.new()
	shortcut.events = [event]
	return shortcut


# ---- What is shown ----

func show_main() -> void:
	floors_screen.hide()
	mode_screen.hide()
	scores_screen.hide()
	main_screen.show()
	var next := SaveData.next_floor(stages)
	continue_button.visible = SaveData.cleared_count(stages) > 0 and next != -1
	if continue_button.visible:
		continue_button.text = tr("Continue: floor %d, %s") % [next + 1, StageList.stage_title(stages[next])]
	progress_label.text = tr("Story: %d of %d floors cleared") % [SaveData.cleared_count(stages), stages.size()]
	if SaveData.cleared_count(stages) == stages.size() and not stages.is_empty():
		progress_label.text = tr("Story: all floors cleared. Kela is taken apart!")
	focus_first(main_box)


# The mode's page: what it is, its records, and its buttons.
func show_mode(mode: GameMode) -> void:
	main_screen.hide()
	floors_screen.hide()
	scores_screen.hide()
	mode_screen.show()
	mode_title.text = tr(mode.title)
	mode_title.set_meta("mode", mode.id)
	mode_text.text = tr(mode.description)
	mode_record.text = record_text(mode)
	mode_record.visible = mode_record.text != ""
	for old in mode_buttons.get_children():
		mode_buttons.remove_child(old)
		old.queue_free()
	if mode.floor_select:
		add_button(mode_buttons, tr("New game"), App.play.bind(mode, 0))
		add_button(mode_buttons, tr("Select floor"), show_floors)
	else:
		add_button(mode_buttons, tr("Start"), App.play.bind(mode, 0))
	var back := add_button(mode_buttons, tr("Back"), show_main)
	back.shortcut = action_shortcut("ui_cancel")
	focus_first(mode_buttons)


func record_text(mode: GameMode) -> String:
	var count := mode.stages().size()
	if mode.timed:
		return tr("Best run: %s") % SaveData.clock(SaveData.speedrun_best) if SaveData.speedrun_best > 0 else tr("No completed runs yet.")
	if mode.loss_ends_run:
		var text := tr("Record: %d of %d floors in one run.") % [SaveData.hardcore_best, count]
		if SaveData.hardcore_wins > 0:
			text += " " + tr_n("Completed %d time.", "Completed %d times.", SaveData.hardcore_wins) % SaveData.hardcore_wins
		return text
	return tr("%d of %d floors cleared.") % [SaveData.cleared_count(stages), count]


func show_floors() -> void:
	main_screen.hide()
	mode_screen.hide()
	scores_screen.hide()
	floors_screen.show()
	fill_floor_grid()
	var next := SaveData.next_floor(stages)
	focus_later.call_deferred(floor_grid.get_child(maxi(next, 0)))


# One button per floor: its number and name, and the fewest turns it was cleared in.
func fill_floor_grid() -> void:
	for old in floor_grid.get_children():
		floor_grid.remove_child(old)
		old.queue_free()
	for index in stages.size():
		var stage := stages[index]
		var button := Button.new()
		button.custom_minimum_size = FLOOR_BUTTON
		var state := tr("Locked")
		if SaveData.is_cleared(stage):
			state = tr_n("Cleared in %d turn", "Cleared in %d turns", SaveData.best(stage)) % SaveData.best(stage)
		elif SaveData.is_unlocked(stages, index):
			state = tr("Not cleared yet")
		button.text = "%d. %s\n%s" % [index + 1, StageList.stage_title(stage), state]
		button.disabled = not SaveData.is_unlocked(stages, index)
		button.pressed.connect(App.play.bind(story_mode, index))
		floor_grid.add_child(button)


# ---- High scores ----

func show_scores(tab: String = SaveData.SPEEDRUN) -> void:
	main_screen.hide()
	mode_screen.hide()
	floors_screen.hide()
	scores_screen.show()
	scores_screen.set_meta("tab", tab)
	for each in score_tab_buttons:
		score_tab_buttons[each].set_pressed_no_signal(each == tab)
	scores_shown += 1
	clear_scores(score_header)
	clear_scores(score_rows)
	for online in score_place_buttons:
		score_place_buttons[online].set_pressed_no_signal(online == scores_online)
		score_place_buttons[online].visible = tab != "story"
	if tab == "story":
		fill_story_scores()
	elif scores_online and Online.available():
		fill_online_scores(tab)
	else:
		fill_run_scores(tab)
	focus_later.call_deferred(score_tab_buttons[tab])


# Switches between this device's runs and everyone's online, on the same tab.
func show_scores_from(online: bool) -> void:
	scores_online = online
	show_scores(scores_screen.get_meta("tab", SaveData.SPEEDRUN))
	focus_later.call_deferred(score_place_buttons[online])


func clear_scores(parent: Container) -> void:
	for row in parent.get_children():
		parent.remove_child(row)
		row.queue_free()


# The best runs of a mode on this device: place, name, what was done, and when.
func fill_run_scores(tab: String) -> void:
	add_run_header(tab)
	var list := SaveData.scores(tab)
	for place in list.size():
		add_run_row(tab, place, list[place])
	if list.is_empty():
		add_note_row(tr("No scores yet."))


# The best runs of a mode online, once they arrive. This device's runs are highlighted.
func fill_online_scores(tab: String) -> void:
	add_run_header(tab)
	add_note_row(tr("Loading..."))
	var asked := scores_shown
	var list = await Online.best(tab)
	if asked != scores_shown or not is_instance_valid(score_rows) or not scores_screen.visible:
		return
	clear_scores(score_rows)
	if list == null:
		add_note_row(tr("The online high scores can't be reached right now."))
		return
	for place in list.size():
		add_run_row(tab, place, list[place], Online.is_mine(list[place]))
	if list.is_empty():
		add_note_row(tr("No scores yet."))


func add_run_header(tab: String) -> void:
	var done := tr("Time") if tab == SaveData.SPEEDRUN else tr("Floors")
	add_score_row(score_header, ["#", tr("Name"), done, tr("Turns"), tr("Date")], true)


func add_run_row(tab: String, place: int, score: Dictionary, mine := false) -> void:
	var done := SaveData.clock(score.seconds) if tab == SaveData.SPEEDRUN else str(score.floors)
	var turns := str(score.turns) if score.turns >= 0 else "-"
	add_score_row(score_rows, [str(place + 1), score.name, done, turns, score.date], false, SCORE_WIDTHS, mine)


# The story's fewest turns on each floor, and their sum once every floor is cleared.
func fill_story_scores() -> void:
	add_score_row(score_header, ["#", tr("Floor"), tr("Turns")], true, STORY_WIDTHS)
	var total := 0
	for index in stages.size():
		var best := SaveData.best(stages[index])
		total += best
		add_score_row(score_rows, [str(index + 1), StageList.stage_title(stages[index]), str(best) if best > 0 else "-"], false, STORY_WIDTHS)
	if SaveData.cleared_count(stages) == stages.size():
		add_score_row(score_rows, ["", tr("Total"), str(total)], true, STORY_WIDTHS)


# One row of a table: a cell for each column. A heading's cells are dimmer, and a
# highlighted row is in the title's color.
func add_score_row(parent: Container, cells: Array, heading := false, widths := SCORE_WIDTHS, highlight := false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	for column in cells.size():
		var cell := Label.new()
		# The texts come translated already; a name typed in is not to be.
		cell.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		cell.text = cells[column]
		cell.custom_minimum_size = Vector2(widths[column], SCORE_ROW_HEIGHT)
		cell.clip_text = true
		cell.add_theme_font_size_override("font_size", SCORE_FONT_SIZE)
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if column == 1 else HORIZONTAL_ALIGNMENT_CENTER
		if heading:
			cell.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		elif highlight:
			cell.add_theme_color_override("font_color", TEXT_COLOR)
		row.add_child(cell)
	parent.add_child(row)


func add_note_row(text: String) -> void:
	var note := Label.new()
	note.text = text
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.custom_minimum_size = Vector2(score_width(), SCORE_ROW_HEIGHT * 2)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	score_rows.add_child(note)


func focus_first(box: Container) -> void:
	for button in box.get_children():
		if button is Button and button.visible:
			focus_later.call_deferred(button)
			return


# Focuses the button, called deferred: unless the menu was put together again (in another
# language) by then and the button taken out.
func focus_later(button: Control) -> void:
	if is_instance_valid(button) and button.is_inside_tree():
		button.grab_focus()


func continue_game() -> void:
	App.play(story_mode, maxi(SaveData.next_floor(stages), 0))


# In the phone app the back button on the title screen closes the game.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and main_screen.visible and App.is_mobile() and not App.is_web():
		get_tree().quit()


# ---- Windows over the menu ----

func open_intro() -> void:
	var intro: Intro = INTRO.instantiate()
	add_child(intro)
	await intro.closed
	SaveData.intro_seen = true
	SaveData.save()
	focus_first(main_box)


func open_settings() -> void:
	var settings := Dialog.new("Settings")
	settings.add_content(SettingsPanel.new())
	settings.add_button("Reset progress", confirm_reset)
	settings.add_button("Back", settings.close, "ui_cancel")
	settings.closed.connect(settings.queue_free)
	settings.closed.connect(show_main)
	add_child(settings)
	settings.open()


func confirm_reset() -> void:
	var question := Dialog.new("Reset progress?", "All cleared floors, best turn counts, records and high scores will be erased. Your settings will be kept.")
	question.layer = 6
	question.add_button("Keep my progress", question.close, "ui_cancel")
	question.add_button("Reset", func():
		SaveData.reset_progress()
		question.close())
	question.closed.connect(question.queue_free)
	add_child(question)
	question.open()
