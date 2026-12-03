@tool
class_name PieceSkin
extends Resource

# An image that replaces the plain shape a kind of piece is drawn with. Each kind has one in
# combat/skins/<kind>.tres: open it in the Inspector and drop an image on Texture. A skin
# without a texture keeps the plain shape.
# Every setter calls emit_changed() so the Combat stage tools plugin notices the change at
# once and redraws the piece tiles, which then match the game in the stage editor.

# The size a texture is fitted into when `fit` is on: about a cell.
const FIT_SIZE := Vector2(64, 64)

# Drawn centered on the piece's cell.
@export var texture: Texture2D:
	set(value):
		texture = value
		emit_changed()
# Scale the texture to fit a cell, keeping its shape. Off, it is drawn at its own size.
@export var fit := true:
	set(value):
		fit = value
		emit_changed()
# Grows or shrinks it, after fitting.
@export_range(0.1, 4.0, 0.05) var scale := 1.0:
	set(value):
		scale = value
		emit_changed()
# Moves it from the cell's center, in pixels.
@export var offset := Vector2.ZERO:
	set(value):
		offset = value
		emit_changed()


# Where the texture goes for a piece centered on `center`.
func rect_at(center: Vector2) -> Rect2:
	var size := texture.get_size()
	if fit:
		size *= min(FIT_SIZE.x / size.x, FIT_SIZE.y / size.y)
	size *= scale
	return Rect2(center + offset - size / 2, size)
