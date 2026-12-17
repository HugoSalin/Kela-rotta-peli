class_name Elevator
extends Entity

# Brings new enemies onto the board: one steps out every EVERY turns, unless something
# stands on the elevator.

const EVERY := 4

var turns_until_enemy := EVERY


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	solid = false
	shape = Shape.MARK


func take_turn() -> void:
	turns_until_enemy = max(0, turns_until_enemy - 1)
	if turns_until_enemy == 0 and arena.is_free(cell):
		turns_until_enemy = EVERY
		arena.place(Kinds.create("enemy", cell))


func card() -> Card:
	return Card.new(tr("Elevator"), tr("A new rival steps out every 4 turns.\nThe number on it counts down to the next arrival.\nNo one can step out while someone is standing on it."), color())


func color() -> Color:
	return Color(0.75, 0.75, 0.85)


# The turns until the next enemy.
func label() -> String:
	return str(turns_until_enemy)
