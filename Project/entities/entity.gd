class_name Entity
extends RefCounted

# Anything on the board: the player, enemies, obstacles, items. Each kind of piece is a
# class that extends this one and changes the values and methods below that differ.

enum Shape { HEX, CIRCLE, MARK }

# ---- On the board ----
# What the rules ask about it.

var arena: Arena
var cell: Vector2i
# Nothing else can be on its cell.
var solid := true
# Stops movement: shoves and dashes stop at it, and paths go around it.
var obstacle := false
var blocks_sight := false
var throwable := false
var shovable := false
# Whoever moves straight onto its cell slides on in the same direction.
var slippery := false
# The goal is locked while it is on the board (keys and documents).
var locks_goal := false
# The player wins by ending a turn on its cell, unless the goal is locked.
var is_goal := false

# ---- How it is shown ----
# The view draws it from these; a skin's texture replaces the shape.

# The name of its kind in Kinds, which picks its skin; empty for one made without a kind.
var kind := ""
var motion := Motion.new()
# HEX fills the cell, CIRCLE is a disc of `radius`, MARK is an outline on the floor, used
# for things others can stand on.
var shape := Shape.CIRCLE
var radius := 20.0


func _init(start_cell: Vector2i) -> void:
	cell = start_cell


# Its color now; it may change with its state, like a stunned enemy turning grey.
func color() -> Color:
	return Color.WHITE


# Drawn darker: it is out of action for now, as a stunned rival or a locked goal.
func faded() -> bool:
	return false


# A short text drawn on it.
func label() -> String:
	return ""


# The number of dots drawn above it.
func pips() -> int:
	return 0


# Is a ring drawn around it, warning that it will dash on its next turn?
func has_warning() -> bool:
	return false


# The cells of the dash it warns of, drawn as a line.
func warning_cells() -> Array[Vector2i]:
	return []


# ---- In the objective ----

# Its name in the objective text ("Get the key card, ..."), for kinds the objective names.
func title() -> String:
	return ""


# ---- Its card ----

# What the player is told the first time a stage has this kind of piece; null for none.
func card() -> Card:
	return null


# ---- Coming onto the board ----

# Called once when a stage or an elevator puts it on the board (see Arena.place).
func placed() -> void:
	pass


# ---- What the player does to it ----

# The player shoves it toward that side (a TileSet.CellNeighbor).
func shove(_side: int) -> void:
	pass


# ---- Its turn ----

# What it does each turn, after the player has acted.
func take_turn() -> void:
	pass


# ---- Its state ----

# The names of each class's script variables, listed the first time state() needs them.
static var variables: Dictionary[Script, Array] = {}


# All its variables as they are now. Arena.snapshot uses this to rehearse turns and then
# put every piece back as it was.
func state() -> Dictionary:
	var kind: Script = get_script()
	if not variables.has(kind):
		variables[kind] = get_property_list().filter(func(property): return property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(property): return property.name)
	var result := {}
	for variable in variables[kind]:
		result[variable] = get(variable)
	return result


func restore(saved: Dictionary) -> void:
	for property in saved:
		set(property, saved[property])
