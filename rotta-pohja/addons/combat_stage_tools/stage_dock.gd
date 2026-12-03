@tool
extends EditorDock

# The Combat stages dock: every stage in the order they are played. Each row has a checkbox
# that turns the stage on or off (an unticked stage is skipped in play), the stage's name,
# and buttons to open it for editing or play it on its own. Drag a row to move the stage.
# Every change is saved to combat/stages/stage_list.tres at once.

const ARENA_SCENE := "res://combat/arena/arena.tscn"
const CHECK_COLUMN := 0
const NAME_COLUMN := 1
# The ids of the buttons on each row.
enum RowButton { EDIT, PLAY }

var list: StageList
var tree: Tree
var new_stage_dialog: ConfirmationDialog
var new_stage_name: LineEdit


func _init() -> void:
	title = "Combat stages"
	default_slot = DOCK_SLOT_LEFT_BR


func _ready() -> void:
	var rows := VBoxContainer.new()
	add_child(rows)
	var help := Label.new()
	help.text = "Played from top to bottom. Drag a stage to move it; untick it to skip it."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(help)
	rows.add_child(make_tree())
	var new_button := Button.new()
	new_button.text = "New stage"
	new_button.icon = editor_icon("Add")
	new_button.pressed.connect(ask_new_stage_name)
	rows.add_child(new_button)
	make_new_stage_dialog()
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(refresh)
	refresh()


func _exit_tree() -> void:
	var files := EditorInterface.get_resource_filesystem()
	if files.filesystem_changed.is_connected(refresh):
		files.filesystem_changed.disconnect(refresh)


func make_tree() -> Tree:
	tree = Tree.new()
	tree.hide_root = true
	tree.columns = 2
	# The checkbox column is only as wide as the checkbox, so clicking a stage's name selects
	# it without turning it on or off.
	tree.set_column_expand(CHECK_COLUMN, false)
	tree.set_column_custom_minimum_width(CHECK_COLUMN, 28)
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size.y = 200
	tree.item_edited.connect(_on_item_edited)
	tree.item_activated.connect(func(): open_stage(selected_stage()))
	tree.button_clicked.connect(_on_button_clicked)
	tree.set_drag_forwarding(_get_drag_data, _can_drop_data, _drop_data)
	# While dragging, a line between rows shows where the stage would go.
	tree.drop_mode_flags = Tree.DROP_MODE_INBETWEEN
	return tree


func editor_icon(icon: String) -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(icon, "EditorIcons")


# ---- The list ----

# Reads the list again, brings it up to date with the stage files, and shows it.
func refresh() -> void:
	list = StageList.load_list()
	if list.match_folder():
		save()
	var selected := selected_stage()
	tree.clear()
	var root := tree.create_item()
	var number := 0
	for stage in list.stages:
		var item := tree.create_item(root)
		var played := not list.is_skipped(stage)
		if played:
			number += 1
		item.set_metadata(0, stage)
		item.set_cell_mode(CHECK_COLUMN, TreeItem.CELL_MODE_CHECK)
		item.set_editable(CHECK_COLUMN, true)
		item.set_checked(CHECK_COLUMN, played)
		item.set_tooltip_text(CHECK_COLUMN, "Ticked: played. Unticked: skipped.")
		item.set_text(NAME_COLUMN, "%d. %s" % [number, stage_title(stage)] if played else "%s (skipped)" % stage_title(stage))
		item.set_tooltip_text(NAME_COLUMN, stage.resource_path)
		if not played:
			item.set_custom_color(NAME_COLUMN, EditorInterface.get_editor_theme().get_color("font_disabled_color", "Editor"))
		item.add_button(NAME_COLUMN, editor_icon("Edit"), RowButton.EDIT, false, "Open the stage to edit it")
		item.add_button(NAME_COLUMN, editor_icon("PlayScene"), RowButton.PLAY, false, "Play only this stage")
		if stage == selected:
			item.select(NAME_COLUMN)


# "managers_office.tscn" reads "Managers office".
func stage_title(stage: PackedScene) -> String:
	var words := stage.resource_path.get_file().get_basename().replace("_", " ")
	return words.left(1).to_upper() + words.substr(1)


