class_name FloorStory
extends Resource

# What is said on one floor in story mode. Each floor's story is its own file,
# story/floors/<stage>.tres, named like the stage's scene (lobby.tres for lobby.tscn); a
# floor without one has no story.
#
# Each text is a dialogue: one speech per line, written "Name: what they say". A line
# without a name is narration, and a line starting with # is a note for the writers that
# is never shown. The names' portraits are in story/cast.tres.

const FOLDER := "res://story/floors/"

## Shown before the floor starts. The first floor's is the opening of the story.
@export_multiline var before := ""
## What the floor's coworker says when the player talks to them.
@export_multiline var coworker := ""
## Shown after the floor is cleared. The last floor's is the ending.
@export_multiline var after := ""


# The story of the stage, or null if it has none.
static func of(stage: PackedScene) -> FloorStory:
	var path := FOLDER + stage.resource_path.get_file().get_basename() + ".tres"
	return load(path) if ResourceLoader.exists(path) else null


# The speeches of a dialogue, in order: each {speaker, text}, the speaker "" for narration.
static func parse(dialogue: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var named := RegEx.create_from_string("^([^:]{1,30}):\\s*(.+)$")
	for line in dialogue.split("\n"):
		line = line.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var found := named.search(line)
		if found:
			result.append({speaker = found.get_string(1).strip_edges(), text = found.get_string(2)})
		else:
			result.append({speaker = "", text = line})
	return result
