class_name Arena
extends Node2D

# The rules of one combat: the pieces on the board, the turns, the objective and the end.
#
# The player is a rat carrying a job application form. Enemies (called rivals in the game's
# texts) try to catch the player and take the form; if one does, the combat is lost.
#
# The arena never draws anything. It reports every change to the board through the signals
# below, and ArenaView animates them.

signal entity_added(entity: Entity)
signal entity_moved(entity: Entity, from: Vector2i, to: Vector2i)
# It tried to move toward that cell and bumped into something.
signal entity_blocked(entity: Entity, toward: Vector2i)
signal entity_removed(entity: Entity)
# It has finished its part of the turn. The view updates the danger cells and looks here.
signal entity_acted(entity: Entity)
signal turn_started
signal turn_ended
signal combat_finished(won: bool)
# A lost combat was taken back to before its last turn (see take_back).
signal taken_back
# The player talked to a coworker (see talk). It takes no turn.
signal talked(npc: Npc)

# ---- The stage ----

# A stage is a scene that inherits arena.tscn (see GUIDE.md). It paints:
#   Background  the room. Every painted cell is floor, whichever floor tile it has; an
#               unpainted cell is a wall.
#   Entities    the pieces, one tile per piece (see Kinds).
#   Backdrop, Decor  decoration under and over the floor. They don't affect the game.
# and sets the objective with the three values below. A stage can combine them: the
# player wins as soon as any one is met.

# The floor's name, shown to the player. Empty: the stage's file name in words
# (see StageList.stage_title).
@export var title := ""
# "Reach the <goal_name>": the player wins by ending a turn on the stage's goal piece.
# Translated with the context "goal", in which the Finnish is the form that says where to
# go (see localization/fi.po).
@export var goal_name := ""
# "Your number is called": the player wins after surviving this many turns. -1 for none.
@export var queue_turns := -1
# "Make every rival give up": the player wins when no enemy is left.
@export var defeat_enemies := false

# ---- Setup ----

@onready var grid: HexGrid = $Background
@onready var entity_tiles: TileMapLayer = $Entities
@onready var view: ArenaView = $View
@onready var selection: Selection = $Selection
@onready var camera: ArenaCamera = $Camera

# Set before the arena enters the tree to show it only as an illustration, as the How to
# play pages do: no labels, buttons, cards or input.
var demo := false
# Set before the arena enters the tree. Without the story (outside story mode) the stage's
# coworkers are left off the board.
var has_story := true
# Set before the arena enters the tree. Whether the cards of the pieces the player hasn't
# met yet are shown before the floor starts (see CardPanel.introduce).
var introduces_pieces := true

var entities: Array[Entity] = []
var player: Player
# Turns until the queue number objective is met; counts down from queue_turns.
var turns_left: int
var finished := false
var won := false
# Why the combat ended, shown to the player.
var end_text := ""
# combat_finished has been emitted. It waits until the last turn's animation is over.
var announced := false
# The player's turns on this floor so far.
var turns_taken := 0
# The board before the player's last turn, so a lost combat can be taken back. The tests'
# search for a win turns this off, to go faster.
var keeps_last_turn := true
var before_last_turn := {}
# The walkable cells (those without an obstacle) and how they connect, for path finding.
# null after an obstacle moved; built again when next needed.
var paths: AStar2D
# The entities that still have to act this turn.
var waiting: Array[Entity] = []
# A rehearsal plays the rest of the turn in advance to see where enemies will attack.
# While rehearsing nothing is reported and the combat can't end; afterwards the board is
# put back as it was.
var rehearsing := false
# The cells enemies attacked during the rehearsal.
var forecast: Array[Vector2i] = []
# The cells an enemy will attack before the player acts again, drawn in red as a warning.
# Worked out by a rehearsal the first time it is asked for after the board changed.
var danger: Array[Vector2i]:
	get:
		if danger_is_stale:
			danger_is_stale = false
			danger = danger_cells()
		return danger