func selected_stage() -> PackedScene:
	var item := tree.get_selected() if tree else null
	return item.get_metadata(0) if item else null


func save() -> void:
	ResourceSaver.save(list, StageList.PATH)


# ---- Clicks on a row ----

# The checkbox was clicked: ticked is played, unticked is skipped.
func _on_item_edited() -> void:
	var item := tree.get_edited()
	list.set_skipped(item.get_metadata(0), not item.is_checked(CHECK_COLUMN))
	save()
	refresh.call_deferred()


func _on_button_clicked(item: TreeItem, _column: int, id: int, _mouse_button: int) -> void:
	var stage: PackedScene = item.get_metadata(0)
	match id:
		RowButton.EDIT:
			open_stage(stage)
		RowButton.PLAY:
			EditorInterface.play_custom_scene(stage.resource_path)


func open_stage(stage: PackedScene) -> void:
	if stage:
		EditorInterface.open_scene_from_path(stage.resource_path)


# ---- Dragging a row to move the stage ----

func _get_drag_data(at_position: Vector2) -> Variant:
	var item := tree.get_item_at_position(at_position)
	if item == null:
		return null
	var preview := Label.new()
	preview.text = item.get_text(NAME_COLUMN)
	tree.set_drag_preview(preview)
	return {"combat_stage": item.get_metadata(0)}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("combat_stage")


# The stage goes above or below the row it was dropped on, or last if dropped below all rows.
func _drop_data(at_position: Vector2, data: Variant) -> void:
	var stage: PackedScene = data.combat_stage
	var target := tree.get_item_at_position(at_position)
	var place := list.stages.size()
	if target:
		place = list.stages.find(target.get_metadata(0))
		if tree.get_drop_section_at_position(at_position) > 0:
			place += 1
		# The stage leaves its old place first, which moves the places after it up by one.
		if list.stages.find(stage) < place:
			place -= 1
	list.move_to(stage, place)
	save()
	refresh()


# ---- New stages ----

func make_new_stage_dialog() -> void:
	new_stage_dialog = ConfirmationDialog.new()
	new_stage_dialog.title = "New combat stage"
	new_stage_dialog.ok_button_text = "Create"
	var rows := VBoxContainer.new()
	var label := Label.new()
	label.text = "Name of the stage. It is added at the end of the list."
	rows.add_child(label)
	new_stage_name = LineEdit.new()
	new_stage_name.placeholder_text = "coffee corner"
	rows.add_child(new_stage_name)
	new_stage_dialog.add_child(rows)
	new_stage_dialog.register_text_enter(new_stage_name)
	new_stage_dialog.confirmed.connect(create_stage)
	add_child(new_stage_dialog)


func ask_new_stage_name() -> void:
	new_stage_name.text = ""
	new_stage_dialog.popup_centered(Vector2i(360, 0))
	new_stage_name.grab_focus.call_deferred()


# Makes a scene that inherits the arena, adds it to the end of the list and opens it.
func create_stage() -> void:
	var path := StageList.FOLDER + file_name(new_stage_name.text) + ".tscn"
	if FileAccess.file_exists(path):
		push_error("Combat stages: %s already exists. Pick another name." % path)
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="%s" id="1_arena"]\n\n[node name="Arena" instance=ExtResource("1_arena")]\n' % ARENA_SCENE)
	file.close()
	EditorInterface.get_resource_filesystem().update_file(path)
	refresh()
	open_stage(load(path))
	print("Combat stages: made %s. Paint the room on Background and the pieces on Entities, then set the objective on the Arena node." % path)


# "Coffee corner!" becomes "coffee_corner": lowercase letters and digits, joined by "_".
func file_name(words: String) -> String:
	var result := ""
	for character in words.strip_edges().to_lower():
		if character in "abcdefghijklmnopqrstuvwxyz0123456789":
			result += character
		elif not result.ends_with("_"):
			result += "_"
	result = result.trim_prefix("_").trim_suffix("_")
	return result if not result.is_empty() else "new_stage"
