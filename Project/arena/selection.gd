class_name Selection
extends Node

# The player's choice for this turn, made with the keyboard or the mouse: an ability, the
# cells it is used on, and the cursor that picks them. Once every cell is picked it asks
# the Arena to play the turn.

signal changed

const NO_CELL := Vector2i(-1000, -1000)

const CURSOR_STEPS: Dictionary[String, Vector2i] = {
	"combat_up": Vector2i.UP,
	"combat_down": Vector2i.DOWN,
	"combat_left": Vector2i.LEFT,
	"combat_right": Vector2i.RIGHT,
}

@onready var arena: Arena = get_parent()
@onready var grid: HexGrid = $"../Background"

var ability: Ability
# The cells picked so far for the chosen ability.
var picks: Array[Vector2i] = []
# The cell a tap put the cursor on; tapping it again picks it. NO_CELL when none was tapped
# since the choice last changed.
var tapped := NO_CELL
# The cursor. It moves on a square lattice with half-row steps, Vector2i(column, half_row),
# so the four arrow keys can reach all six neighbors of a hex. Every second point is a hex
# center; the points between are seams on the border of two cells, where nothing is picked.
var point: Vector2i


func _ready() -> void:
	arena.ready.connect(start)
	arena.turn_ended.connect(reset)
	arena.taken_back.connect(start)


func start() -> void:
	point = cell_to_point(arena.player.cell)
	reset()


# ---- Input ----