var danger_is_stale := true


func _ready() -> void:
	# The painted piece tiles only say where each piece starts. The view draws the pieces,
	# since they move, so the tiles are hidden.
	entity_tiles.hide()
	var painted := entity_tiles.get_used_cells()
	painted.sort()
	for cell in painted:
		var kind: String = entity_tiles.get_cell_tile_data(cell).get_custom_data("kind")
		if has_story or Kinds.ALL[kind].type != Npc:
			place(Kinds.create(kind, cell))
	if player == null:
		push_error("The stage has no player tile.")
	# An enemy that dashes on the first turn shows its warning from the start.
	for enemy in enemies():
		enemy.aim()
	turns_left = queue_turns
	view.animation_finished.connect(announce)
	if demo:
		$Hud.hide()


# ---- Changing the board ----

# Puts a new piece on the board and lets it react to arriving (see Entity.placed).
# Use add() instead for something that only passes through, like thrown paperwork.
func place(entity: Entity) -> void:
	add(entity)
	entity.placed()


func add(entity: Entity) -> void:
	entity.arena = self
	entities.append(entity)
	obstacles_changed(entity)
	report(entity_added, [entity])


# The player or an enemy that moves straight onto a wet cell slides on in that direction
# until the cell it is on is dry or the next one is taken.
func move(entity: Entity, to: Vector2i) -> void:
	var from := entity.cell
	entity.cell = to
	obstacles_changed(entity)
	report(entity_moved, [entity, from, to])
	var side := grid.straight_side(from, to)
	if entity.solid and not entity.obstacle and is_wet(to) and side != HexGrid.NO_SIDE and can_slide_onto(grid.step(to, side)):
		move(entity, grid.step(to, side))


# A slide goes on onto a free cell. While rehearsing an enemy's turn for the danger cells,
# the player's own cell counts as free: the warning must hold wherever the player moves,
# and a slide the player stops ends next to them, which the warning covers anyway (see
# Enemy.dash).
func can_slide_onto(cell: Vector2i) -> bool:
	return is_free(cell) or (rehearsing and grid.has(cell) and entity_at(cell) == player)


func block(entity: Entity, toward: Vector2i) -> void:
	report(entity_blocked, [entity, toward])


func remove(entity: Entity) -> void:
	entities.erase(entity)
	obstacles_changed(entity)
	report(entity_removed, [entity])


# Paths go around obstacles, so they are found again after one was added, moved or removed.
func obstacles_changed(entity: Entity) -> void:
	if entity.obstacle:
		paths = null


# Emits the signal, except during a rehearsal.
func report(change: Signal, arguments: Array) -> void:
	if not rehearsing:
		change.emit.callv(arguments)


# ---- Asking about the board ----

func entity_at(cell: Vector2i) -> Entity:
	for entity in entities:
		if entity.solid and entity.cell == cell:
			return entity
	return null


func enemy_at(cell: Vector2i) -> Enemy:
	return entity_at(cell) as Enemy


func npc_at(cell: Vector2i) -> Npc:
	return entity_at(cell) as Npc


func enemies() -> Array[Enemy]:
	var result: Array[Enemy] = []
	result.assign(entities.filter(func(entity): return entity is Enemy))
	return result


# On the floor, with no solid piece on it.
func is_free(cell: Vector2i) -> bool:
	return grid.has(cell) and entity_at(cell) == null


func is_obstacle(cell: Vector2i) -> bool:
	var entity := entity_at(cell)
	return entity != null and entity.obstacle


func is_throwable(cell: Vector2i) -> bool:
	var entity := entity_at(cell)
	return entity != null and entity.throwable


func is_wet(cell: Vector2i) -> bool:
	return entities.any(func(entity): return entity.slippery and entity.cell == cell)


func goals() -> Array[Entity]:
	return entities.filter(func(entity): return entity.is_goal)


