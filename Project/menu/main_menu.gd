extends Control

# The title screen, and the game's main scene. Continue goes on from the first floor that
# isn't cleared yet; New game starts from the first floor; Select floor lists every floor,
# locked until the one before it is cleared, with the fewest turns of each cleared one.

const INTRO := preload("res://intro/intro.tscn")
const BACKDROP := preload("res://art/title_backdrop.png")
const TEXT_COLOR := Color(1.0, 0.93, 0.62)
const OUTLINE_COLOR := Color(0.07, 0.07, 0.1)
const FLOOR_COLUMNS := 5
const FLOOR_BUTTON := Vector2(196, 66)

var stages := StageList.load_list().playable()
var main_box: VBoxContainer
var main_screen: Control
var floors_screen: Control
var continue_button: Button
var floors_panel: PanelContainer
var floor_grid: GridContainer
var progress_label: Label


func _ready() -> void:
	SaveData.ensure_loaded()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_backdrop()
	add_title()
	add_main_buttons()
	add_floors_panel()
	add_footer()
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
	var title := outlined_label("Kela-rotta", 84, 18)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 26
	add_child(title)
	var tagline := outlined_label("Find a job before the rivals take your application.", 22, 8)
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
	main_box.custom_minimum_size.x = 300
	var panel := centered_panel()
	panel.add_child(margin(main_box))
	main_screen = panel.get_parent()
	continue_button = add_button(main_box, "Continue", continue_game)
	add_button(main_box, "New game", App.play_floor.bind(0))
	add_button(main_box, "Select floor", show_floors)
	add_button(main_box, "How to play", open_intro)
	add_button(main_box, "Settings", open_settings)
	add_button(main_box, "Quit", get_tree().quit)


func add_button(parent: Container, text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button


func add_floors_panel() -> void:
	floors_panel = centered_panel()
	floors_screen = floors_panel.get_parent()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	floors_panel.add_child(margin(rows))
	var heading := Label.new()
	heading.text = "Select floor"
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
	var back := add_button(rows, "Back", show_main)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 200
	back.shortcut = action_shortcut("ui_cancel")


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
	var keys := outlined_label("F11: full screen", 16, 6)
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
	main_screen.show()
	var next := SaveData.next_floor(stages)
	continue_button.visible = SaveData.cleared_count(stages) > 0 and next != -1
	if continue_button.visible:
		continue_button.text = "Continue: floor %d, %s" % [next + 1, StageList.stage_title(stages[next])]
	progress_label.text = "Floors cleared: %d of %d" % [SaveData.cleared_count(stages), stages.size()]
	if SaveData.cleared_count(stages) == stages.size() and not stages.is_empty():
		progress_label.text += ". You got the job!"
	focus_first(main_box)


func show_floors() -> void:
	main_screen.hide()
	floors_screen.show()
	fill_floor_grid()
	var next := SaveData.next_floor(stages)
	floor_grid.get_child(maxi(next, 0)).grab_focus.call_deferred()


# One button per floor: its number and name, and the fewest turns it was cleared in.
func fill_floor_grid() -> void:
	for old in floor_grid.get_children():
		floor_grid.remove_child(old)
		old.queue_free()
	for index in stages.size():
		var stage := stages[index]
		var button := Button.new()
		button.custom_minimum_size = FLOOR_BUTTON
		var state := "Locked"
		if SaveData.is_cleared(stage):
			state = "Cleared in %d turns" % SaveData.best(stage)
		elif SaveData.is_unlocked(stages, index):
			state = "Not cleared yet"
		button.text = "%d. %s\n%s" % [index + 1, StageList.stage_title(stage), state]
		button.disabled = not SaveData.is_unlocked(stages, index)
		button.pressed.connect(App.play_floor.bind(index))
		floor_grid.add_child(button)


func focus_first(box: Container) -> void:
	for button in box.get_children():
		if button is Button and button.visible:
			button.grab_focus.call_deferred()
			return


func continue_game() -> void:
	App.play_floor(maxi(SaveData.next_floor(stages), 0))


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
	var question := Dialog.new("Reset progress?", "Every cleared floor and best turn count is forgotten. The settings stay.")
	question.layer = 6
	question.add_button("Keep my progress", question.close, "ui_cancel")
	question.add_button("Reset", func():
		SaveData.reset_progress()
		question.close())
	question.closed.connect(question.queue_free)
	add_child(question)
	question.open()