func _unhandled_input(event: InputEvent) -> void:
	if arena.finished or arena.demo:
		return
	# A touch screen also sends mouse events for each touch; those are left out. A tap is
	# counted when the finger is lifted, unless it dragged (the camera pans then).
	if event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		point_at(grid.local_to_map(grid.make_input_local(event).position), event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	var touch := event as InputEventScreenTouch
	if touch and not touch.pressed and touch.index == 0 and not arena.camera.touch_dragged:
		tap(grid.local_to_map(grid.make_input_local(touch).position))
	for action in CURSOR_STEPS:
		if event.is_action_pressed(action):
			move(CURSOR_STEPS[action])
	for index in arena.player.abilities.size():
		if event.is_action_pressed("combat_ability_%d" % (index + 1)):
			select(index)
	if event.is_action_pressed("ui_accept") and not is_seam(point) and is_pickable(point_to_cell(point)):
		pick(point_to_cell(point))


# The mouse puts the cursor on the cell under it, and a click picks that cell.
func point_at(cell: Vector2i, clicked: bool) -> void:
	if not is_cell_allowed(cell):
		return
	if point != cell_to_point(cell):
		point = cell_to_point(cell)
		changed.emit()
	if clicked and is_pickable(cell):
		pick(cell)


# A tap puts the cursor on the cell; a second tap on the same cell picks it. With no undo, a
# finger that slips must not cost the floor.
func tap(cell: Vector2i) -> void:
	if not is_cell_allowed(cell):
		return
	var again := cell == tapped
	tapped = NO_CELL if again else cell
	point_at(cell, again)


# ---- Ability and picks ----

# Chooses the first ability (Move), so one is always chosen.
func reset() -> void:
	choose(arena.player.abilities[0])


# A key or a click on its button chooses an ability, unless it is cooling down.
func select(index: int) -> void:
	if arena.player.abilities[index].turns_until_ready == 0:
		choose(arena.player.abilities[index])


# Choosing an ability again starts its picks over.
func choose(chosen: Ability) -> void:
	ability = chosen
	picks.clear()
	update()


# The ability that picking the cell would continue with: usually the chosen one. But a first
# pick that the chosen ability's `hands_over_to` ability accepts switches to that one (for
# example, picking a desk with Move starts Throw desk).
func ability_for(cell: Vector2i) -> Ability:
	var other := ability.hands_over_to
	if picks.is_empty() and other and other.turns_until_ready == 0 and other.can_pick.call(picks, cell):
		return other
	return ability


# Picking a coworker with Move / Shove talks to it instead, and takes no turn. Picking a cell
# already picked (the desk about to be thrown) calls the choice off and goes back to Move.
func pick(cell: Vector2i) -> void:
	if cell in picks:
		reset()
		return
	var npc := arena.npc_at(cell)
	if npc and picks.is_empty() and ability == arena.player.abilities[0]:
		arena.talk(npc)
		return
	ability = ability_for(cell)
	picks.append(cell)
	if picks.size() < ability.reaches.size():
		update()
	else:
		var picked := picks.duplicate()
		picks.clear()
		arena.take_turn(ability, picked)


# Called when the ability or picks change. A cursor left outside the next pick's reach
# returns to the player.
func update() -> void:
	tapped = NO_CELL
	if not is_point_allowed(point):
		point = cell_to_point(arena.player.cell)
	changed.emit()


# How far from the player the next pick of the chosen ability may be; the cursor stays within it.
func reach() -> int:
	return ability.reaches[picks.size()]


# How near the player the next pick must be at least. The cursor may still rest nearer.
func min_reach() -> int:
	return ability.min_reaches[picks.size()]


# The cells the next pick reaches: in range and in sight of the player, and on a straight
# line from the player if the ability goes straight.
func range_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in grid.cells:
		var distance := grid.distance(arena.player.cell, cell)
		var on_line := not ability.straight or grid.straight_side(arena.player.cell, cell) != HexGrid.NO_SIDE
		if distance >= min_reach() and distance <= reach() and on_line and arena.has_line_of_sight(arena.player.cell, cell):
			result.append(cell)
	return result


# Can the cell be picked now: one of the action cells, or a cell already picked, which calls
# the choice off (see pick).
func is_pickable(cell: Vector2i) -> bool:
	return cell in picks or cell in action_cells()


# The cells the player can pick next for the chosen ability.
func action_cells() -> Array[Vector2i]:
	return range_cells().filter(func(cell): return ability_for(cell).can_pick.call(picks, cell))


# ---- Cursor ----

# Moves the cursor one lattice step. If that point is out of reach, it tries the two points
# to either side of it instead, and takes the one that is allowed if exactly one is: this
# lets the cursor slide diagonally along the edge of the reach.
func move(step: Vector2i) -> void:
	var next := point + step
	if not is_point_allowed(next):
		var side := Vector2i(step.y, step.x)
		if is_point_allowed(next + side) == is_point_allowed(next - side):
			return
		next += side if is_point_allowed(next + side) else -side
	point = next
	changed.emit()


# A seam is allowed when the cells above and below it both are.
func is_point_allowed(lattice_point: Vector2i) -> bool:
	if is_seam(lattice_point):
		return is_cell_allowed(point_to_cell(lattice_point + Vector2i.UP)) and is_cell_allowed(point_to_cell(lattice_point + Vector2i.DOWN))
	return is_cell_allowed(point_to_cell(lattice_point))


func is_cell_allowed(cell: Vector2i) -> bool:
	return grid.has(cell) and grid.distance(arena.player.cell, cell) <= reach()


# ---- The lattice ----

func cell_to_point(cell: Vector2i) -> Vector2i:
	return Vector2i(cell.x, 2 * cell.y + (cell.x & 1))


# The cell at a lattice point. Only for points that are not seams.
func point_to_cell(lattice_point: Vector2i) -> Vector2i:
	return Vector2i(lattice_point.x, (lattice_point.y - (lattice_point.x & 1)) / 2)


# Is the point on the border between two cells rather than at a cell's center?
func is_seam(lattice_point: Vector2i) -> bool:
	return (lattice_point.x + lattice_point.y) & 1 == 1


# Where the lattice point is on screen, in the grid's coordinates.
func point_position(lattice_point: Vector2i) -> Vector2:
	var origin := grid.map_to_local(Vector2i.ZERO)
	return Vector2(grid.map_to_local(Vector2i(lattice_point.x, 0)).x, origin.y + lattice_point.y * grid.tile_set.tile_size.y / 2.0)