func is_goal(cell: Vector2i) -> bool:
	return goals().any(func(goal): return goal.cell == cell)


func is_goal_locked() -> bool:
	return entities.any(func(entity): return entity.locks_goal)


func is_shovable(cell: Vector2i) -> bool:
	var entity := entity_at(cell)
	return entity != null and entity.shovable


# Walls (cells outside the room) block sight, and so do pieces like pillars.
func blocks_sight(cell: Vector2i) -> bool:
	var entity := entity_at(cell)
	return not grid.has(cell) or (entity != null and entity.blocks_sight)


# Can a piece on `from` see `to`? A line of sight that runs exactly along the border between
# two cells is blocked only when both of them block sight.
func has_line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	for pair in grid.sight_line(from, to):
		if blocks_sight(pair[0]) and blocks_sight(pair[1]):
			return false
	return true


# ---- Turns ----

# The player uses the ability on the picked cells; then every other entity acts.
# The turn is decided at once; the view then shows its changes one after another.
func take_turn(used: Ability, picked: Array[Vector2i]) -> void:
	if keeps_last_turn:
		before_last_turn = turn_state()
	turns_taken += 1
	turn_started.emit()
	# Those on the board now act after the player; one that comes in during the turn (an
	# intern the boss calls) acts from the next turn.
	start_round()
	used.use.call(picked)
	danger_is_stale = true
	report(entity_acted, [player])
	if is_goal(player.cell) and not is_goal_locked():
		end(true, tr("You reached the %s.") % tr(goal_name, "goal"))
	elif defeat_enemies and enemies().is_empty():
		end(true, tr("Every rival gave up."))
	else:
		play_round()
	waiting.clear()
	if not finished and turns_left > 0:
		turns_left -= 1
		if turns_left == 0:
			end(true, tr("Your number was called."))
	player.cool_down(used)
	danger_is_stale = true
	turn_ended.emit()


# Every piece except the player gets to act this turn, in the order they were added.
func start_round() -> void:
	waiting = entities.filter(func(entity): return entity != player)


# Those waiting act one after another, so one's action can change what the next one does.
func play_round() -> void:
	while not waiting.is_empty() and not finished:
		var entity: Entity = waiting.pop_front()
		if entity in entities:
			entity.take_turn()
			report(entity_acted, [entity])


# An enemy attacks these cells: the player loses if standing on one. During a rehearsal
# the cells are only noted, to warn the player.
func threaten(cells: Array[Vector2i]) -> void:
	if rehearsing:
		forecast.append_array(cells)
	elif player.cell in cells:
		take_form()


# An enemy caught the player and took the form.
func take_form() -> void:
	end(false, tr("A rival snatched your application."))


# The cells enemies will attack before the player acts again, found by rehearsing the rest
# of the turn (or the next turn, between turns) with the real rules.
func danger_cells() -> Array[Vector2i]:
	var saved := snapshot()
	rehearsing = true
	forecast = []
	if waiting.is_empty():
		start_round()
	play_round()
	rehearsing = false
	restore(saved)
	return forecast


# The board as it is now: who is on it, each one's state, and who still waits to act.
func snapshot() -> Dictionary:
	return {"board": entities.duplicate(), "states": entities.map(func(entity): return entity.state()), "waiting": waiting.duplicate()}


func restore(saved: Dictionary) -> void:
	entities.assign(saved.board)
	for index in entities.size():
		entities[index].restore(saved.states[index])
	waiting.assign(saved.waiting)


# ---- Taking a lost turn back ----

# Everything a turn changes: the board (see snapshot), the cooldowns and the turn counts.
func turn_state() -> Dictionary:
	var saved := snapshot()
	saved.cooldowns = player.abilities.map(func(ability): return ability.turns_until_ready)
	saved.turns_left = turns_left
	saved.turns_taken = turns_taken
	return saved


# Only the turn that lost the combat can be taken back. The game offers it in story mode.
func can_take_back() -> bool:
	return finished and not won and not before_last_turn.is_empty()


