class_name IntroBoard
extends SubViewportContainer

# A small live board on a How to play page. It runs a real arena, `board`, as an
# illustration: the game's own view draws it, so it always shows the current pieces, skins,
# green pickable cells, red danger cells and dash warnings. A board is a scene that inherits
# arena.tscn, painted like a stage; they are in combat/intro/boards/.

const BOARD_SIZE := Vector2i(380, 260)

@export var board: PackedScene
# The ability whose pickable cells are shown in green, by its number key (1 to 4).
@export_range(1, 4) var ability := 1
# Every rival dashes on its next turn, so its warning and the red danger cells show.
@export var rivals_warn := false

var arena: Arena


func _ready() -> void:
	stretch = true
	custom_minimum_size = BOARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.size = BOARD_SIZE
	add_child(viewport)
	arena = board.instantiate()
	arena.demo = true
	viewport.add_child(arena)
	if rivals_warn:
		for enemy in arena.enemies():
			enemy.turns_until_dash = 1
			enemy.aim()
	arena.danger_is_stale = true
	arena.selection.select(ability - 1)
	arena.view.finish()
	fit_camera()


# The whole room fills the board.
func fit_camera() -> void:
	var room := arena.view.room_bounds()
	var camera: Camera2D = arena.get_node("Camera")
	camera.position = room.get_center()
	var scale: float = min(BOARD_SIZE.x / room.size.x, BOARD_SIZE.y / room.size.y) * 0.95
	camera.zoom = Vector2(scale, scale)
