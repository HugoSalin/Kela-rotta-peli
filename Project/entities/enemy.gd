class_name Enemy
extends Entity

# An enemy rat (a "rival" in the game's texts) that chases the player to take the job
# application form. Catching the player loses the combat. Enemies give up and leave when
# their health (called motivation in the game) runs out.

# A dash goes up to DASH_LENGTH cells in a straight line.
const DASH_LENGTH := 2
const START_HEALTH := 3
# Turns it skips after a shove: when it was knocked against something, and otherwise.
const KNOCK_STUN := 2
const SHOVE_STUN := 1
const COLOR := Color(0.85, 0.3, 0.3)
const STUNNED_COLOR := Color(0.5, 0.5, 0.55)

# It dashes on every third turn.
var dash_every := 3
var turns_until_dash := dash_every
# Motivation in the game's texts. At 0 it gives up and leaves the board.
var health := START_HEALTH
# How many cells it walks on a turn without a dash.
var speed := 1
var body_color := COLOR
# How many of its next turns it skips.
var stunned_turns := 0
# The direction of its next dash, fixed when the warning starts; NO_SIDE when none is coming.
var dash_side := HexGrid.NO_SIDE


func _init(start_cell: Vector2i) -> void:
	super(start_cell)
	shovable = true


# ---- Coming onto the board ----

# Enemies dash on different turns: each starts its countdown a turn later than the one
# before, within how often it dashes.
func placed() -> void:
	turns_until_dash += arena.enemies().find(self) % dash_every


# ---- Its turn ----

# A stunned enemy skips its turn. Otherwise, when its countdown reaches 0 it dashes; if not,
# it catches the player when next to them, or else walks toward them. Then, if it dashes
# next turn, it picks the direction and starts the warning.
func take_turn() -> void:
	if stunned_turns > 0:
		stunned_turns -= 1
		return
	turns_until_dash -= 1
	if turns_until_dash == 0:
		dash()
	elif is_next_to_player():
		grab()
	else:
		hunt()
	aim()


# Dashes along the line it warned of. Other enemies on the line lose health and are jumped
# over; it lands on the last cell without one (a cell an enemy just left by giving up counts).
# Sliding on wet floor ends the dash where the slide ends.
# It attacks every cell of the line, every cell it slid over, the cell it lands on and the
# cells around that one. So the danger cells are right wherever the player moves: a player
# in the way of the slide stops it next to them, and is caught all the same.
func dash() -> void:
	turns_until_dash = dash_every
	var line := dash_cells()
	var side := dash_side
	var start := cell
	dash_side = HexGrid.NO_SIDE
	for step in line:
		var enemy := arena.enemy_at(step)
		if enemy:
			enemy.hurt()
		if arena.enemy_at(step) == null:
			arena.move(self, step)
		if cell != step and arena.enemy_at(step) == null:
			break
	var crossed: Array[Vector2i] = []
	var at := start
	while at != cell and crossed.size() <= arena.grid.cells.size():
		at = arena.grid.step(at, side)
		crossed.append(at)
	var attacked := line.duplicate()
	for near in crossed + arena.grid.neighbors(cell).filter(func(near): return near != start and not arena.is_obstacle(near)):
		if near not in attacked:
			attacked.append(near)
	arena.threaten(attacked)


# Walks up to `speed` cells along the shortest path toward the player.
func hunt() -> void:
	for walked in speed:
		var step := arena.path_step(self, arena.player.cell)
		if arena.is_free(step):
			arena.move(self, step)


# On the turn before a dash, fixes the dash's direction: toward its next step on the path to
# the player. From then on the player sees the warning.
func aim() -> void:
	if turns_until_dash == 1:
		dash_side = arena.grid.side_between(cell, arena.path_step(self, arena.player.cell))


# Next to the player at the start of its turn: it takes the form.
func grab() -> void:
	arena.take_form()


func is_next_to_player() -> bool:
	return arena.grid.distance(cell, arena.player.cell) == 1


# ---- Its dash ----

# The cells its dash would cross from where it stands now: up to DASH_LENGTH, stopping
# before an obstacle or a wall. Enemies and the player don't shorten it, so the warning
# shows the whole line.
func dash_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var step := cell
	while dash_side != HexGrid.NO_SIDE and result.size() < DASH_LENGTH:
		step = arena.grid.step(step, dash_side)
		if not arena.grid.has(step) or arena.is_obstacle(step):
			break
		result.append(step)
	return result


# ---- What the player does to it ----

# Being shoved pushes it one cell and stuns it. If something is behind it, it stays and is
# knocked instead, and so is an enemy behind it.
func shove(side: int) -> void:
	var behind := arena.grid.step(cell, side)
	if arena.is_free(behind):
		stun(SHOVE_STUN)
		arena.move(self, behind)
		return
	var other := arena.enemy_at(behind)
	arena.block(self, behind)
	knock()
	if other:
		other.knock()


# Being knocked against something, or hit by a thrown desk: stunned longer and loses health.
func knock() -> void:
	stun(KNOCK_STUN)
	hurt()


func stun(turns: int) -> void:
	stunned_turns = turns


# Hit by thrown paperwork: a dash it warns of is called off, and it loses health.
func hit_by_paper() -> void:
	cancel_dash()
	hurt()


# A dash it warns of is called off, and its countdown starts over.
func cancel_dash() -> void:
	if has_warning():
		turns_until_dash = dash_every
		dash_side = HexGrid.NO_SIDE


# Loses one health; with none left it gives up and leaves the board.
func hurt() -> void:
	health -= 1
	if health <= 0:
		arena.remove(self)


# ---- How it is shown ----

func color() -> Color:
	return STUNNED_COLOR if stunned_turns > 0 else body_color


func faded() -> bool:
	return stunned_turns > 0


# One Z for each turn it still skips.
func label() -> String:
	return "Z".repeat(stunned_turns)


func pips() -> int:
	return health


func has_warning() -> bool:
	return turns_until_dash == 1


func warning_cells() -> Array[Vector2i]:
	return dash_cells()


func card() -> Card:
	return Card.new(tr("Rival"), tr("Walks one cell toward you each turn.\nIf it starts its turn next to you, it snatches your application.\nEvery third turn, it dashes two cells in a straight line instead. Red cells warn you one turn ahead.\nThe dots above it show its motivation. When they run out, it gives up."), body_color)
