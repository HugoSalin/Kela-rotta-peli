class_name DialogueBox
extends CanvasLayer

# Plays a dialogue (see FloorStory.parse) over the game, one speech at a time: the speaker's
# portrait and name, and the text appearing letter by letter. Enter, a click or a tap shows
# the whole speech, then goes on to the next one; Escape or the Skip button ends the
# dialogue at once. While it is open the game takes no input. It frees itself at the end.

signal finished

const LETTERS_PER_SECOND := 60.0
const NAME_COLOR := Color(1.0, 0.85, 0.35)
const PORTRAIT_SIZE := Vector2(130, 150)

var speeches: Array[Dictionary] = []
# Which speech is shown, and how many of its letters so far.
var current := -1
var letters := 0.0

var portrait: TextureRect
var name_label: Label
var text_label: Label
var hint_label: Label
var skip_button: Button
var cast := Cast.load_cast()


func _init(dialogue: String) -> void:
	speeches = FloorStory.parse(dialogue)
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Over the whole screen and see-through: a click or tap anywhere goes on.
	var catcher := ColorRect.new()
	catcher.color = Color(0.03, 0.03, 0.05, 0.25)
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.gui_input.connect(_on_catcher_input)
	add_child(catcher)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 40
	panel.offset_right = -40
	panel.offset_top = -210
	panel.offset_bottom = -24
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", NAME_COLOR)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	skip_button = Button.new()
	skip_button.text = tr("Skip")
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.pressed.connect(close)
	top.add_child(skip_button)
	text_label = Label.new()
	text_label.add_theme_font_size_override("font_size", 20)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(text_label)
	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(0.7, 0.72, 0.78))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.text = tr("Tap to continue") if DisplayServer.is_touchscreen_available() else tr("Enter or click: continue     Esc: skip")
	column.add_child(hint_label)


func _ready() -> void:
	next()


# Shows the next speech, or closes after the last one.
func next() -> void:
	current += 1
	if current >= speeches.size():
		close()
		return
	var speech: Dictionary = speeches[current]
	# The dialogue is written in English; the speech and the name are shown translated.
	name_label.text = tr(speech.speaker)
	text_label.text = tr(speech.text)
	portrait.texture = cast.portraits.get(speech.speaker)
	portrait.visible = portrait.texture != null
	letters = 0.0
	text_label.visible_characters = 0


func is_revealing() -> bool:
	return text_label.visible_characters != -1


# The first press shows the rest of the speech; the next one goes on.
func advance() -> void:
	if is_revealing():
		text_label.visible_characters = -1
	else:
		next()


func close() -> void:
	if is_queued_for_deletion():
		return
	finished.emit()
	queue_free()


func _process(delta: float) -> void:
	if not is_revealing():
		return
	letters += delta * LETTERS_PER_SECOND
	if letters >= text_label.get_total_character_count():
		text_label.visible_characters = -1
	else:
		text_label.visible_characters = int(letters)


func _on_catcher_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		advance()


# Keys and touches don't reach the game while it is open (taps reach the catcher as clicks).
func _input(event: InputEvent) -> void:
	if event is InputEventMouse or event.is_action("toggle_fullscreen"):
		return
	if event.is_action_pressed("ui_accept"):
		advance()
	elif event.is_action_pressed("ui_cancel"):
		close()
	get_viewport().set_input_as_handled()
