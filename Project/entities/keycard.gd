class_name Keycard
extends Key

# A key that looks like a key card.


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	called = "the key card"
	body_color = Color(0.95, 0.8, 0.25)


func card() -> Card:
	return Card.new(tr("Key card"), tr("Step on it to pick it up.\nThe goal stays locked until you have it."), color())
