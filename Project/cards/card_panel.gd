class_name CardPanel
extends CanvasLayer

# Shows cards over the arena, all at once in a scrollable grid. Before a stage starts it
# shows the cards of every kind of piece the player hasn't met yet; an ability's "?" button
# shows that ability's card the same way. While it is open the game takes no input; the
# button under the grid, Enter or Escape closes it.

# The kinds of piece whose card has been shown since the game started.
static var seen: Dictionary[Script, bool] = {}

# A card's text wraps at this width.
const TEXT_WIDTH := 300
# The grid scrolls once it is taller than this.
const MAX_GRID_HEIGHT := 420

@onready var arena: Arena = get_parent()
@onready var title_label: Label = %TitleLabel
@onready var scroll: ScrollContainer = %Scroll
@onready var grid: GridContainer = %Grid
@onready var close_button: Button = %CloseButton


func _ready() -> void:
	hide()
	close_button.pressed.connect(hide)
	arena.ready.connect(introduce)


# Shows the cards of the kinds on the board that the player meets for the first time.
func introduce() -> void:
	if arena.demo or not arena.introduces_pieces:
		return
	var cards: Array[Card] = []
	for entity in arena.entities:
		var card := entity.card()
		if card and not seen.has(entity.get_script()):
			seen[entity.get_script()] = true
			card.piece = entity
			cards.append(card)
	if not cards.is_empty():
		show_cards(tr("New on this floor"), cards, tr("Start"))


func show_cards(title: String, cards: Array[Card], button_text := "") -> void:
	title_label.text = title
	close_button.text = button_text if button_text != "" else tr("Close")
	for old in grid.get_children():
		grid.remove_child(old)
		old.queue_free()
	grid.columns = 1 if cards.size() == 1 else 2
	for card in cards:
		grid.add_child(card_view(card))
	show()
	fit_scroll_height.call_deferred()


# The grid is as tall as its cards, up to MAX_GRID_HEIGHT; past that it scrolls.
func fit_scroll_height() -> void:
	scroll.custom_minimum_size.y = min(grid.get_combined_minimum_size().y, MAX_GRID_HEIGHT)


# One card: the piece's picture (or a swatch of its color), its title and its text.
func card_view(card: Card) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", card_style())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	frame.add_child(row)
	if card.piece:
		var icon := PieceIcon.new(card.piece)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
	elif card.color.a > 0:
		var swatch := ColorRect.new()
		swatch.color = card.color
		swatch.custom_minimum_size = Vector2(22, 22)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(swatch)
	var words := VBoxContainer.new()
	row.add_child(words)
	var heading := Label.new()
	heading.text = card.title
	heading.add_theme_font_size_override("font_size", 20)
	words.add_child(heading)
	var text := Label.new()
	text.text = card.text
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = TEXT_WIDTH
	text.add_theme_font_size_override("font_size", 14)
	words.add_child(text)
	return frame


func card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.19, 0.23)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	return style


# Keys don't reach the game while the panel is open. Mouse events go on to the panel, so its
# grid can be scrolled and its button clicked; the shade behind it stops them there.
func _input(event: InputEvent) -> void:
	if not visible or event is InputEventMouse:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		hide()
	get_viewport().set_input_as_handled()
