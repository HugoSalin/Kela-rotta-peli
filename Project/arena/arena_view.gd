class_name ArenaView
extends Node2D

# Draws the arena: the cell highlights, the pieces, the animation of each turn, and the
# labels and ability buttons. The floor itself is the Background tile layer.
# It follows the Arena through its signals and never changes the game.

signal animation_finished

# The edge of a colored cell. The cell colors are see-through, so the floor shows under them.
const LINE_COLOR := Color(0.45, 0.48, 0.55)
# A cell the chosen ability can pick.
const ACTION_COLOR := Color(0.35, 0.9, 0.45, 0.5)
# A cell in the ability's range that it can't pick.
const RANGE_COLOR := Color(0.3, 0.8, 0.45, 0.22)
# A cell an enemy will attack before the player acts again.
const DANGER_COLOR := Color(0.95, 0.12, 0.1, 0.5)
# The ring and line of an enemy's dash warning.
const WARNING_COLOR := Color(1.0, 0.85, 0.2)
# The cursor, the picked cells and the labels.
const SELECTION_COLOR := Color.WHITE
# A skin's texture is drawn this dark on a faded entity.
const FADED_TINT := Color(0.5, 0.5, 0.55)
# The labels on pieces, and the dark edge that keeps them readable on any picture.
const LABEL_SIZE := 44
const LABEL_OUTLINE := 10
const LABEL_OUTLINE_COLOR := Color(0.05, 0.05, 0.08)


# How an entity looked at one moment of the turn. The rules settle a whole turn at once;
# the view keeps a Look of each step so the animation shows every change in its turn.
class Look:
	var color: Color
	var label: String
	var pips: int
	var faded: bool
	# Whether it shows a warning ring, and the cells of the warning line.
	var warned: bool
	var warning: Array[Vector2i]

	func _init(entity: Entity) -> void:
		color = entity.color()
		label = entity.label()
		pips = entity.pips()
		faded = entity.faded()
		warned = entity.has_warning()
		warning = entity.warning_cells()


# Where, whether and how an entity is drawn right now. During a turn's animation it lags
# behind the entity and catches up step by step.
class Drawn:
	var position: Vector2
	var visible := true
	var look: Look


@onready var arena: Arena = get_parent()
@onready var grid: HexGrid = $"../Background"
@onready var selection: Selection = $"../Selection"
@onready var status_label: Label = $"../Hud/StatusLabel"
@onready var ability_bar: HBoxContainer = $"../Hud/AbilityBar"
@onready var prompt_label: Label = $"../Hud/PromptLabel"
@onready var cards: CardPanel = $"../Cards"

var drawn: Dictionary[Entity, Drawn] = {}
# The danger cells and the obstacles' cells as of the current point of the animation.
var shown_danger: Array[Vector2i] = []
var shown_obstacles: Array[Vector2i] = []
# The animation of the current turn; null when nothing is animating. It plays the player's
# action first, then the actions of every other piece at the same time, so a turn takes
# about as long with many enemies as with one.
var animation: Tween
# The changes of the piece acting now, in order. It is added to `animation` once the piece
# has finished acting; null until the piece changes something.
var step: Tween
# Whether a step of a piece other than the player was added this turn; the next one plays
# at the same time as it.
var others_started := false
# Whether the changes reported now are the player's own action, before the others act.
var player_acting := false
# Shows the board as it was after the last piece acted, once all their steps have played.
var final_state := Callable()
# One button per ability, in the order of Player.abilities.
var ability_buttons: Array[Button] = []


func _ready() -> void:
	arena.entity_added.connect(_on_entity_added)
	arena.entity_moved.connect(_on_entity_moved)
	arena.entity_blocked.connect(_on_entity_blocked)
	arena.entity_removed.connect(_on_entity_removed)
	arena.entity_acted.connect(_on_entity_acted)
	arena.turn_started.connect(_on_turn_started)
	arena.turn_ended.connect(_on_turn_ended)
	arena.taken_back.connect(finish)
	selection.changed.connect(refresh)
	arena.ready.connect(build_ability_bar)


# A button for each ability; clicking it chooses the ability, as its number key does. The
# "?" after it shows the ability's card.
func build_ability_bar() -> void:
	for index in arena.player.abilities.size():
		ability_buttons.append(add_button("", selection.select.bind(index)))
		add_button("?", func(): cards.show_cards(tr("Ability"), [arena.player.abilities[index].card()]))


