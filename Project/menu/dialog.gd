class_name Dialog
extends CanvasLayer

# A small window over everything else: a title, a few lines of text, anything added with
# add_content(), and a column of buttons. A dark shade behind it stops the mouse. The first
# button has the keyboard focus, so the arrow keys and Enter work, and a button can also
# have a key of its own (see add_button). It works while the game is paused.
#
# The pause menu, the end of a floor and the main menu's questions are dialogs.

signal closed

var panel: PanelContainer
var rows: VBoxContainer
var title_label: Label
var text_label: Label
var buttons: VBoxContainer


func _init(title := "", text := "") -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.05, 0.7)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	panel = PanelContainer.new()
	panel.custom_minimum_size.x = 360
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	margin.add_child(rows)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title_label)
	text_label = Label.new()
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size.x = 300
	rows.add_child(text_label)
	buttons = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	rows.add_child(buttons)
	set_text(title, text)


func set_text(title: String, text: String) -> void:
	title_label.text = title
	text_label.text = text
	text_label.visible = text != ""


# Something between the text and the buttons, like the settings.
func add_content(content: Control) -> void:
	rows.add_child(content)
	rows.move_child(content, buttons.get_index())


# A button that calls on_pressed. `action`, an input action like "ui_cancel", presses it too.
func add_button(text: String, on_pressed: Callable, action := "") -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240, 40)
	button.pressed.connect(on_pressed)
	if action != "":
		var event := InputEventAction.new()
		event.action = action
		var shortcut := Shortcut.new()
		shortcut.events = [event]
		button.shortcut = shortcut
		button.shortcut_feedback = false
	buttons.add_child(button)
	return button


func clear_buttons() -> void:
	for button in buttons.get_children():
		buttons.remove_child(button)
		button.queue_free()


# Shows the dialog with the keyboard focus on its first button.
func open() -> void:
	show()
	focus_first.call_deferred()


func focus_first() -> void:
	for button in buttons.get_children():
		if button is Button and not button.disabled and button.visible:
			button.grab_focus()
			return


func close() -> void:
	hide()
	closed.emit()
