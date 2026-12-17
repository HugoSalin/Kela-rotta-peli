class_name Intro
extends CanvasLayer

# The How to play pages: what the game is about and how a turn works, each page beside a
# live board (see IntroBoard). The game shows them before the first floor, and the How to
# play button during a stage. The pieces themselves are explained by their cards.
# Each page is a child of Pages in intro.tscn: edit the texts there, and paint the boards
# in intro/boards/ like stages.

signal closed

@onready var pages: Container = %Pages
@onready var back_button: Button = %BackButton
@onready var next_button: Button = %NextButton
@onready var page_label: Label = %PageLabel

# Which page is shown.
var page := 0


func _ready() -> void:
	back_button.pressed.connect(turn_page.bind(-1))
	next_button.pressed.connect(turn_page.bind(1))
	%SkipButton.pressed.connect(close)
	show_page(0)


func show_page(index: int) -> void:
	page = index
	for child in pages.get_child_count():
		pages.get_child(child).visible = child == page
	page_label.text = "%d / %d" % [page + 1, pages.get_child_count()]
	back_button.disabled = page == 0
	next_button.text = tr("Start") if is_last_page() else tr("Next")


func is_last_page() -> bool:
	return page == pages.get_child_count() - 1


# Forward past the last page closes the pages.
func turn_page(by: int) -> void:
	if by > 0 and is_last_page():
		close()
	else:
		show_page(clampi(page + by, 0, pages.get_child_count() - 1))


func close() -> void:
	closed.emit()
	queue_free()


# Enter turns the page and Escape closes the pages; no key reaches the game while they are
# open. Mouse events go on to the buttons, and the shade behind the pages stops them there.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		return
	if event.is_action_pressed("ui_accept"):
		turn_page(1)
	elif event.is_action_pressed("ui_cancel"):
		close()
	get_viewport().set_input_as_handled()
