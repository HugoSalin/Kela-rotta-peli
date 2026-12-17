class_name Document
extends Key

# A paper the player must collect before the goal opens. The application, the CV and the tax
# card are all documents; their kinds in Kinds.ALL set each one's name and color.


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	called = "the document"
	body_color = Color(0.93, 0.93, 0.88)


func card() -> Card:
	return Card.new(tr("Documents"), tr("Step on each one to pick it up.\nThe goal stays locked until you have collected them all."), color())
