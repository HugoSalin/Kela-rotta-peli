class_name Document
extends Key

# A paper the player must collect before the goal opens. The application, the CV and the tax
# card are all documents; their kinds in Kinds.ALL set each one's name and color.


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	called = "document"
	body_color = Color(0.93, 0.93, 0.88)


func card() -> Card:
	return Card.new("Documents", "The goal stays locked until you have collected every document on the floor, in any order: end your action on a document's cell to pick it up.", color())