func add_button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(on_pressed)
	ability_bar.add_child(button)
	return button


func _process(_delta: float) -> void:
	if animation:
		queue_redraw()


# ---- Following the rules ----

# A change during a turn joins the step of the piece acting; outside a turn it shows at once.

func _on_entity_added(entity: Entity) -> void:
	var piece := Drawn.new()
	piece.position = grid.map_to_local(entity.cell)
	piece.look = Look.new(entity)
	drawn[entity] = piece
	if animation:
		if entity is Paperwork:
			cue("paper")
		elif entity is Enemy:
			cue("elevator")
		piece.visible = false
		current_step().tween_callback(func(): piece.visible = true)


func _on_entity_moved(entity: Entity, from: Vector2i, to: Vector2i) -> void:
	if animation:
		if entity == arena.player:
			cue("step" if grid.distance(from, to) <= 1 else "dash")
		elif entity is Desk:
			cue("desk")
		elif player_acting and (entity is Enemy or entity is Chair):
			cue("shove")
		elif entity is Enemy and grid.distance(from, to) > 1:
			cue("dash")
		entity.motion.play_move(current_step(), drawn[entity], grid.map_to_local(to))
	else:
		drawn[entity].position = grid.map_to_local(to)


func _on_entity_blocked(entity: Entity, toward: Vector2i) -> void:
	if animation:
		if player_acting:
			cue("shove")
		cue("bump")
		entity.motion.play_blocked(current_step(), drawn[entity], grid.map_to_local(entity.cell), grid.map_to_local(toward))


func _on_entity_removed(entity: Entity) -> void:
	if animation:
		if entity is Enemy:
			cue("give_up")
		elif entity is Desk:
			cue("stun")
		elif entity.locks_goal:
			cue("pickup")
		current_step().tween_callback(func(): drawn.erase(entity))
	else:
		drawn.erase(entity)


# Plays a sound effect (see App.SOUNDS) when the animation gets to this point. The boards of
# the How to play pages are silent. The App autoload is looked up rather than named, so the
# arena also works where it isn't loaded, as in the tests and the editor.
func cue(sound_name: String) -> void:
	var app := get_node_or_null("/root/App")
	if app and not arena.demo:
		current_step().tween_callback(app.sound.bind(sound_name, 0.06))


# A piece has finished acting. Outside a turn the board is shown as it is now. During a turn
# the piece's step joins the animation: the player's on its own, followed by the board as
# it was after the player's action; the others' together, followed by the board at the end.
func _on_entity_acted(entity: Entity) -> void:
	if not animation:
		show_state()
		return
	var state := state_now()
	if entity == arena.player:
		player_acting = false
		add_step(false)
		animation.tween_callback(state)
	else:
		add_step(true)
		final_state = state


func current_step() -> Tween:
	if step == null:
		step = create_tween()
	return step


# Adds the acting piece's step to the animation, after what is there or, if `together`, at
# the same time as the other pieces' steps.
func add_step(together: bool) -> void:
	if step == null:
		return
	if together and others_started:
		animation.parallel().tween_subtween(step)
	else:
		animation.tween_subtween(step)
	others_started = others_started or together
	step = null


func show_state() -> void:
	state_now().call()


# A function that shows the danger cells, the obstacles and every entity's look as the rules
# have them now, to be called when the animation reaches this point.
func state_now() -> Callable:
	var danger := arena.danger
	var obstacles: Array[Vector2i] = []
	var looks: Dictionary[Entity, Look] = {}
	for entity in arena.entities:
		looks[entity] = Look.new(entity)
		if entity.solid and entity.obstacle:
			obstacles.append(entity.cell)
	var apply := func():
		shown_danger = danger
		shown_obstacles = obstacles
		for entity in looks:
			if drawn.has(entity):
				drawn[entity].look = looks[entity]
	return apply


# ---- The animation of a turn ----

# Acting again before the animation ends skips the rest of it.
func _on_turn_started() -> void:
	finish()
	animation = create_tween()
	others_started = false
	player_acting = true
	final_state = Callable()


