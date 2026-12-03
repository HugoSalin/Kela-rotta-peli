class_name PieceIcon
extends Control

# A picture of one piece for its card, drawn the way the board draws it: its skin's texture
# if its kind has one, otherwise its plain shape and color. So it follows new art by itself.

const SIZE := Vector2(84, 74)
# The plain shapes are drawn on a hex as big as a cell.
const CELL := Vector2(80, 70)
const OUTLINE_SIZE := 0.85

var piece: Entity


func _init(shown: Entity) -> void:
	piece = shown
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var center := size / 2
	var skin := Kinds.skin(piece.kind)
	if skin:
		draw_texture_rect(skin.texture, skin.rect_at(center), false)
		return
	match piece.shape:
		Entity.Shape.HEX:
			draw_colored_polygon(hex(center, 1.0), piece.color())
			draw_polyline(hex(center, 1.0), ArenaView.LINE_COLOR, 2.0)
		Entity.Shape.CIRCLE:
			draw_circle(center, piece.radius, piece.color())
		Entity.Shape.MARK:
			draw_polyline(hex(center, OUTLINE_SIZE), piece.color(), 5.0)


# The corners of a flat-topped hex, `share` of a cell's size, closed for a polyline.
func hex(center: Vector2, share: float) -> PackedVector2Array:
	var half := CELL / 2 * share
	return [
		center + Vector2(-half.x, 0),
		center + Vector2(-half.x / 2, -half.y),
		center + Vector2(half.x / 2, -half.y),
		center + Vector2(half.x, 0),
		center + Vector2(half.x / 2, half.y),
		center + Vector2(-half.x / 2, half.y),
		center + Vector2(-half.x, 0),
	]
