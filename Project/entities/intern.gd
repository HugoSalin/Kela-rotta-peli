class_name Intern
extends Lunger

# An eager lunger that gives up sooner.


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	health = 2
	radius = 32.0
	body_color = Color(0.95, 0.55, 0.2)


func card() -> Card:
	return Card.new(tr("Intern"), tr("Never walks. Instead, it dashes along its yellow line every turn.\nIt has 2 motivation.\nPaperwork cancels its next dash."), body_color)