func _on_turn_ended() -> void:
	add_step(true)
	if final_state.is_valid():
		animation.tween_callback(final_state)
	animation.tween_callback(finish)


# Puts everything where the rules have it.
func finish() -> void:
	if animation:
		animation.kill()
		animation = null
	if step:
		step.kill()
		step = null
	drawn.clear()
	for entity in arena.entities:
		_on_entity_added(entity)
	animation_finished.emit()
	refresh()


func position_of(entity: Entity) -> Vector2:
	return drawn[entity].position


# The rectangle around every floor cell, in the arena's coordinates.
func room_bounds() -> Rect2:
	var half := Vector2(grid.tile_set.tile_size) / 2
	var result := Rect2(grid.map_to_local(grid.cells.keys()[0]) - half, half * 2)
	for cell in grid.cells:
		result = result.merge(Rect2(grid.map_to_local(cell) - half, half * 2))
	return result


# ---- Labels ----

func refresh() -> void:
	if not animation:
		show_state()
	status_label.text = arena.end_text if arena.announced else arena.objective_text()
	var abilities := arena.player.abilities
	for index in ability_buttons.size():
		var entry := "[%d] %s" % [index + 1, abilities[index].shown_title()]
		if abilities[index].turns_until_ready > 0:
			entry += " (%d)" % abilities[index].turns_until_ready
		ability_buttons[index].text = "> " + entry if abilities[index] == selection.ability else entry
		ability_buttons[index].disabled = abilities[index].turns_until_ready > 0
	prompt_label.text = selection.ability.prompt(selection.picks.size())
	if DisplayServer.is_touchscreen_available():
		prompt_label.text += ("   " if prompt_label.text else "") + tr("Tap a cell to aim, then tap it again to confirm.")
	queue_redraw()


# ---- Drawing ----

# Back to front: cell colors and pieces that fill a cell, outlined pieces, warning lines,
# round pieces, then the picked cells and the cursor. The cursor is a dot when it rests on
# the seam between two cells.
func _draw() -> void:
	draw_cells()
	for entity in drawn:
		if entity.shape == Entity.Shape.MARK and drawn[entity].visible:
			draw_mark(entity)
	for entity in drawn:
		draw_warning(entity)
	for entity in drawn:
		if entity.shape == Entity.Shape.CIRCLE and drawn[entity].visible:
			draw_piece(entity, drawn[entity].position)
	for cell in selection.picks:
		draw_polyline(hex_corners(grid.map_to_local(cell), 0.8), SELECTION_COLOR, 6.0)
	if selection.is_seam(selection.point):
		draw_circle(selection.point_position(selection.point), 12.0, SELECTION_COLOR)
	else:
		draw_polyline(hex_corners(grid.map_to_local(selection.point_to_cell(selection.point))), SELECTION_COLOR, 10.0)


# Colors the cells that need it, then draws the pieces that fill a whole cell.
# Cells the player can pick are green and the rest of the ability's range fainter green.
# Danger cells are red, and on them the green goes in a smaller hex inside the cell, so
# both can be seen (except under the player, whose picture hides it).
func draw_cells() -> void:
	var actions := selection.action_cells()
	var in_range := selection.range_cells()
	var inner_marks: Dictionary[Vector2i, Color] = {}
	for cell in grid.cells:
		var obstacle := cell in shown_obstacles
		var mark := Color.TRANSPARENT
		if cell in actions:
			mark = ACTION_COLOR
		elif cell in in_range and not obstacle:
			mark = RANGE_COLOR
		if cell in shown_danger and not obstacle:
			draw_hex(grid.map_to_local(cell), DANGER_COLOR)
			if mark.a > 0.0 and cell != arena.player.cell:
				inner_marks[cell] = mark
		elif mark.a > 0.0:
			draw_hex(grid.map_to_local(cell), mark)
	for entity in drawn:
		if entity.shape == Entity.Shape.HEX and drawn[entity].visible:
			if not draw_skin(entity, drawn[entity].position):
				draw_hex(drawn[entity].position, drawn[entity].look.color)
	for cell in inner_marks:
		draw_tint(grid.map_to_local(cell), inner_marks[cell], 0.6)


func draw_hex(center: Vector2, color: Color) -> void:
	draw_tint(center, color)
	draw_polyline(hex_corners(center), LINE_COLOR, 4.0)


