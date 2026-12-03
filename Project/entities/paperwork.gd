class_name Paperwork
extends Entity

# Paperwork the player throws at an enemy. It is on the board only while it flies, so the
# view can animate the throw.


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	solid = false
	kind = "paperwork"
	radius = 12.0


func color() -> Color:
	return Color(0.95, 0.95, 0.9)
