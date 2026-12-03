@tool
extends EditorPlugin

# Editor help for making combat stages:
# - The Combat stages dock (stage_dock.gd) orders the stages, turns them on and off, and
#   makes new ones.
# - Saving a stage checks it (stage_check.gd) and writes any problem to the Output panel.
# - When a piece's skin in skins changes, or an image a skin uses, the piece tiles
#   are drawn again, so painted stages show the pieces as the game will. Project > Tools >
#   Combat: Redraw piece tiles does the same by hand.
# - The editor starts in the 2D view, where stages are edited, rather than Godot's default 3D.
# - Project > Tools > Project Guide shows GUIDE.md, the how-to for the project.

const StageCheck := preload("stage_check.gd")
const StageDock := preload("stage_dock.gd")
const GuideWindow := preload("guide_window.gd")

const SKIN_FOLDER := "res://skins/"
const TILE_TOOL := "res://tools/make_piece_tiles.gd"
const PIECE_IMAGE_FOLDER := "res://tiles/pieces/"
const PIECE_TILE_SET := "res://tiles/piece_tiles.tres"
const REDRAW := "Combat: Redraw piece tiles"
const GUIDE := "Project Guide"
# Several changes within this many seconds lead to one redraw.
const REDRAW_DELAY := 0.5

var dock: EditorDock
# The skins being watched for changes.
var skins: Array[Resource] = []
var redraw_timer: Timer
var guide: AcceptDialog


func _enter_tree() -> void:
	dock = StageDock.new()
	add_dock(dock)
	scene_saved.connect(_on_scene_saved)
	redraw_timer = Timer.new()
	redraw_timer.one_shot = true
	redraw_timer.wait_time = REDRAW_DELAY
	redraw_timer.timeout.connect(redraw_piece_tiles)
	add_child(redraw_timer)
	add_tool_menu_item(REDRAW, redraw_piece_tiles)
	guide = GuideWindow.new()
	EditorInterface.get_base_control().add_child(guide)
	add_tool_menu_item(GUIDE, guide.open)
	var files := EditorInterface.get_resource_filesystem()
	files.filesystem_changed.connect(watch_skins)
	files.resources_reimported.connect(_on_resources_reimported)
	watch_skins()
	# The editor restores its last view after the plugins load, so wait a moment.
	get_tree().create_timer(0.5).timeout.connect(EditorInterface.set_main_screen_editor.bind("2D"))


func _exit_tree() -> void:
	remove_dock(dock)
	dock.queue_free()
	remove_tool_menu_item(REDRAW)
	remove_tool_menu_item(GUIDE)
	guide.queue_free()
	var files := EditorInterface.get_resource_filesystem()
	files.filesystem_changed.disconnect(watch_skins)
	files.resources_reimported.disconnect(_on_resources_reimported)
	for skin in skins:
		skin.changed.disconnect(redraw_soon)
	skins.clear()
	redraw_timer.queue_free()


# ---- Checking a stage ----

func _on_scene_saved(path: String) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or root.scene_file_path != path or not StageCheck.is_stage(root):
		return
	var problems := StageCheck.problems(root)
	if problems.is_empty():
		print("Combat stage check: %s looks playable." % path.get_file())
	else:
		push_warning("Combat stage check: %s\n- %s" % [path.get_file(), "\n- ".join(problems)])


# ---- Redrawing the piece tiles ----

# Watches every skin in the folder, including ones added since the last look.
func watch_skins() -> void:
	for file in ResourceLoader.list_directory(SKIN_FOLDER):
		if not file.ends_with(".tres"):
			continue
		var skin := load(SKIN_FOLDER + file)
		if skin not in skins:
			skins.append(skin)
			skin.changed.connect(redraw_soon)


func redraw_soon() -> void:
	redraw_timer.start()


# An image was changed outside the editor and imported again; if a skin uses it, redraw.
func _on_resources_reimported(paths: PackedStringArray) -> void:
	for skin in skins:
		var texture: Texture2D = skin.get("texture")
		if texture and texture.resource_path in paths:
			redraw_soon()
			return


# The drawing tool runs in a separate, windowless Godot that reads the skins from disk, so
# they are saved first. Afterwards the new images are imported, and the tile set is loaded
# again if the tool rewrote it (it does when a kind was added or renamed).
func redraw_piece_tiles() -> void:
	for skin in skins:
		ResourceSaver.save(skin)
	var tile_set_time := FileAccess.get_modified_time(PIECE_TILE_SET)
	var output: Array = []
	var arguments := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", TILE_TOOL]
	if OS.execute(OS.get_executable_path(), arguments, output, true) != 0:
		push_error("Combat stage tools: drawing the piece tiles failed:\n%s" % "\n".join(output))
		return
	var files := EditorInterface.get_resource_filesystem()
	var images := PackedStringArray()
	for file in DirAccess.get_files_at(PIECE_IMAGE_FOLDER):
		if file.ends_with(".png"):
			images.append(PIECE_IMAGE_FOLDER + file)
			files.update_file(PIECE_IMAGE_FOLDER + file)
	files.reimport_files(images)
	if FileAccess.get_modified_time(PIECE_TILE_SET) != tile_set_time:
		ResourceLoader.load(PIECE_TILE_SET, "", ResourceLoader.CACHE_MODE_REPLACE)
	print("Combat stage tools: the piece tiles were drawn again.")