# A see-through color over the floor, with a stronger edge of it just inside, so the
# cell reads on any floor picture. size shrinks the hex toward its center.
func draw_tint(center: Vector2, color: Color, size := 1.0) -> void:
	draw_colored_polygon(hex_corners(center, size), color)
	draw_polyline(hex_corners(center, size - 0.08), Color(color, minf(color.a * 2.0, 1.0)), 6.0)


# The line of the move an entity warns of, with a dot at its end.
func draw_warning(entity: Entity) -> void:
	var line := drawn[entity].look.warning
	if not line.is_empty():
		var end := grid.map_to_local(line[-1])
		draw_line(drawn[entity].position, end, WARNING_COLOR, 12.0)
		draw_circle(end, 18.0, WARNING_COLOR)


# A piece others can stand on, like the goal: an outline inside the cell, or its skin.
func draw_mark(entity: Entity) -> void:
	if not draw_skin(entity, drawn[entity].position):
		draw_polyline(hex_corners(drawn[entity].position, 0.85), drawn[entity].look.color, 10.0)
	draw_label(entity, drawn[entity].position)


# The entity's short text, e.g. an elevator's countdown or a stunned enemy's Zs.
func draw_label(entity: Entity, center: Vector2) -> void:
	var text := drawn[entity].look.label
	var corner := center + Vector2(-40.0, 16.0)
	draw_string_outline(ThemeDB.fallback_font, corner, text, HORIZONTAL_ALIGNMENT_CENTER, 80.0, LABEL_SIZE, LABEL_OUTLINE, LABEL_OUTLINE_COLOR)
	draw_string(ThemeDB.fallback_font, corner, text, HORIZONTAL_ALIGNMENT_CENTER, 80.0, LABEL_SIZE, SELECTION_COLOR)


# A round piece (the player, enemies, small items) with its label, a dot for each point of
# health above it, and its warning ring: on the floor round its feet when it has a skin,
# round its disc when it hasn't.
func draw_piece(entity: Entity, center: Vector2) -> void:
	var look := drawn[entity].look
	var skin := Kinds.skin(entity.kind)
	# Where the piece is drawn: its picture, or its disc.
	var box := skin.rect_at(center) if skin else Rect2(center - Vector2.ONE * entity.radius, Vector2.ONE * entity.radius * 2.0)
	if look.warned and skin:
		draw_feet_ring(Vector2(center.x, box.end.y - 4.0), box.size.x / 2.0)
	if not draw_skin(entity, center):
		draw_circle(center, entity.radius, look.color)
	draw_label(entity, center)
	for index in look.pips:
		draw_circle(Vector2(center.x + (index - (look.pips - 1) / 2.0) * 20.0, box.position.y - 14.0), 7.0, SELECTION_COLOR)
	if look.warned and not skin:
		draw_arc(center, entity.radius + 12.0, 0.0, TAU, 32, WARNING_COLOR, 8.0)


# A flat ring on the floor around `feet`, as wide as `half_width` either side.
func draw_feet_ring(feet: Vector2, half_width: float) -> void:
	var points := PackedVector2Array()
	for step in 33:
		var angle := TAU * step / 32.0
		points.append(feet + Vector2(cos(angle), sin(angle) * 0.36) * half_width)
	draw_polyline(points, WARNING_COLOR, 6.0)


# Draws the entity's skin texture, if its kind has one, and says whether it did; when it
# didn't, the caller draws the plain shape.
func draw_skin(entity: Entity, center: Vector2) -> bool:
	var skin := Kinds.skin(entity.kind)
	if skin:
		draw_texture_rect(skin.texture, skin.rect_at(center), false, FADED_TINT if drawn[entity].look.faded else Color.WHITE)
	return skin != null


# Closed outline: the first corner is repeated at the end.
func hex_corners(center: Vector2, size := 1.0) -> PackedVector2Array:
	var half := Vector2(grid.tile_set.tile_size) / 2 * size
	return [
		center + Vector2(-half.x, 0),
		center + Vector2(-half.x / 2, -half.y),
		center + Vector2(half.x / 2, -half.y),
		center + Vector2(half.x, 0),
		center + Vector2(half.x / 2, half.y),
		center + Vector2(-half.x / 2, half.y),
		center + Vector2(-half.x, 0),
	]
