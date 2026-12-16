class_name Npc
extends Entity

# A coworker to talk to, not a rival: it stands still and blocks the way, but not throws.
# Picking it with Move / Shove from the next cell talks to it, which takes no turn (see
# Arena.talk). What it says is the floor's story (see FloorStory). Only story mode puts it
# on the board.

const COLOR := Color(0.15, 0.6, 0.55)

# The player has talked to it on this floor.
var talked := false


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	obstacle = true


func color() -> Color:
	return COLOR


# "!" until the player has talked to it.
func label() -> String:
	return "" if talked else "!"


func card() -> Card:
	return Card.new("Coworker", "Not a rival. Blocks movement, not throws. Pick it with Move from next to it to talk: takes no turn.", COLOR)
