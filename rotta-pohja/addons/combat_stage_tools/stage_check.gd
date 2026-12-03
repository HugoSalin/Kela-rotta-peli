@tool
extends RefCounted

# Finds mistakes in a combat stage that would make it unplayable or confusing. The plugin
# runs it whenever a stage is saved and writes what it finds to the Output panel.

const ARENA_SCRIPT := "res://combat/arena/arena.gd"
# The kinds that count as rivals for the "defeat every rival" objective.
const RIVAL_KINDS := ["enemy", "intern", "manager", "elevator"]


# Is the scene a combat stage: does its root run the arena script, or a script based on it?
static func is_stage(root: Node) -> bool:
	var script: Script = root.get_script()
	while script:
		if script.resource_path == ARENA_SCRIPT:
			return true
		script = script.get_base_script()
	return false


# What is wrong with the stage, one sentence each; empty if nothing is.
static func problems(root: Node) -> Array[String]:
	var floor_layer: TileMapLayer = root.get_node_or_null("Background")
	var pieces: TileMapLayer = root.get_node_or_null("Entities")
	if floor_layer == null or pieces == null:
		return ["It has no Background or Entities layer. A stage must inherit combat/arena/arena.tscn."]
	var result: Array[String] = []
	# How many pieces of each kind are painted.
	var count := {}
	for cell in pieces.get_used_cells():
		var tile := pieces.get_cell_tile_data(cell)
		var kind: String = tile.get_custom_data("kind") if tile else ""
		if kind.is_empty():
			result.append("The tile at %s on Entities is not a piece. Paint pieces with the tiles of piece_tiles.tres." % cell)
			continue
		count[kind] = count.get(kind, 0) + 1
		if floor_layer.get_cell_source_id(cell) == -1:
			result.append("The %s at %s has no floor under it. Paint a floor tile there on Background." % [kind, cell])
	if count.get("player", 0) != 1:
		result.append("It needs exactly one Player start; it has %d." % count.get("player", 0))
	var goal_name: String = root.get("goal_name")
	var queue_turns: int = root.get("queue_turns")
	var defeat_enemies: bool = root.get("defeat_enemies")
	if count.has("goal") and goal_name.is_empty():
		result.append("It has a goal, so set Goal Name on the Arena node. The objective reads \"Reach the <goal name>.\"")
	if not goal_name.is_empty() and not count.has("goal"):
		result.append("Its Goal Name is \"%s\", but no goal is painted." % goal_name)
	if not count.has("goal") and queue_turns <= 0 and not defeat_enemies:
		result.append("It has no way to win: paint a goal, set Queue Turns, or turn on Defeat Enemies.")
	if defeat_enemies and not RIVAL_KINDS.any(func(kind): return count.has(kind)):
		result.append("Defeat Enemies is on, but there are no rivals.")
	return result
