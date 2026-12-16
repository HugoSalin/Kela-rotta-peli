class_name ArenaCamera
extends Camera2D

# What part of the arena is on screen. It starts centered on the player and can be panned
# with the arrow keys or by dragging with the right or middle mouse button; C centers it on
# the player again. Its center can't leave the room, so some of the room is always in view.

# How fast the arrow keys pan, in pixels per second.
const PAN_SPEED := 1000.0

@onready var arena: Arena = get_parent()


func _ready() -> void:
	arena.ready.connect(center_on_player)
	# An illustration doesn't pan; whoever shows it places the camera.
	if arena.demo:
		set_process(false)
		set_process_unhandled_input(false)


func center_on_player() -> void:
	position = arena.grid.map_to_local(arena.player.cell)
	reset_smoothing()


func _process(delta: float) -> void:
	var direction := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	if direction != Vector2.ZERO:
		pan(direction * PAN_SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion and motion.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		# The room follows the mouse, so the camera moves the other way.
		pan(-motion.relative / zoom)
	elif event.is_action_pressed("camera_center"):
		center_on_player()


func pan(by: Vector2) -> void:
	var room := arena.view.room_bounds()
	position = (position + by).clamp(room.position, room.end)