# Puts the board back as it was before the losing turn, and the combat goes on.
func take_back() -> void:
	if not can_take_back():
		return
	var saved := before_last_turn
	before_last_turn = {}
	restore(saved)
	for index in player.abilities.size():
		player.abilities[index].turns_until_ready = saved.cooldowns[index]
	turns_left = saved.turns_left
	turns_taken = saved.turns_taken
	paths = null
	finished = false
	won = false
	end_text = ""
	announced = false
	danger_is_stale = true
	taken_back.emit()


# ---- Talking ----

# The player talks to a coworker next to them. It takes no turn; the game shows what the
# coworker says (see FloorStory).
func talk(npc: Npc) -> void:
	if finished or grid.distance(player.cell, npc.cell) != 1:
		return
	npc.talked = true
	talked.emit(npc)
	report(entity_acted, [npc])


# ---- The ending ----

# The first ending of a turn is the one that counts.
func end(player_won: bool, text: String) -> void:
	if rehearsing or finished:
		return
	finished = true
	won = player_won
	end_text = text


# Emits combat_finished once the combat is over and the last turn's animation has played,
# so the player sees what happened before anything else does.
func announce() -> void:
	if finished and not announced:
		announced = true
		combat_finished.emit(won)


# The objective shown above the room, e.g. "Get the key card, then reach the server."
func objective_text() -> String:
	var parts: Array[String] = []
	var locks := entities.filter(func(entity): return entity.locks_goal).map(func(entity): return entity.title())
	var goal := tr(goal_name, "goal")
	if not goals().is_empty():
		parts.append(tr("Reach the %s.") % goal if locks.is_empty() else tr("Collect %s, then reach the %s.") % [listed(locks), goal])
	if turns_left > 0:
		parts.append(tr_n("Hold out for %d more turn until your number is called.", "Hold out for %d more turns until your number is called.", turns_left) % turns_left)
	if defeat_enemies:
		parts.append(tr("Make every rival give up.") if parts.is_empty() else tr("Making every rival give up also clears the floor."))
	if entities.any(func(entity): return entity is Boss):
		parts.append(tr("Make the Owner give up."))
	return " ".join(parts)


# The items as a list in a sentence: "a, b and c".
static func listed(items: Array) -> String:
	if items.size() == 1:
		return items[0]
	return TranslationServer.translate("%s and %s") % [", ".join(items.slice(0, -1)), items[-1]]


# ---- Paths ----

# The walkable cells, each connected to its walkable neighbors.
func build_paths() -> AStar2D:
	var result := AStar2D.new()
	for cell in grid.cells:
		if not is_obstacle(cell):
			result.add_point(grid.id_of(cell), grid.map_to_local(cell))
	for cell in grid.cells:
		for neighbor in grid.neighbors(cell):
			if result.has_point(grid.id_of(cell)) and result.has_point(grid.id_of(neighbor)):
				result.connect_points(grid.id_of(cell), grid.id_of(neighbor))
	return result


# The first cell on the mover's shortest path to `to`, around obstacles and whatever else
# stands in the way. If the others leave no way, the path as if they weren't there, so the
# mover queues up behind them. Its own cell if there is no path at all.
func path_step(mover: Entity, to: Vector2i) -> Vector2i:
	if paths == null:
		paths = build_paths()
	var in_the_way := entities.filter(func(entity): return entity.solid and not entity.obstacle and entity != mover and entity.cell != to)
	for avoided in [in_the_way, []]:
		for entity in avoided:
			paths.set_point_disabled(grid.id_of(entity.cell), true)
		var path := paths.get_id_path(grid.id_of(mover.cell), grid.id_of(to))
		for entity in avoided:
			paths.set_point_disabled(grid.id_of(entity.cell), false)
		if path.size() >= 2:
			return grid.local_to_map(paths.get_point_position(path[1]))
	return mover.cell
