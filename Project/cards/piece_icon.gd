class_name PieceIcon
extends Control

# A picture of one piece for its card, drawn the way the board draws it: its skin's texture
# if its kind has one, otherwise its plain shape and color. So it follows new art by itself.

# The board's cell, and the share of its size the icon draws it at.
const CELL := Vector2(160, 140)
const SCALE := 0.75
const SIZE := CELL * SCALE
const OUTLINE_SIZE := 0.85

var piece: Entity


func _init(shown: Entity) -> void:
	piece = shown
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# Drawn in the board's sizes around the icon's center, then shrunk to the icon.
func _draw() -> void:
	draw_set_transform(size / 2, 0.0, Vector2.ONE * SCALE)
	var skin := Kinds.skin(piece.kind)
	if skin:
		draw_texture_rect(skin.texture, skin.rect_at(Vector2.ZERO), false)
		return
	match piece.shape:
		Entity.Shape.HEX:
			draw_colored_polygon(hex(1.0), piece.color())
			draw_polyline(hex(1.0), ArenaView.LINE_COLOR, 4.0)
		Entity.Shape.CIRCLE:
			draw_circle(Vector2.ZERO, piece.radius, piece.color())
		Entity.Shape.MARK:
			draw_polyline(hex(OUTLINE_SIZE), piece.color(), 10.0)


# The corners of a flat-topped hex around the center, `share` of a cell's size, closed for
# a polyline.
func hex(share: float) -> PackedVector2Array:
	var half := CELL / 2 * share
	return [
		Vector2(-half.x, 0),
		Vector2(-half.x / 2, -half.y),
		Vector2(half.x / 2, -half.y),
		Vector2(half.x, 0),
		Vector2(half.x / 2, half.y),
		Vector2(-half.x / 2, half.y),
		Vector2(-half.x, 0),
	]
