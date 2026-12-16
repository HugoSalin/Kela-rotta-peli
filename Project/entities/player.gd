class_name Player
extends Entity

# The player's rat and what it can do on a turn: its abilities. Each ability has a pair of
# methods here: can_...() says whether a cell may be picked, and the other uses it.

const PAPER_MIN_RANGE := 2
const PAPER_RANGE := 3
const DESK_THROW_RANGE := 1
# The dash always lands exactly two cells away; dash_over() relies on it.
const DASH_REACH := 2
const DASH_COOLDOWN := 3

# ---- Coming onto the board ----

func placed() -> void:
	if arena.player:
		push_error("The stage has more than one player tile.")
	arena.player = self


# ---- Abilities ----

# Kept in its own variable because Move / Shove hands over to it when a desk is picked.
var desk_throw := Ability.new("Throw desk", "Move a desk next to you to another cell next to you. Onto a rival: the desk breaks, rival stunned 2 turns, -1 motivation.", 0, [1, 1], [1, DESK_THROW_RANGE], ["Pick a desk next to you.", "Pick where it lands, or the desk again to call it off."], can_throw_desk, throw_desk)
var abilities: Array[Ability] = [
	Ability.new("Move / Shove", "Move 1 cell, or pick yourself to wait. Pick a rival next to you to shove it 1 cell back: stunned 1 turn. Blocked behind it: stunned 2 turns, -1 motivation. Shoved chairs roll. Picking a desk next to you starts Throw desk.", 0, [0], [1], [""], can_move_or_shove, move_or_shove, false, desk_throw),
	Ability.new("Throw paperwork", "Hit a rival 2-3 cells away in line of sight: -1 motivation, cancels its warned dash.", 0, [PAPER_MIN_RANGE], [PAPER_RANGE], ["Pick a rival."], can_throw_paper, throw_paper),
	desk_throw,
	Ability.new("Dash", "Jump 2 cells in a straight line onto a free cell. Can't cross desks, chairs or pillars. A rival jumped over: -1 motivation. Cooldown %d turns." % DASH_COOLDOWN, DASH_COOLDOWN, [DASH_REACH], [DASH_REACH], ["Pick where you land."], can_dash, dash, true),
]


# Called at the end of each turn: every cooldown counts down by one, and the ability just
# used starts its own.
func cool_down(used: Ability) -> void:
	for ability in abilities:
		ability.turns_until_ready = max(0, ability.turns_until_ready - 1)
	used.turns_until_ready = used.cooldown


func color() -> Color:
	return Color(0.9, 0.85, 0.6)


func card() -> Card:
	return Card.new("You", "Your rat. A rival next to you at the start of its turn takes your form: floor lost. Complete the objective at the top to clear the floor.", color())


# ---- Move / Shove ----

# A free cell next to the player is a move, an enemy or a chair is a shove, and the player's
# own cell is a pick too: the player waits and the turn passes. A coworker can be picked to
# talk to it (see Selection.pick).
func can_move_or_shove(_picked: Array[Vector2i], target: Vector2i) -> bool:
	return target == cell or arena.is_free(target) or arena.is_shovable(target) or arena.npc_at(target) != null


func move_or_shove(picked: Array[Vector2i]) -> void:
	if arena.is_shovable(picked[0]):
		arena.entity_at(picked[0]).shove(arena.grid.side_between(cell, picked[0]))
	elif picked[0] != cell:
		arena.move(self, picked[0])


# ---- Throw paperwork ----

func can_throw_paper(_picked: Array[Vector2i], target: Vector2i) -> bool:
	return arena.enemy_at(target) != null


func throw_paper(picked: Array[Vector2i]) -> void:
	var paper := Paperwork.new(cell)
	arena.add(paper)
	arena.move(paper, picked[0])
	arena.remove(paper)
	arena.enemy_at(picked[0]).hit_by_paper()


# ---- Throw desk ----

# First the desk, then where it lands. It can't land on an obstacle, on the goal, or on an
# enemy that can't be shoved (a manager).
func can_throw_desk(picked: Array[Vector2i], target: Vector2i) -> bool:
	if picked.is_empty():
		return arena.is_throwable(target)
	var enemy := arena.enemy_at(target)
	return not arena.is_goal(target) and not arena.is_obstacle(target) and (enemy == null or enemy.shovable)


# The desk moves to the cell. Landing on an enemy, it breaks and knocks the enemy.
func throw_desk(picked: Array[Vector2i]) -> void:
	var desk := arena.entity_at(picked[0])
	var enemy := arena.enemy_at(picked[1])
	arena.move(desk, picked[1])
	if enemy:
		arena.remove(desk)
		enemy.knock()


# ---- Dash ----

# The cell between the player and `target` when `target` is two cells away in a straight
# line; NO_CELL otherwise.
func dash_over(target: Vector2i) -> Vector2i:
	for side in HexGrid.SIDES:
		var between := arena.grid.step(cell, side)
		if arena.grid.step(between, side) == target:
			return between
	return HexGrid.NO_CELL


# The dash must land on a free cell and can't jump over an obstacle or a wall.
func can_dash(_picked: Array[Vector2i], target: Vector2i) -> bool:
	var between := dash_over(target)
	return arena.grid.has(between) and not arena.is_obstacle(between) and arena.is_free(target)


# An enemy the player dashes over loses health.
func dash(picked: Array[Vector2i]) -> void:
	var enemy := arena.enemy_at(dash_over(picked[0]))
	arena.move(self, picked[0])
	if enemy:
		enemy.hurt()
