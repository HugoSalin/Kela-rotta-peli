@tool
extends EditorPlugin

# Editor help for the combat stages:
# - When a skin in combat/skins changes, or an image a skin uses, the piece tiles are drawn
#   again, so the pieces painted on a stage look as they will in the game.
# - Project > Tools > Combat: New stage... makes a stage that inherits arena.tscn and opens it.
# - Project > Tools > Combat: Redraw piece tiles draws them again by hand.
# - Saving a stage checks it and reports what is wrong in the Output panel.

const SKIN_FOLDER := "res://combat/skins/"
const STAGE_FOLDER := "res://combat/stages/"
const ARENA_SCENE := "res://combat/arena.tscn"
const ARENA_SCRIPT := "res://combat/arena.gd"
const TILE_TOOL := "res://combat/tools/make_piece_tiles.gd"
const TILE_IMAGE := "res://combat/piece_tiles.png"
const TILE_SET := "res://combat/piece_tiles.tres"
const NEW_STAGE := "Combat: New stage..."
const REDRAW := "Combat: Redraw piece tiles"
# Changes that come close together lead to one redraw.
const REDRAW_DELAY := 0.5

var skins: Array[Resource] = []
var redraw_timer: Timer
var stage_dialog: ConfirmationDialog
var stage_name: LineEdit


func _enter_tree() -> void:
	redraw_timer = Timer.new()
	redraw_timer.one_shot = true
	redraw_timer.wait_time = REDRAW_DELAY
	redraw_timer.timeout.connect(redraw_piece_tiles)
	add_child(redraw_timer)
	make_stage_dialog()
	add_tool_menu_item(NEW_STAGE, stage_dialog.popup_centered)
	add_tool_menu_item(REDRAW, redraw_piece_tiles)
	var files := EditorInterface.get_resource_filesystem()
	files.filesystem_changed.connect(watch_skins)
	files.resources_reimported.connect(_on_resources_reimported)
	scene_saved.connect(_on_scene_saved)
	watch_skins()


func _exit_tree() -> void:
	remove_tool_menu_item(NEW_STAGE)
	remove_tool_menu_item(REDRAW)
	var files := EditorInterface.get_resource_filesystem()
	files.filesystem_changed.disconnect(watch_skins)
	files.resources_reimported.disconnect(_on_resources_reimported)
	for skin in skins:
		skin.changed.disconnect(redraw_soon)
	skins.clear()
	stage_dialog.queue_free()
	redraw_timer.queue_free()


# ---- The piece tiles ----

# Follows every skin in the folder, including ones added since.
func watch_skins() -> void:
	if not DirAccess.dir_exists_absolute(SKIN_FOLDER):
		return
	for file in ResourceLoader.list_directory(SKIN_FOLDER):
		if not file.ends_with(".tres"):
			continue
		var skin := load(SKIN_FOLDER + file)
		if skin and not skin in skins:
			skins.append(skin)
			skin.changed.connect(redraw_soon)


func redraw_soon() -> void:
	redraw_timer.start()


# An image a skin uses was changed and imported again.
func _on_resources_reimported(paths: PackedStringArray) -> void:
	for skin in skins:
		var texture: Texture2D = skin.get("texture")
		if texture and texture.resource_path in paths:
			redraw_soon()
			return


# The tool runs in a second Godot without a window, so the skins are saved first: it reads
# them from disk. Then the new image is imported, and the tile set loaded again if the
# tool wrote it.
func redraw_piece_tiles() -> void:
	for skin in skins:
		if not skin.resource_path.is_empty():
			ResourceSaver.save(skin)
	var tile_set_time := FileAccess.get_modified_time(TILE_SET)
	var output: Array = []
	var arguments := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", TILE_TOOL]
	var exit_code := OS.execute(OS.get_executable_path(), arguments, output, true)
	if exit_code != 0:
		push_error("Combat stage tools: drawing the piece tiles failed:\n%s" % "\n".join(output))
		return
	var files := EditorInterface.get_resource_filesystem()
	files.update_file(TILE_IMAGE)
	files.reimport_files([TILE_IMAGE])
	if FileAccess.get_modified_time(TILE_SET) != tile_set_time:
		ResourceLoader.load(TILE_SET, "", ResourceLoader.CACHE_MODE_REPLACE)
	print("Combat stage tools: the piece tiles were drawn again.")


# ---- New stages ----

