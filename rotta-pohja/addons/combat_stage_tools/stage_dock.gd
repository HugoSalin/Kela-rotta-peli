@tool
extends EditorDock

# The Combat stages dock: lists every stage in the order they are played. Here a stage can
# be moved up or down, turned off so the game skips it, opened, played on its own, and
# new stages can be made. Every change is saved to combat/stages/stage_list.tres at once.

const ARENA_SCENE := "res://combat/arena/arena.tscn"

var list: StageList
var tree: Tree
var up_button: Button
var down_button: Button
var open_button: Button
var play_button: Button
var new_stage_dialog: ConfirmationDialog
var new_stage_name: LineEdit


func _init() -> void:
	title = "Combat stages"
	default_slot = DOCK_SLOT_LEFT_BR


func _ready() -> void:
	var rows := VBoxContainer.new()
	add_child(rows)
	var help := Label.new()
	help.text = "Played from top to bottom. Untick a stage to leave it out of play. Double-click to open."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(help)
	tree = Tree.new()
	tree.hide_root = true
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size.y = 200
	tree.item_selected.connect(update_buttons)
	tree.item_edited.connect(_on_item_edited)
	tree.item_activated.connect(open_selected)
	rows.add_child(tree)
	var buttons := HBoxContainer.new()
	rows.add_child(buttons)
	up_button = add_button(buttons, "MoveUp", "Move up: played earlier", move_selected.bind(-1))
	down_button = add_button(buttons, "MoveDown", "Move down: played later", move_selected.bind(1))
	open_button = add_button(buttons, "Edit", "Open the stage to edit it", open_selected)
	play_button = add_button(buttons, "PlayScene", "Play only this stage", play_selected)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	var new_button := add_button(buttons, "Add", "Make a new stage", ask_new_stage_name)
	new_button.text = "New stage"
	make_new_stage_dialog()
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(refresh)
	refresh()


func _exit_tree() -> void:
	var files := EditorInterface.get_resource_filesystem()
	if files.filesystem_changed.is_connected(refresh):
		files.filesystem_changed.disconnect(refresh)


func add_button(row: HBoxContainer, icon: String, tooltip: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.icon = EditorInterface.get_editor_theme().get_icon(icon, "EditorIcons")
	button.tooltip_text = tooltip
	button.flat = true
	button.pressed.connect(on_pressed)
	row.add_child(button)
	return button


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
		item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
		item.set_editable(0, true)
		item.set_checked(0, played)
		item.set_text(0, "%d. %s" % [number, stage_title(stage)] if played else "%s (skipped)" % stage_title(stage))
		item.set_tooltip_text(0, stage.resource_path)
		item.set_metadata(0, stage)
		if not played:
			item.set_custom_color(0, EditorInterface.get_editor_theme().get_color("font_disabled_color", "Editor"))
		if stage == selected:
			item.select(0)
	update_buttons()


# "managers_office.tscn" reads "Managers office".
func stage_title(stage: PackedScene) -> String:
	var words := stage.resource_path.get_file().get_basename().replace("_", " ")
	return words.left(1).to_upper() + words.substr(1)


func selected_stage() -> PackedScene:
	var item := tree.get_selected() if tree else null
	return item.get_metadata(0) if item else null


func update_buttons() -> void:
	var stage := selected_stage()
	var place := list.stages.find(stage)
	up_button.disabled = stage == null or place == 0
	down_button.disabled = stage == null or place == list.stages.size() - 1
	open_button.disabled = stage == null
	play_button.disabled = stage == null


func save() -> void:
	ResourceSaver.save(list, StageList.PATH)


# ---- Changing the list ----

# The checkbox was clicked: ticked is played, unticked is skipped.
func _on_item_edited() -> void:
	var item := tree.get_edited()
	list.set_skipped(item.get_metadata(0), not item.is_checked(0))
	save()
	refresh.call_deferred()


func move_selected(by: int) -> void:
	list.move(selected_stage(), by)
	save()
	refresh()


func open_selected() -> void:
	if selected_stage():
		EditorInterface.open_scene_from_path(selected_stage().resource_path)


func play_selected() -> void:
	if selected_stage():
		EditorInterface.play_custom_scene(selected_stage().resource_path)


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
	EditorInterface.open_scene_from_path(path)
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
