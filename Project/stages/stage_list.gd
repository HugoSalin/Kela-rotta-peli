@tool
class_name StageList
extends Resource

# The order the stages are played in, and which ones are left out of play.
# It is saved in stage_list.tres. Edit it with the Combat stages dock in the editor rather
# than by hand: the dock also adds stages that were created since and drops deleted ones.

const PATH := "res://stages/stage_list.tres"
# Every scene in this folder is a stage.
const FOLDER := "res://stages/"

# Every stage, in the order they are played.
@export var stages: Array[PackedScene] = []
# The stages left out of play. They keep their place in `stages`, so turning one back on
# puts it where it was.
@export var skipped: Array[PackedScene] = []


static func load_list() -> StageList:
	return load(PATH)


# The stages that are played, in order.
func playable() -> Array[PackedScene]:
	return stages.filter(func(stage): return stage not in skipped)


func is_skipped(stage: PackedScene) -> bool:
	return stage in skipped


func set_skipped(stage: PackedScene, skip: bool) -> void:
	skipped.erase(stage)
	if skip:
		skipped.append(stage)
	emit_changed()


# Moves the stage so it is played at `place` (0 is first); the others keep their order.
func move_to(stage: PackedScene, place: int) -> void:
	if stage not in stages:
		return
	stages.erase(stage)
	stages.insert(clampi(place, 0, stages.size()), stage)
	emit_changed()


# Makes the list match the stage files: a stage file that isn't listed is added at the end,
# to be played, and a listed stage whose file is gone is dropped. True if anything changed.
func match_folder() -> bool:
	var files := scene_files()
	var listed := stages.filter(func(stage): return stage and stage.resource_path in files)
	var changed := listed.size() != stages.size()
	stages.assign(listed)
	skipped.assign(skipped.filter(func(stage): return stage in stages))
	var listed_paths := stages.map(func(stage): return stage.resource_path)
	for path in files:
		if path not in listed_paths:
			stages.append(load(path))
			changed = true
	if changed:
		emit_changed()
	return changed


# The stage's name for players, translated: its Arena's `title`, or else its file name in
# words ("copy_room.tscn" is "Copy room").
static func stage_title(stage: PackedScene) -> String:
	return TranslationServer.translate(english_title(stage))


static func english_title(stage: PackedScene) -> String:
	var state := stage.get_state()
	for index in state.get_node_property_count(0):
		if state.get_node_property_name(0, index) == "title" and state.get_node_property_value(0, index) != "":
			return state.get_node_property_value(0, index)
	var words := stage.resource_path.get_file().get_basename().replace("_", " ")
	return words.left(1).to_upper() + words.substr(1)


# The paths of every stage scene in the folder, sorted by name.
static func scene_files() -> Array[String]:
	var result: Array[String] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tscn"):
			result.append(FOLDER + file)
	result.sort()
	return result
