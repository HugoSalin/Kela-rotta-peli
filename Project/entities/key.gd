class_name Key
extends Entity

# An item that locks the goal until the player picks it up by ending a turn on its cell.
# The key card and the documents are keys.

# Its name in the objective text, with "the" ("the key card"), in English: title() translates it.
var called := "the key"
var body_color := Color.WHITE


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	solid = false
	locks_goal = true
	radius = 18.0


func take_turn() -> void:
	if arena.player.cell == cell:
		arena.remove(self)


func title() -> String:
	return tr(called)


func color() -> Color:
	return body_color
