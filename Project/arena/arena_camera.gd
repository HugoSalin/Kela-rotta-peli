class_name ArenaCamera
extends Camera2D

# What part of the arena is on screen. It starts on the middle of the room. From the
# player's first turn it follows the rat smoothly, as far as the room allows: a room that
# fits on screen stays still, and a bigger one scrolls without showing more of the outside
# than it must.
#
# Panning by hand stops the following until the player's next turn: the arrow keys,
# dragging with the right or middle mouse button, or dragging with a finger. C goes back
# to the middle of the room. The mouse wheel or a pinch zooms.

# How fast the arrow keys pan, in pixels per second.
const PAN_SPEED := 1000.0
# How quickly it catches up with the rat; higher is quicker.
const FOLLOW_SPEED := 5.0
const MIN_ZOOM := 0.3
const MAX_ZOOM := 1.2
# How far a finger moves before a touch is a drag rather than a tap, in screen pixels.
const DRAG_DISTANCE := 16.0
# Space the following keeps around the room, so the cells at its edges aren't under the
# labels at the top or the ability bar at the bottom.
const MARGIN := Vector2(60, 110)

@onready var arena: Arena = get_parent()

# Whether it is following the rat.
var following := false
# The fingers on the screen, by touch index, and where each is.
var touches: Dictionary[int, Vector2] = {}
# Whether the touch going on has become a drag or a pinch; lifting the finger then picks
# nothing (see Selection).
var touch_dragged := false
var touch_start := Vector2.ZERO


func _ready() -> void:
	arena.ready.connect(center)
	arena.turn_started.connect(start_following)
	# An illustration doesn't move; whoever shows it places the camera.
	if arena.demo:
		set_process(false)
		set_process_unhandled_input(false)


# The view a floor starts with: the middle of the room.
func center() -> void:
	following = false
	position = arena.view.room_bounds().get_center()
	reset_smoothing()


func start_following() -> void:
	following = true


func _process(delta: float) -> void:
	var direction := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	if direction != Vector2.ZERO:
		pan(direction * PAN_SPEED * delta)
	elif following:
		position = position.lerp(follow_target(), 1.0 - exp(-FOLLOW_SPEED * delta))


# Where following puts the camera: on the rat as it is drawn, moved toward the middle of
# the room as far as it takes to keep the view inside the room. Along a side where the
# whole room fits on screen, it is the middle of the room.
func follow_target() -> Vector2:
	var room := arena.view.room_bounds().grow_individual(MARGIN.x, MARGIN.y, MARGIN.x, MARGIN.y)
	var half_view := get_viewport_rect().size / zoom / 2
	var rat := arena.view.position_of(arena.player)
	var target := Vector2.ZERO
	for axis in 2:
		var low := room.position[axis] + half_view[axis]
		var high := room.end[axis] - half_view[axis]
		target[axis] = (low + high) / 2 if low > high else clampf(rat[axis], low, high)
	return target


# ---- Panning and zooming by hand ----

func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	var button := event as InputEventMouseButton
	if motion and motion.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		# The room follows the mouse, so the camera moves the other way.
		pan(-motion.relative / zoom)
	elif button and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_by(1.1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.1)
	elif event is InputEventScreenTouch:
		touch(event)
	elif event is InputEventScreenDrag:
		drag(event)
	elif event.is_action_pressed("camera_center"):
		center()


func touch(event: InputEventScreenTouch) -> void:
	if not event.pressed:
		touches.erase(event.index)
		return
	touches[event.index] = event.position
	if touches.size() == 1:
		touch_dragged = false
		touch_start = event.position
	else:
		# A second finger: a pinch, not a tap.
		touch_dragged = true


# One finger pans once it has moved far enough; two fingers zoom.
func drag(event: InputEventScreenDrag) -> void:
	if not touches.has(event.index):
		return
	if touches.size() >= 2:
		var other: Vector2 = touches[touches.keys().filter(func(index): return index != event.index)[0]]
		var before: float = touches[event.index].distance_to(other)
		if before > 0:
			zoom_by(event.position.distance_to(other) / before)
	elif touch_dragged or event.position.distance_to(touch_start) > DRAG_DISTANCE:
		touch_dragged = true
		pan(-event.relative / zoom)
	touches[event.index] = event.position


# Moves the camera by hand. Its center can't leave the room, so some of the room is always
# in view.
func pan(by: Vector2) -> void:
	following = false
	var room := arena.view.room_bounds()
	position = (position + by).clamp(room.position, room.end)


func zoom_by(factor: float) -> void:
	zoom = Vector2.ONE * clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
