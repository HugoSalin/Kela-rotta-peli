class_name Boss
extends Enemy

# The final boss: a rival with more motivation that calls in interns. Each time it loses
# motivation an intern comes in next to it. When it gives up, every rival gives up with it
# and the floor is won.

const BOSS_HEALTH := 5


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	health = BOSS_HEALTH
	radius = 56.0
	body_color = Color(0.2, 0.2, 0.26)


func hurt() -> void:
	health -= 1
	if health > 0:
		call_intern()
		return
	for enemy in arena.enemies():
		arena.remove(enemy)
	arena.end(true, tr("The Owner gave up, and so did every rival in the building."))


# An intern comes in on the free cell next to it that is farthest from the player. It aims
# at once, so its first dash is warned like any other.
func call_intern() -> void:
	var free := arena.grid.neighbors(cell).filter(arena.is_free)
	if free.is_empty():
		return
	free.sort_custom(func(a, b): return arena.grid.distance(a, arena.player.cell) > arena.grid.distance(b, arena.player.cell))
	var intern := Kinds.create("intern", free[0]) as Enemy
	arena.place(intern)
	intern.aim()


func card() -> Card:
	return Card.new(tr("The Owner"), tr("Walks and dashes like a rival.\nIt has %d motivation.\nEach time it loses one, an intern arrives next to it.\nWhen it gives up, every rival gives up with it and the floor is cleared.") % BOSS_HEALTH, body_color)