func make_stage_dialog() -> void:
	stage_dialog = ConfirmationDialog.new()
	stage_dialog.title = "New combat stage"
	stage_dialog.ok_button_text = "Create"
	var rows := VBoxContainer.new()
	var label := Label.new()
	label.text = "Name of the stage. It is played after the stages there are now;\nrename the file's number to move it."
	rows.add_child(label)
	stage_name = LineEdit.new()
	stage_name.placeholder_text = "coffee corner"
	rows.add_child(stage_name)
	stage_dialog.add_child(rows)
	stage_dialog.register_text_enter(stage_name)
	stage_dialog.confirmed.connect(create_stage)
	stage_dialog.about_to_popup.connect(func():
		stage_name.text = ""
		stage_name.grab_focus.call_deferred()
	)
	EditorInterface.get_base_control().add_child(stage_dialog)


# A scene that inherits arena.tscn, numbered after the last stage, opened for painting.
func create_stage() -> void:
	var words := stage_name.text.strip_edges().to_lower()
	var file_name := ""
	for character in words:
		if character in "abcdefghijklmnopqrstuvwxyz0123456789":
			file_name += character
		elif not file_name.ends_with("_"):
			file_name += "_"
	file_name = file_name.trim_suffix("_").trim_prefix("_")
	if file_name.is_empty():
		file_name = "new_stage"
	var path := STAGE_FOLDER + "%02d_%s.tscn" % [next_stage_number(), file_name]
	if FileAccess.file_exists(path):
		push_error("Combat stage tools: %s already exists." % path)
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="%s" id="1_arena"]\n\n[node name="Arena" instance=ExtResource("1_arena")]\n' % ARENA_SCENE)
	file.close()
	EditorInterface.get_resource_filesystem().update_file(path)
	EditorInterface.open_scene_from_path(path)
	print("Combat stage tools: made %s. Paint the room on Background, the pieces on Entities, and the looks on Backdrop and Decor." % path)


func next_stage_number() -> int:
	var result := 0
	for file in DirAccess.get_files_at(STAGE_FOLDER):
		if file.ends_with(".tscn") and file.left(2).is_valid_int():
			result = max(result, file.left(2).to_int() + 1)
	return result


# ---- Checking a stage ----

func _on_scene_saved(path: String) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or root.scene_file_path != path or not is_arena(root):
		return
	var problems := stage_problems(root)
	if problems.is_empty():
		print("Combat stage tools: %s looks playable." % path.get_file())
	else:
		push_warning("Combat stage tools: %s:\n- %s" % [path.get_file(), "\n- ".join(problems)])


func is_arena(node: Node) -> bool:
	var script: Script = node.get_script()
	while script:
		if script.resource_path == ARENA_SCRIPT:
			return true
		script = script.get_base_script()
	return false


func stage_problems(root: Node) -> Array[String]:
	var problems: Array[String] = []
	var floor_layer: TileMapLayer = root.get_node_or_null("Background")
	var pieces: TileMapLayer = root.get_node_or_null("Entities")
	if floor_layer == null or pieces == null:
		return ["it has no Background or Entities layer."]
	var count := {}
	for cell in pieces.get_used_cells():
		var data := pieces.get_cell_tile_data(cell)
		var kind: String = data.get_custom_data("kind") if data else ""
		if kind.is_empty():
			problems.append("the tile at %s on Entities is not a piece. Use the tiles of piece_tiles.tres." % cell)
			continue
		count[kind] = count.get(kind, 0) + 1
		if floor_layer.get_cell_source_id(cell) == -1:
			problems.append("the %s at %s has no floor under it. Paint a floor tile there on Background." % [kind, cell])
	if count.get("player", 0) != 1:
		problems.append("it needs exactly one player; it has %d." % count.get("player", 0))
	var goal_name: String = root.get("goal_name")
	var queue_turns: int = root.get("queue_turns")
	var defeat_enemies: bool = root.get("defeat_enemies")
	if count.has("goal") and goal_name.is_empty():
		problems.append("it has a goal, so give the Arena a Goal Name (the objective says \"Reach the <name>.\").")
	if not goal_name.is_empty() and not count.has("goal"):
		problems.append("its Goal Name is \"%s\" but no goal tile is painted." % goal_name)
	if not count.has("goal") and queue_turns <= 0 and not defeat_enemies:
		problems.append("it has no objective: paint a goal, set Queue Turns, or turn on Defeat Enemies.")
	if defeat_enemies and not ["enemy", "intern", "manager", "elevator"].any(func(kind): return count.has(kind)):
		problems.append("Defeat Enemies is on but there are no rivals.")
	return problems
