extends SceneTree

# Tests the combat rules, view and stages, mostly by pressing keys the way a player would.
# Each check prints a line only when it fails. Run from the repository root; it exits with 1
# if any check failed:
#   timeout 40 godot --headless --path Project --script res://tests/arena_test.gd
#
# Key strings for press(): W A S D move the cursor, E picks the cell under it, 1-4 choose
# an ability.

const KEYS := {"W": "combat_up", "S": "combat_down", "A": "combat_left", "D": "combat_right", "E": "ui_accept", "1": "combat_ability_1", "2": "combat_ability_2", "3": "combat_ability_3", "4": "combat_ability_4"}
const FAR := Vector2i(8, 6)
# The stages the game plays, in order.
var stages := StageList.load_list().playable()

var arena: Arena
var results: Array[bool] = []
var checks := 0
var fails := 0
var net := FakeNet.new()


# The internet as the online high scores see it: answers each request a frame later with
# the next of `replies` (the last one again once they run out), and keeps what was asked.
class FakeNet:
	var tree: SceneTree
	var requests: Array = []
	var replies: Array = [{"code": 0, "body": ""}]

	func answer(url: String, method: int, body: String) -> Dictionary:
		requests.append({"url": url, "method": method, "body": JSON.parse_string(body)})
		var reply: Dictionary = replies[0] if replies.size() == 1 else replies.pop_front()
		await tree.process_frame
		return reply

	func reply(code: int, body := "") -> void:
		replies = [{"code": code, "body": body}]


func check(what: String, actual, expected) -> void:
	checks += 1
	if actual != expected:
		fails += 1
		print("FAIL %s | expected %s | actual %s" % [what, expected, actual])


# Starts a fresh arena (arena.tscn: a 9 by 7 room) with the player and plain enemies on the
# given cells. `paint` may change the arena's tile layers before it starts.
func setup(player: Vector2i, enemy_cells: Array, paint := func(_painted: Arena): pass) -> void:
	if arena:
		arena.free()
	arena = load("res://arena/arena.tscn").instantiate()
	paint.call(arena)
	root.add_child(arena)
	arena.combat_finished.connect(func(won): results.append(won))
	results.clear()
	arena.player.cell = player
	arena.selection.point = arena.selection.cell_to_point(player)
	for cell in enemy_cells:
		arena.add(Enemy.new(cell))
	arena.view.finish()


# For setup(): paints these kinds of piece on the cells, in place of the tiles of arena.tscn.
func pieces(kinds: Dictionary[Vector2i, String]) -> Callable:
	return func(painted: Arena):
		var tiles: TileMapLayer = painted.get_node("Entities")
		tiles.clear()
		for cell in kinds:
			tiles.set_cell(cell, Kinds.source_id(kinds[cell]), Kinds.PIECE_TILE)


func desks() -> Array:
	return arena.entities.filter(func(entity): return entity is Desk).map(func(entity): return entity.cell)


func set_desks(cells: Array) -> void:
	replace(Desk, cells)


func set_pillars(cells: Array) -> void:
	replace(Pillar, cells)


# Removes every entity of the kind and puts one on each of the cells.
func replace(kind: Script, cells: Array) -> void:
	for entity in arena.entities.duplicate():
		if is_instance_of(entity, kind):
			arena.remove(entity)
	for cell in cells:
		arena.add(kind.new(cell))


func press_one(key: String) -> void:
	var event := InputEventAction.new()
	event.action = KEYS[key]
	event.pressed = true
	arena.selection._unhandled_input(event)


# The ability buttons' texts and the prompt under them.
func ability_line() -> String:
	return "   ".join(arena.view.ability_buttons.map(func(button): return button.text)) + "\n" + arena.view.prompt_label.text


# Moves the mouse to the cell and, if asked, clicks there.
func mouse(cell: Vector2i, click := false) -> void:
	var event: InputEventMouse = InputEventMouseButton.new() if click else InputEventMouseMotion.new()
	event.position = arena.grid.get_global_transform_with_canvas() * arena.grid.map_to_local(cell)
	if click:
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
	arena.selection._unhandled_input(event)
	arena.view.finish()


# Presses the keys and skips the animation of the last turn.
func press(keys: String) -> void:
	for key in keys:
		press_one(key)
	arena.view.finish()


# The cursor's position relative to the player's start cell, and whether it is on a seam.
func cursor_after(player: Vector2i, reach: int, keys: String) -> Array:
	setup(player, [])
	arena.selection.ability.reaches[0] = reach
	press(keys)
	return [arena.selection.point_position(arena.selection.point) - arena.grid.map_to_local(player), arena.selection.is_seam(arena.selection.point)]


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# No test reaches the internet: the online high scores answer from `net`.
	online().project = ""
	net.tree = self
	online().transport = net.answer
	test_grid()
	test_layout()
	test_camera()
	test_room()
	test_decor()
	test_kinds()
	test_skins()
	test_cursor()
	test_turns()
	test_queue_number()
	test_dash()
	test_shove()
	test_danger()
	test_throw_paper()
	test_throw_desk()
	test_dash_ability()
	await test_signals()
	test_animation_with_many_enemies()
	test_several_enemies()
	test_mouse()
	test_touch()
	test_slide_danger()
	test_take_back()
	test_talk()
	test_boss()
	test_dialogue()
	await test_cards()
	test_intro()
	test_stage_list()
	test_translations()
	test_finnish()
	test_stages_can_be_won()
	test_save_data()
	test_high_scores()
	await test_online_scores()
	test_export_presets()
	await test_game()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)


func test_grid() -> void:
	setup(Vector2i(4, 3), [])
	var wrong_points := 0
	var wrong_distances := 0
	for cell in arena.grid.cells:
		var point := arena.selection.cell_to_point(cell)
		if arena.selection.is_seam(point) or arena.selection.point_to_cell(point) != cell or arena.selection.point_position(point) != arena.grid.map_to_local(cell):
			wrong_points += 1
		for neighbor in arena.grid.get_surrounding_cells(cell):
			if arena.grid.distance(cell, neighbor) != 1:
				wrong_distances += 1
	check("cells whose lattice point is wrong", wrong_points, 0)
	check("neighbors not at distance 1", wrong_distances, 0)
	check("distance corner to corner", arena.grid.distance(Vector2i(0, 0), Vector2i(8, 6)), 10)
	check("cells to pick in the middle: the neighbors and the player's own", arena.selection.action_cells().size(), 7)
	setup(Vector2i(0, 0), [])
	check("cells to pick in a corner", arena.selection.action_cells().size(), 3)


func test_layout() -> void:
	setup(Vector2i(4, 3), [])
	check("the ability buttons fit in their bar", arena.view.ability_bar.get_combined_minimum_size().x <= arena.view.ability_bar.size.x, true)
	var screen := root.get_visible_rect()
	var labels := [arena.view.status_label, arena.view.ability_bar, arena.view.prompt_label]
	check("the labels and buttons are on a layer of their own, inside the window, so the camera doesn't move them", labels.map(func(label): return label.get_parent() is CanvasLayer and screen.encloses(label.get_global_rect())), [true, true, true])


func test_camera() -> void:
	if arena:
		arena.free()
	arena = load(StageList.FOLDER + "open_office.tscn").instantiate()
	root.add_child(arena)
	var camera: ArenaCamera = arena.get_node("Camera")
	var middle := arena.view.room_bounds().get_center()
	check("the camera starts on the middle of the room, not following", [camera.is_current(), camera.position, camera.following], [true, middle, false])
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(40, 30)
	drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
	# From the middle of the room, so the drags don't reach its edge.
	camera.position = arena.view.room_bounds().get_center()
	var start := camera.position
	camera._unhandled_input(drag)
	check("dragging with the right button pans: the room follows the mouse", camera.position, start - Vector2(40, 30) / camera.zoom)
	drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	camera._unhandled_input(drag)
	check("so does the middle button", camera.position, start - Vector2(80, 60) / camera.zoom)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	camera._unhandled_input(drag)
	check("the left button doesn't pan", camera.position, start - Vector2(80, 60) / camera.zoom)
	camera.pan(Vector2(100000, -100000))
	var room := arena.view.room_bounds()
	check("the camera's center stays inside the room", camera.position, Vector2(room.end.x, room.position.y))
	var center := InputEventAction.new()
	center.action = "camera_center"
	center.pressed = true
	camera._unhandled_input(center)
	check("C centers it on the room again", camera.position, middle)
	test_camera_follow(camera)
	test_touch_camera(camera)
	check("the arrow keys pan the camera, and only WASD moves the cursor", [InputMap.action_get_events("camera_up")[0].physical_keycode, InputMap.action_get_events("combat_up").map(func(key): return key.physical_keycode)], [KEY_UP, [KEY_W]])


# From the player's first turn the camera follows the rat, within the room.
func test_camera_follow(camera: ArenaCamera) -> void:
	var wait: Array[Vector2i] = [arena.player.cell]
	arena.take_turn(arena.player.abilities[0], wait)
	arena.view.finish()
	check("a turn starts the following", camera.following, true)
	var room := arena.view.room_bounds().grow_individual(ArenaCamera.MARGIN.x, ArenaCamera.MARGIN.y, ArenaCamera.MARGIN.x, ArenaCamera.MARGIN.y)
	camera.zoom = Vector2.ONE * ArenaCamera.MIN_ZOOM
	camera._process(10.0)
	check("zoomed out, the whole room fits and the camera stays on its middle", camera.position.distance_to(room.get_center()) < 1.0, true)
	camera.zoom = Vector2.ONE * ArenaCamera.MAX_ZOOM
	camera._process(10.0)
	var half_view := camera.get_viewport_rect().size / camera.zoom / 2
	var rat := arena.view.position_of(arena.player)
	check("zoomed in, it catches up with the rat", camera.position.distance_to(camera.follow_target()) < 1.0, true)
	check("the rat is at the room's left edge: the view stops at the edge", camera.follow_target().x, room.position.x + half_view.x)
	check("the rat is in the middle row: up and down the view is on it", camera.follow_target().y, rat.y)
	camera.zoom = Vector2.ONE * 0.6
	camera.pan(Vector2(10, 10))
	check("panning by hand stops the following", camera.following, false)


func touch_event(index: int, at: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	return event


func drag_event(index: int, at: Vector2, relative: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = relative
	return event


# One finger drags the room along once it has moved far enough; two fingers pinch to zoom.
func test_touch_camera(camera: ArenaCamera) -> void:
	camera.zoom = Vector2.ONE * 0.6
	camera.position = arena.view.room_bounds().get_center()
	var start := camera.position
	camera._unhandled_input(touch_event(0, Vector2(500, 300), true))
	camera._unhandled_input(drag_event(0, Vector2(505, 300), Vector2(5, 0)))
	check("a finger moving a little is still a tap", [camera.position, camera.touch_dragged], [start, false])
	camera._unhandled_input(drag_event(0, Vector2(540, 300), Vector2(35, 0)))
	check("moving further, it drags the room along", [camera.position, camera.touch_dragged], [start - Vector2(35, 0) / camera.zoom, true])
	camera._unhandled_input(touch_event(0, Vector2(540, 300), false))
	camera._unhandled_input(touch_event(0, Vector2(400, 300), true))
	camera._unhandled_input(touch_event(1, Vector2(600, 300), true))
	camera._unhandled_input(drag_event(1, Vector2(700, 300), Vector2(100, 0)))
	check("two fingers moving apart zoom in", [is_equal_approx(camera.zoom.x, 0.9), camera.touch_dragged], [true, true])
	camera._unhandled_input(touch_event(1, Vector2(700, 300), false))
	camera._unhandled_input(touch_event(0, Vector2(400, 300), false))


func test_kinds() -> void:
	var kinds := Kinds.ALL.keys()
	var painted: Dictionary[Vector2i, String] = {}
	for index in kinds.size():
		painted[Vector2i(index % 9, index / 9)] = kinds[index]
	setup(Vector2i(0, 0), [], pieces(painted))
	var wrong := 0
	for cell in painted:
		var kind: Dictionary = Kinds.ALL[painted[cell]]
		if not arena.entities.any(func(entity): return entity.cell == cell and entity.get_script() == kind.type):
			wrong += 1
	check("a painted tile of each kind puts that piece on its cell", [arena.entities.size(), wrong], [kinds.size(), 0])
	check("a kind's properties are set on its piece", arena.entities.filter(func(entity): return entity is Document).map(func(entity): return entity.title()), ["the application", "the CV", "the ID card"])


# A room with a hole in the middle and a cell added outside the 9 by 7 of arena.tscn.
func test_room() -> void:
	setup(Vector2i(4, 2), [Vector2i(4, 4)], func(painted: Arena):
		var background: TileMapLayer = painted.get_node("Background")
		background.erase_cell(Vector2i(4, 3))
		background.set_cell(Vector2i(9, 0), 0, Kinds.FLOOR_TILE))
	check("the room's cells are the painted ones", [arena.grid.cells.size(), arena.grid.has(Vector2i(4, 3)), arena.grid.has(Vector2i(9, 0))], [63, false, true])
	check("the painted floor is shown, the painted pieces are not: the view draws them", [arena.grid.visible, arena.entity_tiles.visible], [true, false])
	check("a hole can't be walked on", arena.selection.action_cells().has(Vector2i(4, 3)), false)
	check("a hole blocks sight, as a wall does", [arena.has_line_of_sight(Vector2i(4, 2), Vector2i(4, 4)), arena.has_line_of_sight(Vector2i(3, 2), Vector2i(3, 4))], [false, true])
	press("2")
	check("so paperwork can't be thrown across it", arena.selection.action_cells(), [])
	check("enemies walk around it", arena.path_step(arena.enemies()[0], arena.player.cell) in [Vector2i(3, 3), Vector2i(5, 3)], true)


# Other floor tiles, and tiles on the decor layers, change only the look.
func test_decor() -> void:
	setup(Vector2i(4, 3), [], func(painted: Arena):
		var background: TileMapLayer = painted.get_node("Background")
		background.set_cell(Vector2i(4, 2), 0, Vector2i(2, 0))
		for layer in ["Backdrop", "Decor"]:
			var decor: TileMapLayer = painted.get_node(layer)
			for x in range(-4, 30):
				for y in range(-4, 30):
					decor.set_cell(Vector2i(x, y), 0, Vector2i(0, 0)))
	check("a cell with another floor tile is floor too", [arena.grid.cells.size(), arena.grid.has(Vector2i(4, 2))], [63, true])
	check("tiles on Backdrop and Decor add no cells, pieces or walls", [arena.entities.size(), arena.selection.action_cells().size()], [1, 7])
	check("the backdrop is drawn under the floor and the decor over it", [arena.get_node("Backdrop").z_index < arena.grid.z_index, arena.get_node("Decor").get_index() > arena.grid.get_index()], [true, true])


func test_skins() -> void:
	var skin: PieceSkin = load(Kinds.SKIN_FOLDER + "desk.tres")
	var saved := [skin.texture, skin.fit, skin.scale, skin.offset]
	skin.texture = null
	skin.fit = true
	skin.scale = 1.0
	skin.offset = Vector2.ZERO
	check("a kind's skin without a texture, or no skin, leaves its plain shape", [Kinds.skin("desk"), Kinds.skin("no such kind")], [null, null])
	setup(Vector2i(4, 3), [Vector2i(4, 0)], pieces({Vector2i(4, 3): "player", Vector2i(2, 2): "desk", Vector2i(6, 2): "elevator"}))
	check("a painted piece knows its kind", arena.entities.map(func(entity): return entity.kind), ["desk", "player", "elevator", ""])
	var texture := PlaceholderTexture2D.new()
	texture.size = Vector2(256, 64)
	skin.texture = texture
	check("a skin with a texture is used", Kinds.skin("desk"), skin)
	check("which is fitted to a cell, keeping its shape", skin.rect_at(Vector2(100, 100)), Rect2(Vector2(36, 84), Vector2(128, 32)))
	skin.scale = 2.0
	skin.offset = Vector2(0, -10)
	check("then scaled and moved", skin.rect_at(Vector2(100, 100)), Rect2(Vector2(-28, 58), Vector2(256, 64)))
	skin.fit = false
	skin.scale = 1.0
	check("or drawn at its own size", skin.rect_at(Vector2.ZERO).size, Vector2(256, 64))
	var goal: Entity = Goal.new(Vector2i(0, 0))
	arena.add(goal)
	check("a goal is drawn faded only while locked", goal.faded(), false)
	arena.add(Keycard.new(Vector2i(1, 1)))
	var rival: Entity = arena.enemies()[0]
	rival.stunned_turns = 1
	arena.view.finish()
	check("a stunned rival and a locked goal are drawn faded", [arena.view.drawn[rival].look.faded, arena.view.drawn[goal].look.faded], [true, true])
	skin.texture = saved[0]
	skin.fit = saved[1]
	skin.scale = saved[2]
	skin.offset = saved[3]


func test_mouse() -> void:
	setup(Vector2i(4, 3), [Vector2i(4, 0)])
	arena.enemies()[0].stunned_turns = 99
	mouse(Vector2i(4, 2))
	check("the mouse puts the cursor on the cell under it", [arena.selection.point, arena.player.cell], [arena.selection.cell_to_point(Vector2i(4, 2)), Vector2i(4, 3)])
	mouse(Vector2i(8, 6))
	check("but not outside the reach", arena.selection.point, arena.selection.cell_to_point(Vector2i(4, 2)))
	mouse(Vector2i(4, 2), true)
	check("a click picks the cell", arena.player.cell, Vector2i(4, 2))
	arena.view.ability_buttons[1].pressed.emit()
	check("a click on an ability's button chooses it", arena.selection.ability.title, "Throw paperwork")
	mouse(Vector2i(4, 0), true)
	check("and a click on a rival throws", arena.enemies()[0].health, 2)


func test_cards() -> void:
	CardPanel.seen.clear()
	setup(Vector2i(4, 3), [], pieces({Vector2i(4, 3): "player", Vector2i(1, 1): "enemy", Vector2i(2, 1): "desk", Vector2i(6, 5): "enemy"}))
	var cards: CardPanel = arena.get_node("Cards")
	var confirm := InputEventAction.new()
	confirm.action = "ui_accept"
	confirm.pressed = true
	check("the kinds met for the first time show together, one card each", [cards.visible, cards.title_label.text, card_titles(cards), cards.close_button.text], [true, "New on this floor", ["Rival", "Desk", "Joona"], "Start"])
	check("a piece's card shows its picture", cards.grid.get_child(0).get_child(0).get_child(0) is PieceIcon, true)
	cards._input(confirm)
	check("confirming closes it", cards.visible, false)
	setup(Vector2i(4, 3), [], pieces({Vector2i(4, 3): "player", Vector2i(2, 1): "desk", Vector2i(3, 1): "pillar"}))
	cards = arena.get_node("Cards")
	check("only kinds not met before are shown", card_titles(cards), ["Pillar"])
	cards.close_button.pressed.emit()
	check("the button closes it", cards.visible, false)
	setup(Vector2i(4, 3), [])
	cards = arena.get_node("Cards")
	check("a floor of kinds met before shows none", cards.visible, false)
	var many: Array[Card] = []
	for index in 12:
		many.append(Card.new("Card %d" % index, "Some text that is long enough to wrap onto a second line of the card."))
	cards.show_cards("Many", many)
	await process_frame
	await process_frame
	check("many cards scroll inside the grid", [cards.grid.columns, cards.scroll.custom_minimum_size.y, cards.grid.get_combined_minimum_size().y > CardPanel.MAX_GRID_HEIGHT], [2, float(CardPanel.MAX_GRID_HEIGHT), true])
	cards.hide()
	arena.view.ability_bar.get_child(7).pressed.emit()
	check("the ? after an ability shows its card", [cards.visible, cards.title_label.text, card_titles(cards), cards.close_button.text], [true, "Ability", ["Dash"], "Close"])
	cards.hide()


func card_titles(cards: CardPanel) -> Array:
	var titles := []
	for view in cards.grid.get_children():
		if not view.is_queued_for_deletion():
			titles.append(view.get_child(0).get_child(-1).get_child(0).text)
	return titles


func test_intro() -> void:
	var intro: Intro = load("res://intro/intro.tscn").instantiate()
	root.add_child(intro)
	var boards := intro.find_children("*", "IntroBoard", true, false)
	check("every page has a board", [intro.pages.get_child_count(), boards.size()], [6, 6])
	for board: IntroBoard in boards:
		check("%s board is an illustration" % board.get_parent().name, [board.arena.demo, board.arena.has_node("Hud") and board.arena.get_node("Hud").visible, board.arena.player != null, board.arena.get_node("Cards").visible], [true, false, true, false])
	var dash: IntroBoard = boards[3]
	check("the dash board shows where the dash catches the player", [dash.arena.enemies()[0].turns_until_dash, dash.arena.danger.is_empty()], [1, false])
	check("the turn board shows the cells Move reaches", boards[1].arena.selection.ability.title, "Move / Shove")
	check("the first page shows", [intro.page, intro.pages.get_child(0).visible, intro.pages.get_child(1).visible, intro.back_button.disabled, intro.page_label.text], [0, true, false, true, "1 / 6"])
	intro.next_button.pressed.emit()
	check("Next turns the page", [intro.page, intro.pages.get_child(0).visible, intro.pages.get_child(1).visible, intro.back_button.disabled], [1, false, true, false])
	intro.back_button.pressed.emit()
	check("Back turns it back", intro.page, 0)
	var closed := [false]
	intro.closed.connect(func(): closed[0] = true)
	for page in 5:
		intro.turn_page(1)
	check("the last page starts the game", [intro.page, intro.next_button.text], [5, "Start"])
	intro.turn_page(1)
	check("and Start closes the pages", [closed[0], intro.is_queued_for_deletion()], [true, true])
	intro.free()


func test_cursor() -> void:
	for start in [Vector2i(4, 3), Vector2i(3, 3)]:
		for c in [
			# Seams and the cells beside them
			[1, "D", Vector2(120, 0), true], [1, "DW", Vector2(120, -70), false], [1, "DS", Vector2(120, 70), false],
			[1, "A", Vector2(-120, 0), true], [1, "AW", Vector2(-120, -70), false], [1, "AS", Vector2(-120, 70), false],
			[1, "W", Vector2(0, -70), true], [1, "WW", Vector2(0, -140), false], [1, "WD", Vector2(120, -70), false],
			[1, "S", Vector2(0, 70), true], [1, "SS", Vector2(0, 140), false], [1, "SA", Vector2(-120, 70), false],
			[1, "DWAS", Vector2(0, 0), false], [1, "WWS", Vector2(0, -70), true], [1, "SSW", Vector2(0, 70), true],
			# Points that aren't allowed
			[1, "DD", Vector2(120, 0), true], [1, "WWW", Vector2(0, -140), false], [1, "DWD", Vector2(120, -70), false],
			[3, "DD", Vector2(240, 0), false], [3, "DDD", Vector2(360, 0), true], [3, "DDDD", Vector2(360, 0), true],
			[3, "DDDW", Vector2(360, -70), false], [3, "DDDWWD", Vector2(360, -140), true],
			[3, "WWWWWW", Vector2(0, -420), false], [3, "DSSSSS", Vector2(120, 350), false],
			# On to the diagonal cell when exactly one is allowed
			[1, "WWD", Vector2(120, -70), false], [1, "WWA", Vector2(-120, -70), false], [1, "SSD", Vector2(120, 70), false],
			[1, "DSS", Vector2(0, 140), false], [1, "ASS", Vector2(0, 140), false], [1, "DWW", Vector2(0, -140), false],
			[1, "AWW", Vector2(0, -140), false], [3, "WWWWWWD", Vector2(120, -350), false],
			[3, "DSSSSSS", Vector2(0, 420), false],
		]:
			check("%s range %d %s" % [start, c[0], c[1]], cursor_after(start, c[0], c[1]), [c[2], c[3]])
	cursor_after(Vector2i(4, 3), 99, "DDDDDDDDDDDD")
	check("right edge", arena.selection.point, arena.selection.cell_to_point(Vector2i(8, 3)))
	cursor_after(Vector2i(4, 3), 99, "WWWWWWWWWWWW")
	check("top edge", arena.selection.point, arena.selection.cell_to_point(Vector2i(4, 0)))
	check("bottom row, odd column: D goes to the only cell", cursor_after(Vector2i(5, 6), 1, "D"), [Vector2(120, -70), false])
	check("bottom row: S does nothing", cursor_after(Vector2i(4, 6), 1, "S"), [Vector2(0, 0), false])
	check("corner: A does nothing", cursor_after(Vector2i(0, 0), 1, "A"), [Vector2(0, 0), false])


func test_turns() -> void:
	setup(Vector2i(4, 3), [FAR])
	press("DE")
	check("confirm on a seam: no move, no turn", [arena.player.cell, arena.enemies()[0].cell], [Vector2i(4, 3), FAR])
	press("AE")
	check("confirm on own cell: no move, the turn passes", [arena.player.cell, arena.grid.distance(arena.enemies()[0].cell, FAR), arena.enemies()[0].turns_until_dash], [Vector2i(4, 3), 1, 2])
	press("2DDE")
	check("confirm on a cell in reach that can't be picked: no turn", [arena.selection.point, arena.selection.ability.title, arena.enemies()[0].turns_until_dash], [arena.selection.cell_to_point(Vector2i(6, 3)), "Throw paperwork", 2])

	setup(Vector2i(4, 3), [FAR])
	press("DWE")
	check("move to a neighbor", arena.player.cell, Vector2i(5, 2))
	check("cursor on the player after a move", arena.selection.point, arena.selection.cell_to_point(Vector2i(5, 2)))
	check("rival steps one closer", arena.grid.distance(arena.enemies()[0].cell, Vector2i(5, 2)), arena.grid.distance(FAR, Vector2i(5, 2)) - 1)
	check("not finished", [arena.finished, results], [false, []])

	setup(Vector2i(4, 3), [Vector2i(4, 2)])
	press("WWE")
	check("confirm on a rival's cell: no move, no turn", [arena.player.cell, arena.finished], [Vector2i(4, 3), false])

	setup(Vector2i(4, 3), [Vector2i(6, 3)])
	press("DSE")
	check("ending a turn next to a rival loses", [arena.player.cell, arena.finished, results], [Vector2i(5, 3), true, [false]])
	check("loss text", arena.view.status_label.text, "A rival grabbed your application.")
	press("AWE")
	check("no input after the end", [arena.player.cell, arena.selection.point, results], [Vector2i(5, 3), arena.selection.cell_to_point(Vector2i(5, 3)), [false]])

	setup(Vector2i(4, 3), [Vector2i(6, 3)])
	for key in "DSE":
		press_one(key)
	check("the ending waits for the animation", [arena.finished, results, arena.view.status_label.text], [true, [], ""])
	check("the player is still drawn on the old cell", arena.view.position_of(arena.player), arena.grid.map_to_local(Vector2i(4, 3)))
	arena.view.finish()
	arena.view.finish()
	check("the ending is announced once", results, [false])

	setup(Vector2i(7, 3), [Vector2i(5, 3)])
	arena.add(Goal.new(Vector2i(8, 3)))
	arena.goal_name = "HR desk"
	arena.view.finish()
	check("objective text for a place", arena.view.status_label.text, "Reach the HR desk.")
	press("DWE")
	check("reaching the goal wins", [arena.player.cell, arena.finished, results], [Vector2i(8, 3), true, [true]])
	check("win text", arena.view.status_label.text, "You reached the HR desk.")
	check("rival does not act after a win", arena.enemies()[0].cell, Vector2i(5, 3))

	setup(Vector2i(0, 3), [Vector2i(6, 2), Vector2i(6, 3)])
	var shared := 0
	for keys in ["WWE", "SSE", "WWE", "SSE"]:
		press(keys)
		if arena.enemies()[0].cell == arena.enemies()[1].cell:
			shared += 1
	check("turns where two rivals share a cell", shared, 0)
	check("pieces are drawn on their cells after the animation", [arena.view.position_of(arena.player), arena.view.position_of(arena.enemies()[0])], [arena.grid.map_to_local(arena.player.cell), arena.grid.map_to_local(arena.enemies()[0].cell)])
	check("both rivals came closer", [arena.grid.distance(arena.enemies()[0].cell, arena.player.cell) < 6, arena.grid.distance(arena.enemies()[1].cell, arena.player.cell) < 6], [true, true])


func test_queue_number() -> void:
	setup(Vector2i(4, 3), [])
	arena.turns_left = 2
	arena.view.finish()
	check("objective text for the queue", arena.view.status_label.text, "Hold out for 2 more turns until your number is called.")
	press("WWE")
	check("one turn waited", [arena.turns_left, arena.finished, arena.view.status_label.text], [1, false, "Hold out for 1 more turn until your number is called."])
	press("SSE")
	check("the queue number wins", [arena.finished, results, arena.view.status_label.text], [true, [true], "Your number was called."])

	setup(Vector2i(4, 3), [Vector2i(6, 3)])
	arena.turns_left = 1
	press("DSE")
	check("a grab on the last turn still loses", results, [false])


func test_dash() -> void:
	setup(Vector2i(0, 3), [Vector2i(8, 3)])
	var steps: Array[int] = []
	var warnings: Array[bool] = []
	for keys in ["WWE", "SSE", "WWE", "SSE", "WWE"]:
		var before := arena.enemies()[0].cell
		press(keys)
		steps.append(arena.grid.distance(before, arena.enemies()[0].cell))
		warnings.append(arena.enemies()[0].turns_until_dash == 1)
	check("a rival moves two cells on every third turn", steps, [1, 1, 2, 1, 1])
	check("the warning shows on the turn before a dash", warnings, [false, true, false, false, true])

	var dash_start := arena.enemies()[0].cell
	var side: int = arena.enemies()[0].dash_side
	check("the dash line is fixed when the warning starts", side != HexGrid.NO_SIDE, true)
	check("the preview shows the line", arena.enemies()[0].dash_cells(), [arena.grid.get_neighbor_cell(dash_start, side), arena.grid.get_neighbor_cell(arena.grid.get_neighbor_cell(dash_start, side), side)])
	press("SSE")
	check("the dash follows the line whatever the player did", arena.enemies()[0].cell, arena.grid.get_neighbor_cell(arena.grid.get_neighbor_cell(dash_start, side), side))
	check("no line after the dash", arena.enemies()[0].dash_side, HexGrid.NO_SIDE)

	for c in [
		["past a player who steps off the line", Vector2i(4, 3), "DSE", [], Vector2i(4, 2), []],
		["onto a player on the line", Vector2i(4, 3), "WWE", [], Vector2i(4, 2), [false]],
		["and grabs a player next to where it ends", Vector2i(4, 3), "DWE", [], Vector2i(4, 2), [false]],
		["up to a desk", Vector2i(4, 5), "DSE", [Vector2i(4, 2)], Vector2i(4, 1), []],
	]:
		setup(c[1], [Vector2i(4, 0)])
		set_desks(c[3])
		arena.enemies()[0].turns_until_dash = 1
		arena.enemies()[0].dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
		press(c[2])
		check("a dash goes %s" % c[0], [arena.enemies()[0].cell, results], [c[4], c[5]])

	setup(Vector2i(4, 1), [Vector2i(4, 0)])
	arena.enemies()[0].turns_until_dash = 1
	arena.enemies()[0].dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	check("a player on the line does not shorten the preview", [arena.danger_cells().size(), Vector2i(4, 2) in arena.danger_cells(), Vector2i(4, 3) in arena.danger_cells()], [7, true, true])
	check("and the preview leaves the board as it was", [arena.enemies()[0].cell, arena.enemies()[0].turns_until_dash, arena.enemies()[0].dash_side, arena.finished], [Vector2i(4, 0), 1, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, false])

	setup(Vector2i(4, 4), [Vector2i(4, 1)])
	set_desks([Vector2i(4, 2)])
	press("SSE")
	check("a rival walks around a desk", arena.enemies()[0].cell in [Vector2i(3, 1), Vector2i(5, 1)], true)
	press("SSE")
	press("AWE")
	press("DWE")
	check("and reaches the player's side of it", arena.enemies()[0].cell.y >= 2, true)


func test_shove() -> void:
	setup(Vector2i(4, 3), [Vector2i(4, 2)])
	press("WWE")
	var enemy := arena.enemies()[0]
	check("shove into free floor: pushed back, no motivation lost, skips one turn", [arena.player.cell, enemy.health, enemy.stunned_turns, enemy.turns_until_dash, enemy.cell], [Vector2i(4, 3), 3, 0, 3, Vector2i(4, 1)])
	press("SSSSE")
	check("then it acts again", [enemy.cell, enemy.turns_until_dash], [Vector2i(4, 2), 2])

	for blocked in ["desk", "edge"]:
		var player := Vector2i(4, 1) if blocked == "edge" else Vector2i(4, 3)
		var cell := player + Vector2i.UP
		setup(player, [cell])
		if blocked == "desk":
			set_desks([cell + Vector2i.UP])
		enemy = arena.enemies()[0]
		press("WWE")
		check("shove into the %s: stays, loses motivation, stunned for two turns" % blocked, [enemy.cell, enemy.health, enemy.stunned_turns, enemy.turns_until_dash], [cell, 2, 1, 3])
		press("SSSSE")
		check("second stunned turn (%s)" % blocked, [enemy.cell, enemy.stunned_turns, enemy.turns_until_dash, arena.finished], [cell, 0, 3, false])
		press("SSE")
		check("then it acts again (%s)" % blocked, [enemy.cell != cell, enemy.turns_until_dash], [true, 2])

	setup(Vector2i(4, 4), [Vector2i(4, 3), Vector2i(4, 2)])
	press("WWE")
	check("shove into a rival: both stay, lose motivation and are stunned for two turns, as at a desk", arena.enemies().map(func(r): return [r.cell, r.health, r.stunned_turns]), [[Vector2i(4, 3), 2, 1], [Vector2i(4, 2), 2, 1]])

	setup(Vector2i(4, 5), [Vector2i(4, 4), Vector2i(4, 3), Vector2i(4, 2)])
	arena.enemies()[2].stunned_turns = 99
	press("WWE")
	check("three rivals in a row: the third is not affected", arena.enemies().map(func(r): return [r.cell, r.health, r.stunned_turns]), [[Vector2i(4, 4), 2, 1], [Vector2i(4, 3), 2, 1], [Vector2i(4, 2), 3, 98]])

	setup(Vector2i(4, 3), [Vector2i(4, 2), FAR])
	set_desks([Vector2i(4, 1)])
	arena.enemies()[1].stunned_turns = 99
	press("WWE")
	press("WWE")
	check("a rival can be shoved until its motivation is gone", [arena.enemies().size(), arena.enemies()[0].health], [2, 1])
	press("WWE")
	check("then it leaves", [arena.enemies().size(), arena.finished], [1, false])
	arena.player.cell = Vector2i(4, 3)
	arena.enemies()[0].cell = Vector2i(4, 2)
	arena.enemies()[0].health = 1
	arena.selection.point = arena.selection.cell_to_point(Vector2i(4, 3))
	arena.defeat_enemies = true
	check("a stage may ask for every rival to give up", arena.objective_text(), "Make every rival give up.")
	press("WWE")
	check("then the last rival leaving wins", [arena.enemies().size(), results, arena.view.status_label.text], [0, [true], "Every rival gave up."])

	setup(Vector2i(4, 3), [Vector2i(4, 2)])
	set_desks([Vector2i(4, 1)])
	arena.enemies()[0].health = 1
	press("WWE")
	check("on other stages it does not", [arena.enemies().size(), arena.finished], [0, false])

	setup(Vector2i(4, 3), [Vector2i(4, 2)])
	arena.enemies()[0].turns_until_dash = 1
	arena.enemies()[0].dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	press("WWE")
	check("a shoved rival waits with its dash and keeps the line", [arena.enemies()[0].cell, arena.enemies()[0].turns_until_dash, arena.enemies()[0].dash_side, results], [Vector2i(4, 1), 1, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, []])
	press("DE")
	check("then it dashes along it and grabs the player beside its end", [arena.enemies()[0].cell, results], [Vector2i(4, 3), [false]])

	setup(Vector2i(4, 3), [FAR])
	set_desks([Vector2i(4, 2)])
	press("WWE")
	check("no move onto a desk, no turn", [arena.player.cell, arena.enemies()[0].turns_until_dash], [Vector2i(4, 3), 3])


func test_danger() -> void:
	setup(Vector2i(0, 0), [Vector2i(4, 3)])
	var enemy := arena.enemies()[0]
	check("a rival that acts normally marks no danger", arena.danger_cells(), [])
	enemy.stunned_turns = 1
	check("a stunned rival is harmless", arena.danger_cells(), [])
	enemy.stunned_turns = 0
	enemy.turns_until_dash = 1
	enemy.dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	check("a dashing rival endangers its line and end, not its own neighbors", [arena.danger_cells().size(), Vector2i(4, 2) in arena.danger_cells(), Vector2i(4, 5) in arena.danger_cells()], [7, false, true])
	enemy.dash_side = HexGrid.NO_SIDE
	check("a dash without a line endangers the rival's neighbors", arena.danger_cells().size(), 6)

	setup(Vector2i(4, 5), [Vector2i(4, 2)])
	press("DWE")
	check("moving next to a rival loses", [Vector2i(5, 4) in arena.danger_cells(), results], [false, []])
	press("WWE")
	check("and it does", results, [false])


func test_throw_paper() -> void:
	setup(Vector2i(4, 5), [Vector2i(4, 2), Vector2i(4, 0)])
	arena.enemies()[0].stunned_turns = 99
	arena.enemies()[1].stunned_turns = 99
	# The game's abilities have no cooldown; this gives one a cooldown to check the mechanism.
	arena.player.abilities[1].cooldown = 3
	press("2")
	check("key 2 chooses the throw: range 2 to 3, only rivals in range", [arena.selection.ability.title, arena.selection.min_reach(), arena.selection.reach(), arena.selection.action_cells()], ["Throw paperwork", 2, 3, [Vector2i(4, 2)]])
	check("the ability line marks it", ability_line(), "[1] Move / Shove   > [2] Throw paperwork   [3] Throw desk   [4] Dash\nSelect a rival.")
	press("1")
	check("key 1 goes back", [arena.selection.ability.title, arena.selection.reach()], ["Move / Shove", 1])
	press("2WWWWWWE")
	check("a throw costs motivation, takes the turn and goes back to moving", [arena.enemies()[0].health, arena.enemies()[0].stunned_turns, arena.selection.ability.title, arena.player.abilities[1].turns_until_ready], [2, 98, "Move / Shove", 3])
	check("the cursor returns from outside the range", arena.selection.point, arena.selection.cell_to_point(Vector2i(4, 5)))
	check("the ability line shows the cooldown", ability_line(), "> [1] Move / Shove   [2] Throw paperwork (3)   [3] Throw desk   [4] Dash\n")
	press("2")
	check("it can't be chosen while cooling down", arena.selection.ability.title, "Move / Shove")
	var waits: Array[int] = []
	for keys in ["WWE", "SSE", "WWE"]:
		press(keys)
		waits.append(arena.player.abilities[1].turns_until_ready)
	check("the cooldown counts down each turn", waits, [2, 1, 0])
	press("2")
	check("then it is ready", arena.selection.ability.title, "Throw paperwork")

	setup(Vector2i(4, 5), [Vector2i(4, 2)])
	set_pillars([Vector2i(4, 3)])
	press("2")
	check("a pillar blocks the throw", arena.selection.action_cells(), [])
	set_pillars([])
	set_desks([Vector2i(4, 3)])
	check("a desk does not", arena.selection.action_cells(), [Vector2i(4, 2)])
	check("the range is the cells 2 to 3 away in sight", [Vector2i(4, 2) in arena.selection.range_cells(), Vector2i(6, 5) in arena.selection.range_cells(), Vector2i(4, 1) in arena.selection.range_cells(), Vector2i(4, 4) in arena.selection.range_cells()], [true, true, false, false])
	arena.enemies()[0].cell = Vector2i(4, 4)
	check("a rival next to the player is too near", arena.selection.action_cells(), [])
	set_desks([])
	set_pillars([Vector2i(4, 3)])
	check("not those behind a pillar", Vector2i(4, 2) in arena.selection.range_cells(), false)

	setup(Vector2i(4, 5), [Vector2i(5, 3)])
	set_pillars([Vector2i(5, 4)])
	press("2")
	check("a throw passes along the border of one pillar", arena.selection.action_cells(), [Vector2i(5, 3)])
	set_pillars([Vector2i(5, 4), Vector2i(4, 4)])
	check("but not between two", arena.selection.action_cells(), [])

	setup(Vector2i(4, 5), [Vector2i(4, 3)])
	arena.enemies()[0].health = 1
	arena.defeat_enemies = true
	press("2WWWWE")
	check("a throw that takes the last motivation wins", [arena.enemies().size(), results], [0, [true]])


func test_throw_desk() -> void:
	setup(Vector2i(4, 5), [FAR])
	arena.enemies()[0].stunned_turns = 99
	press("3")
	check("no desk next to the player: nothing to pick", arena.selection.action_cells(), [])
	set_desks([Vector2i(4, 4)])
	set_pillars([Vector2i(5, 4)])
	arena.add(Goal.new(Vector2i(3, 4)))
	check("the desk next to the player can be picked", [arena.selection.reach(), arena.selection.action_cells()], [1, [Vector2i(4, 4)]])
	press("WWE")
	var landing := arena.selection.action_cells()
	check("then where it lands, next to the player, no turn yet", [arena.selection.picks, arena.selection.reach(), arena.enemies()[0].stunned_turns], [[Vector2i(4, 4)], 1, 99])
	check("not on the player, a desk, a pillar or the goal", [Vector2i(4, 5) in landing, Vector2i(4, 4) in landing, Vector2i(5, 4) in landing, Vector2i(3, 4) in landing], [false, false, false, false])
	check("on a free cell next to the player, not farther", [Vector2i(5, 5) in landing, Vector2i(4, 3) in landing], [true, false])
	press("3")
	check("choosing it again starts the picks over", [arena.selection.picks, arena.selection.reach()], [[], 1])
	press("WWESSDSE")
	check("the desk lands on the picked cell and the turn passes", [desks(), arena.enemies()[0].stunned_turns, arena.player.abilities[2].turns_until_ready, arena.selection.ability.title], [[Vector2i(5, 5)], 98, 0, "Move / Shove"])

	setup(Vector2i(4, 5), [Vector2i(5, 5)])
	set_desks([Vector2i(4, 4)])
	press("3WWESSDSE")
	check("a desk thrown at a rival breaks, demotivates and stuns it", [desks(), arena.enemies()[0].health, arena.enemies()[0].stunned_turns], [[], 2, 1])

	setup(Vector2i(4, 5), [FAR])
	arena.enemies()[0].stunned_turns = 99
	set_desks([Vector2i(4, 4)])
	check("while moving, a desk next to the player can be picked", Vector2i(4, 4) in arena.selection.action_cells(), true)
	press("WWE")
	check("picking it starts the desk throw with it", [arena.selection.ability.title, arena.selection.picks, arena.enemies()[0].stunned_turns], ["Throw desk", [Vector2i(4, 4)], 99])
	press("E")
	check("picking the desk again calls the throw off: back to Move, no turn", [arena.selection.ability.title, arena.selection.picks, arena.enemies()[0].stunned_turns, desks()], ["Move / Shove", [], 99, [Vector2i(4, 4)]])
	press("3")
	mouse(Vector2i(4, 4), true)
	mouse(Vector2i(4, 4), true)
	check("with the mouse too, and after choosing Throw desk with its key", [arena.selection.ability.title, arena.selection.picks, arena.enemies()[0].stunned_turns], ["Move / Shove", [], 99])
	press("1")
	arena.player.desk_throw.turns_until_ready = 2
	check("not while the throw cools down", Vector2i(4, 4) in arena.selection.action_cells(), false)

	setup(Vector2i(4, 3), [FAR])
	arena.enemies()[0].stunned_turns = 99
	set_pillars([Vector2i(4, 2)])
	press("WWE")
	check("no move onto a pillar", [arena.player.cell, arena.enemies()[0].stunned_turns], [Vector2i(4, 3), 99])
	setup(Vector2i(4, 4), [Vector2i(4, 3)])
	set_pillars([Vector2i(4, 2)])
	press("WWE")
	check("a shove into a pillar is a shove into a wall", [arena.enemies()[0].cell, arena.enemies()[0].health, arena.enemies()[0].stunned_turns], [Vector2i(4, 3), 2, 1])


func test_dash_ability() -> void:
	setup(Vector2i(4, 3), [Vector2i(4, 2), Vector2i(6, 4)])
	arena.enemies()[0].stunned_turns = 99
	arena.enemies()[1].stunned_turns = 99
	press("4")
	var landings := arena.selection.action_cells()
	check("key 4 chooses the dash: two cells away in the six directions, not onto a rival", [arena.selection.ability.title, arena.selection.reach(), landings.size(), Vector2i(4, 1) in landings, Vector2i(6, 4) in landings, Vector2i(5, 2) in landings], ["Dash", 2, 5, true, false, false])
	check("its range is the six cells in those directions, not the whole ring", [arena.selection.range_cells().size(), Vector2i(6, 4) in arena.selection.range_cells(), Vector2i(5, 2) in arena.selection.range_cells()], [6, true, false])
	set_desks([Vector2i(2, 2)])
	set_pillars([Vector2i(5, 2)])
	check("not onto a desk, not across a pillar", [Vector2i(2, 2) in arena.selection.action_cells(), Vector2i(6, 2) in arena.selection.action_cells()], [false, false])
	set_desks([Vector2i(3, 3)])
	check("not across a desk", Vector2i(2, 4) in arena.selection.action_cells(), false)
	press("WWWWE")
	check("a dash through a rival lands behind it, costs it motivation and starts the cooldown", [arena.player.cell, arena.enemies()[0].health, arena.enemies()[0].cell, arena.player.abilities[3].turns_until_ready, arena.selection.ability.title], [Vector2i(4, 1), 2, Vector2i(4, 2), 3, "Move / Shove"])
	setup(Vector2i(0, 0), [])
	press("4")
	check("the corner has only the landings inside the arena", arena.selection.action_cells(), [Vector2i(0, 2), Vector2i(2, 1)])


func test_signals() -> void:
	setup(Vector2i(4, 5), [Vector2i(4, 3)])
	arena.enemies()[0].stunned_turns = 99
	var events: Array[String] = []
	var kind := func(entity: Entity) -> String: return entity.get_script().get_global_name()
	arena.entity_added.connect(func(entity): events.append("added " + kind.call(entity)))
	arena.entity_moved.connect(func(entity, _from, _to): events.append("moved " + kind.call(entity)))
	arena.entity_blocked.connect(func(entity, _toward): events.append("blocked " + kind.call(entity)))
	arena.entity_removed.connect(func(entity): events.append("removed " + kind.call(entity)))
	press("2WWWWE")
	check("a paperwork throw reports the paper added, moved and removed, in that order", events, ["added Paperwork", "moved Paperwork", "removed Paperwork"])

	setup(Vector2i(4, 5), [Vector2i(4, 3)])
	var enemy: Entity = arena.enemies()[0]
	for key in "2WWWWE":
		press_one(key)
	check("the view shows a rival's dots as they were while the paper flies", [enemy.pips(), arena.view.drawn[enemy].look.pips], [2, 3])
	await create_timer(0.3).timeout
	check("and one fewer once it has landed, before the animation is over", [arena.view.drawn[enemy].look.pips, arena.view.animation != null], [2, true])
	arena.view.finish()


# Every piece but the player acts at the same time in the animation, so a turn with many
# enemies takes about as long as with one.
func test_animation_with_many_enemies() -> void:
	var walkers := [Vector2i(8, 0), Vector2i(8, 2), Vector2i(8, 4), Vector2i(8, 6), Vector2i(7, 0), Vector2i(7, 6)]
	for count in [1, walkers.size()]:
		setup(Vector2i(0, 3), walkers.slice(0, count))
		for enemy in arena.enemies():
			enemy.turns_until_dash = 99
		# The player waits; the rivals walk.
		arena.selection.pick(arena.player.cell)
		var tween := arena.view.animation
		var frames := 0
		while tween.is_valid() and tween.is_running():
			tween.custom_step(0.05)
			frames += 1
		check("a turn with %d walking rivals is over in under 0.6 seconds" % count, frames * 0.05 < 0.6, true)
		check("and every rival is drawn on its new cell", arena.enemies().all(func(enemy): return arena.view.position_of(enemy) == arena.grid.map_to_local(enemy.cell)), true)


func test_several_enemies() -> void:
	setup(Vector2i(0, 3), [], pieces({Vector2i(0, 3): "player", FAR: "enemy", Vector2i(8, 0): "enemy", Vector2i(8, 3): "enemy", Vector2i(0, 6): "enemy"}))
	check("a stage's rivals are in the order of their cells, by column and then row", arena.enemies().map(func(enemy): return enemy.cell), [Vector2i(0, 6), Vector2i(8, 0), Vector2i(8, 3), FAR])
	check("and start their dash countdowns a turn apart", arena.enemies().map(func(enemy): return enemy.turns_until_dash), [3, 4, 5, 3])
	test_intern()
	test_elevator()
	test_chair()
	test_keycard()
	test_wet_floor()
	test_manager()

	setup(Vector2i(6, 1), [Vector2i(3, 2), Vector2i(4, 0)])
	set_desks([Vector2i(4, 3)])
	var dasher := arena.enemies()[1]
	dasher.turns_until_dash = 1
	dasher.dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	var previews := []
	arena.entity_acted.connect(func(entity): if entity is Player: previews.append([Vector2i(5, 0) in arena.danger_cells(), Vector2i(5, 2) in arena.danger_cells()]))
	press("SSE")
	check("once the player has acted, the preview shows a dash stopped by a rival that steps onto its line first", previews, [[true, false]])
	check("the dash stops before it and costs it motivation", [dasher.cell, arena.enemies()[0].cell, arena.enemies()[0].health], [Vector2i(4, 1), Vector2i(4, 2), 2])

	setup(Vector2i(8, 6), [Vector2i(4, 0), Vector2i(4, 1)])
	arena.enemies()[1].stunned_turns = 99
	arena.enemies()[1].health = 1
	arena.enemies()[0].turns_until_dash = 1
	arena.enemies()[0].dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	press("E")
	check("a dash passes through a rival, which here gives up and takes no turn", [arena.enemies().size(), arena.enemies()[0].cell], [1, Vector2i(4, 2)])

	setup(Vector2i(8, 6), [Vector2i(4, 0), Vector2i(4, 2)])
	arena.enemies()[1].stunned_turns = 99
	arena.enemies()[1].health = 1
	arena.enemies()[0].turns_until_dash = 1
	arena.enemies()[0].dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	check("the preview ends on the cell of a rival the dash makes give up", Vector2i(5, 2) in arena.danger_cells(), true)
	press("E")
	check("and the dash ends there", [arena.enemies().size(), arena.enemies()[0].cell], [1, Vector2i(4, 2)])

	setup(Vector2i(0, 0), [Vector2i(4, 3), Vector2i(4, 1)])
	for enemy in arena.enemies():
		enemy.turns_until_dash = 1
		enemy.dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	var preview := arena.danger_cells()
	press("E")
	check("the preview knows that a rival on a dash line dashes away first", [Vector2i(5, 3) in preview, arena.enemies()[1].cell], [true, Vector2i(4, 3)])

	setup(Vector2i(0, 0), [Vector2i(4, 1), Vector2i(6, 2)])
	arena.enemies()[0].turns_until_dash = 1
	arena.enemies()[0].dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	arena.enemies()[1].turns_until_dash = 1
	arena.enemies()[1].dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_SIDE
	preview = arena.danger_cells()
	press("E")
	check("and that a rival dashing onto the end of another's line stops that dash short", [Vector2i(6, 3) in preview, arena.enemies()[1].cell], [true, Vector2i(5, 2)])

	setup(Vector2i(4, 5), [Vector2i(4, 2)])
	arena.enemies()[0].turns_until_dash = 1
	arena.enemies()[0].dash_side = TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	press("2WWWWWWE")
	check("thrown paperwork calls off a warned dash: the countdown starts over and the rival steps", [arena.enemies()[0].health, arena.enemies()[0].turns_until_dash, arena.enemies()[0].dash_side, arena.enemies()[0].cell, arena.danger_cells(), results], [2, 2, HexGrid.NO_SIDE, Vector2i(4, 3), [], []])

	setup(Vector2i(0, 0), [Vector2i(0, 1), Vector2i(0, 3)])
	set_desks([Vector2i(1, 0)])
	arena.enemies()[0].stunned_turns = 99
	press("E")
	check("a rival with no way around another queues up behind it", arena.enemies()[1].cell, Vector2i(0, 2))


func test_intern() -> void:
	setup(Vector2i(4, 6), [], pieces({Vector2i(4, 6): "player", FAR: "enemy", Vector2i(4, 1): "intern"}))
	var intern := arena.enemies()[0]
	arena.enemies()[1].stunned_turns = 99
	check("a stage's intern dashes on the first turn and shows its line from the start", [intern is Intern, intern.turns_until_dash, intern.dash_cells()], [true, 1, [Vector2i(4, 2), Vector2i(4, 3)]])
	press("E")
	check("an intern dashes every turn, with the next line fixed after each dash", [intern.cell, intern.turns_until_dash, intern.dash_cells()], [Vector2i(4, 3), 1, [Vector2i(4, 4), Vector2i(4, 5)]])
	press("E")
	check("and takes the form beside the end of its dash", [intern.cell, arena.finished, arena.won], [Vector2i(4, 5), true, false])

	setup(Vector2i(4, 6), [])
	intern = Intern.new(Vector2i(4, 4))
	arena.add(intern)
	arena.view.finish()
	press("AWE")
	check("an intern without a line stays where it is: it can't walk", [intern.cell, intern.dash_side != HexGrid.NO_SIDE], [Vector2i(4, 4), true])
	intern.stunned_turns = 99
	arena.defeat_enemies = true
	press("2")
	arena.selection.pick(intern.cell)
	arena.selection.select(1)
	arena.selection.pick(intern.cell)
	arena.view.finish()
	check("an intern gives up after two throws", [arena.enemies().size(), results], [0, [true]])


func test_elevator() -> void:
	setup(Vector2i(0, 0), [])
	var elevator := Elevator.new(Vector2i(4, 3))
	arena.add(elevator)
	var counts := []
	for turn in 4:
		press("E")
		counts.append([elevator.turns_until_enemy, arena.enemies().size()])
	check("an elevator brings a rival every fourth turn", counts, [[3, 0], [2, 0], [1, 0], [4, 1]])
	check("the rival steps out of the elevator and acts from the next turn", arena.enemies()[0].cell, Vector2i(4, 3))
	arena.enemies()[0].stunned_turns = 99
	for turn in 4:
		press("E")
	check("it waits while something stands on it", [elevator.turns_until_enemy, arena.enemies().size()], [0, 1])
	arena.enemies()[0].cell = Vector2i(8, 6)
	arena.danger_cells()
	check("the preview brings no rival", arena.enemies().size(), 1)
	press("E")
	check("the next one comes once it is free", [elevator.turns_until_enemy, arena.enemies().size()], [4, 2])
	check("as a rival kind, so it has the rival's skin", arena.enemies()[1].kind, "enemy")


func test_chair() -> void:
	setup(Vector2i(4, 6), [Vector2i(4, 1), Vector2i(0, 0)])
	arena.enemies()[0].stunned_turns = 99
	arena.enemies()[1].stunned_turns = 99
	var chair := Chair.new(Vector2i(4, 5))
	arena.add(chair)
	check("a chair can be shoved, and stands in the way like a desk", [Vector2i(4, 5) in arena.selection.action_cells(), arena.is_obstacle(Vector2i(4, 5))], [true, true])
	press("WWE")
	var enemy := arena.enemies()[0]
	check("a shoved chair pushes the rival it meets until something stops the rival, stuns it and is used up", [chair in arena.entities, enemy.cell, enemy.stunned_turns, enemy.health, arena.player.cell], [false, Vector2i(4, 0), Chair.STUN - 1, 3, Vector2i(4, 6)])
	chair = Chair.new(Vector2i(4, 1))
	arena.add(chair)
	arena.player.cell = Vector2i(4, 2)
	arena.selection.point = arena.selection.cell_to_point(Vector2i(4, 2))
	press("WWE")
	check("a chair that can't roll still stuns the rival behind it and is used up", [chair in arena.entities, enemy.cell, enemy.stunned_turns], [false, Vector2i(4, 0), Chair.STUN - 1])
	enemy.cell = Vector2i(8, 6)
	chair = Chair.new(Vector2i(4, 5))
	arena.add(chair)
	arena.player.cell = Vector2i(4, 6)
	arena.selection.point = arena.selection.cell_to_point(Vector2i(4, 6))
	press("WWE")
	check("without a rival it rolls to the edge and stays", [chair in arena.entities, chair.cell], [true, Vector2i(4, 0)])
	arena.move(chair, Vector2i(4, 5))
	var manager := Manager.new(Vector2i(4, 2))
	arena.add(manager)
	press("WWE")
	check("a chair pushes and stuns a manager too", [chair in arena.entities, manager.cell, manager.stunned_turns], [false, Vector2i(4, 0), Chair.STUN - 1])


func test_keycard() -> void:
	setup(Vector2i(4, 3), [FAR])
	arena.enemies()[0].stunned_turns = 99
	arena.add(Goal.new(Vector2i(4, 2)))
	arena.goal_name = "server"
	arena.add(Keycard.new(Vector2i(4, 4)))
	check("a key card locks the goal", arena.objective_text(), "Collect the key card, then reach the server.")
	for kind in ["application", "cv", "tax_card"]:
		arena.add(Kinds.create(kind, Vector2i(arena.entities.size(), 0)))
	check("documents lock it too, each by its name", arena.objective_text(), "Collect the key card, the application, the CV and the ID card, then reach the server.")
	replace(Document, [])
	press("WWE")
	check("reaching a locked goal does not win", [arena.player.cell, arena.finished], [Vector2i(4, 2), false])
	press("SSE")
	press("SSE")
	check("ending an action on the card picks it up", [arena.is_goal_locked(), arena.objective_text()], [false, "Reach the server."])
	press("WWE")
	press("WWE")
	check("then the goal wins", results, [true])


func test_wet_floor() -> void:
	setup(Vector2i(4, 6), [Vector2i(0, 0)])
	arena.enemies()[0].stunned_turns = 99
	for cell in [Vector2i(4, 5), Vector2i(4, 4), Vector2i(4, 3)]:
		arena.add(WetFloor.new(cell))
	press("WWE")
	check("stepping onto wet floor slides to the first dry cell", arena.player.cell, Vector2i(4, 2))
	set_desks([Vector2i(4, 4)])
	press("SSE")
	check("or as far as there is room", arena.player.cell, Vector2i(4, 3))
	set_desks([])
	arena.player.cell = Vector2i(4, 6)
	arena.selection.point = arena.selection.cell_to_point(Vector2i(4, 6))
	arena.enemies()[0].cell = Vector2i(4, 5)
	press("WWE")
	check("a rival shoved onto wet floor slides too", arena.enemies()[0].cell, Vector2i(4, 2))
	arena.player.cell = Vector2i(0, 0)
	arena.enemies()[0].cell = Vector2i(4, 6)
	arena.enemies()[0].stunned_turns = 0
	arena.enemies()[0].turns_until_dash = 1
	arena.enemies()[0].dash_side = TileSet.CELL_NEIGHBOR_TOP_SIDE
	var preview := arena.danger_cells()
	arena.selection.point = arena.selection.cell_to_point(Vector2i(0, 0))
	press("E")
	check("a dash onto wet floor slides on, and the preview knew", [arena.enemies()[0].cell, Vector2i(4, 1) in preview], [Vector2i(4, 2), true])
	setup(Vector2i(4, 6), [])
	arena.add(WetFloor.new(Vector2i(4, 4)))
	press("4WWWWE")
	check("the player's dash onto wet floor slides on", arena.player.cell, Vector2i(4, 3))


func test_manager() -> void:
	setup(Vector2i(4, 5), [Vector2i(4, 2)])
	var manager := Manager.new(Vector2i(4, 4))
	arena.add(manager)
	arena.enemies()[0].stunned_turns = 99
	manager.stunned_turns = 99
	set_desks([Vector2i(5, 5)])
	check("a manager can't be shoved", Vector2i(4, 4) in arena.selection.action_cells(), false)
	press("3DSE")
	check("or hit with a desk", [arena.selection.picks, Vector2i(4, 4) in arena.selection.action_cells()], [[Vector2i(5, 5)], false])
	press("1")
	arena.selection.point = arena.selection.cell_to_point(Vector2i(4, 5))
	press("4WWWWE")
	check("a dash through it costs it nothing", [arena.player.cell, arena.entities.has(manager), manager.pips()], [Vector2i(4, 3), true, 0])
	manager.stunned_turns = 0
	manager.cell = Vector2i(4, 0)
	arena.enemies()[0].cell = Vector2i(0, 0)
	arena.selection.point = arena.selection.cell_to_point(Vector2i(4, 3))
	press("2WWWWWWE")
	check("thrown paperwork stuns it for two turns", [manager.stunned_turns, manager.cell], [1, Vector2i(4, 0)])
	manager.stunned_turns = 99
	manager.cell = Vector2i(4, 1)
	arena.enemies()[0].cell = Vector2i(4, 2)
	arena.selection.point = arena.selection.cell_to_point(Vector2i(4, 3))
	press("WWE")
	check("a rival shoved into it is knocked, the manager is not", [arena.enemies()[0].health, manager.stunned_turns], [2, 98])


# A tap aims at a cell; tapping it again picks it. A tap that dragged the camera picks nothing.
func test_touch() -> void:
	setup(Vector2i(3, 3), [FAR])
	var at := arena.grid.get_global_transform_with_canvas() * arena.grid.map_to_local(Vector2i(4, 3))
	var tap := func():
		arena.selection._unhandled_input(touch_event(0, at, true))
		arena.selection._unhandled_input(touch_event(0, at, false))
		arena.view.finish()
	tap.call()
	check("a first tap puts the cursor on the cell", [arena.selection.point, arena.turns_taken], [arena.selection.cell_to_point(Vector2i(4, 3)), 0])
	tap.call()
	check("tapping it again picks it", [arena.player.cell, arena.turns_taken], [Vector2i(4, 3), 1])
	at = arena.grid.get_global_transform_with_canvas() * arena.grid.map_to_local(Vector2i(5, 3))
	arena.camera.touch_dragged = true
	tap.call()
	tap.call()
	check("taps that dragged pick nothing", [arena.player.cell, arena.turns_taken, arena.selection.tapped], [Vector2i(4, 3), 1, Selection.NO_CELL])
	arena.camera.touch_dragged = false
	var emulated := InputEventMouseButton.new()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	emulated.button_index = MOUSE_BUTTON_LEFT
	emulated.pressed = true
	emulated.position = at
	arena.selection._unhandled_input(emulated)
	check("the mouse click a touch screen makes of a tap is left out", arena.turns_taken, 1)


# A rival's dash that slides on wet floor: the red cells are exactly the cells where the
# player would be caught, wherever the player stands (or moves) before it.
func test_slide_danger() -> void:
	setup(Vector2i(0, 6), [])
	var rival := Enemy.new(Vector2i(4, 6))
	arena.add(rival)
	rival.turns_until_dash = 1
	rival.dash_side = TileSet.CELL_NEIGHBOR_TOP_SIDE
	for cell in [Vector2i(4, 5), Vector2i(4, 4), Vector2i(4, 3), Vector2i(4, 2)]:
		arena.add(WetFloor.new(cell))
	arena.danger_is_stale = true
	var preview := arena.danger.duplicate()
	var saved := arena.snapshot()
	var wrong: Array[Vector2i] = []
	for cell in arena.grid.cells:
		arena.restore(saved)
		if not arena.is_free(cell) and cell != arena.player.cell:
			continue
		arena.finished = false
		arena.paths = null
		arena.player.cell = cell
		var wait: Array[Vector2i] = [cell]
		arena.take_turn(arena.player.abilities[0], wait)
		if (arena.finished and not arena.won) != (cell in preview):
			wrong.append(cell)
	check("the slide's danger cells are where the player is caught", [wrong, preview.has(Vector2i(4, 1)), preview.has(Vector2i(4, 3))], [[], true, true])


# Only the turn that lost can be taken back, and only when the arena keeps it.
func test_take_back() -> void:
	setup(Vector2i(4, 3), [Vector2i(4, 5)])
	var taken_back := [false]
	arena.taken_back.connect(func(): taken_back[0] = true)
	check("nothing to take back before a loss", arena.can_take_back(), false)
	press("SSE")
	check("moving next to the rival loses", [arena.finished, arena.won, arena.player.cell], [true, false, Vector2i(4, 4)])
	arena.take_back()
	arena.view.finish()
	check("taken back: as before the turn", [arena.finished, arena.player.cell, arena.turns_taken, arena.enemies()[0].turns_until_dash, taken_back[0], arena.can_take_back()], [false, Vector2i(4, 3), 0, Enemy.new(Vector2i.ZERO).turns_until_dash, true, false])
	press("SSE")
	arena.take_back()
	check("the turn after a take back can be taken back again", arena.player.cell, Vector2i(4, 3))
	arena.keeps_last_turn = false
	arena.before_last_turn = {}
	press("SSE")
	check("not when the arena doesn't keep the last turn", arena.can_take_back(), false)


# The coworker (Ritva, the ally) blocks the way; picking it with Move from next to it talks,
# taking no turn.
func test_talk() -> void:
	setup(Vector2i(1, 3), [FAR], pieces({Vector2i(0, 0): "player", Vector2i(2, 3): "coworker"}))
	var npc := arena.npc_at(Vector2i(2, 3))
	var heard: Array = []
	arena.talked.connect(func(talked): heard.append(talked))
	check("a coworker: blocks the way, waits to be talked to", [npc != null, arena.is_obstacle(Vector2i(2, 3)), npc.label(), Vector2i(2, 3) in arena.selection.action_cells()], [true, true, "!", true])
	mouse(Vector2i(2, 3), true)
	check("clicking it talks, and takes no turn", [heard, npc.talked, npc.label(), arena.turns_taken, arena.player.cell], [[npc], true, "", 0, Vector2i(1, 3)])
	arena.player.cell = Vector2i(4, 3)
	arena.talk(npc)
	check("not from afar", heard.size(), 1)
	setup(Vector2i(1, 3), [FAR], func(painted: Arena):
		pieces({Vector2i(0, 0): "player", Vector2i(2, 3): "coworker"}).call(painted)
		painted.has_story = false)
	check("without the story there are no coworkers", arena.npc_at(Vector2i(2, 3)), null)


# The boss (the Owner) calls in an intern each time it loses motivation; when it gives up,
# every rival goes with it and the floor is won.
func test_boss() -> void:
	setup(Vector2i(4, 2), [], pieces({Vector2i(4, 2): "player", Vector2i(4, 3): "boss", Vector2i(4, 4): "pillar"}))
	var boss: Boss = arena.enemy_at(Vector2i(4, 3))
	check("the boss", [boss.health, arena.objective_text(), boss.card().title], [Boss.BOSS_HEALTH, "Make the Owner give up.", "The Owner"])
	var shove: Array[Vector2i] = [Vector2i(4, 3)]
	arena.take_turn(arena.player.abilities[0], shove)
	arena.view.finish()
	var interns := arena.enemies().filter(func(enemy): return enemy is Intern)
	check("knocked against the pillar: an intern comes in, away from the player, warning of its dash", [boss.health, interns.size(), arena.grid.distance(interns[0].cell, arena.player.cell), interns[0].has_warning(), interns[0].warning_cells().is_empty()], [Boss.BOSS_HEALTH - 1, 1, 2, true, false])
	boss.health = 1
	arena.take_turn(arena.player.abilities[0], shove)
	arena.view.finish()
	check("at 0 every rival gives up and the floor is won", [arena.enemies().size(), arena.finished, arena.won, arena.end_text, results], [0, true, true, "The Owner gave up, and so did every rival in the building.", [true]])


func test_dialogue() -> void:
	var speeches := FloorStory.parse("# A note for the writers\nJoona: Hello: there\n\n  The room is quiet.  \nOwner:   Fine.")
	check("a dialogue: names, narration, notes left out", speeches, [{speaker = "Joona", text = "Hello: there"}, {speaker = "", text = "The room is quiet."}, {speaker = "Owner", text = "Fine."}])
	var box := DialogueBox.new("Joona: Hi.\nThe end.")
	var ended := [false]
	box.finished.connect(func(): ended[0] = true)
	root.add_child(box)
	check("the first speech, letter by letter, with a portrait", [box.name_label.text, box.text_label.text, box.is_revealing(), box.portrait.visible], ["Joona", "Hi.", true, true])
	box.advance()
	check("the first press shows all of it", [box.is_revealing(), box.name_label.text], [false, "Joona"])
	box.advance()
	check("the next goes on; narration has no portrait", [box.name_label.text, box.text_label.text, box.portrait.visible], ["", "The end.", false])
	box.advance()
	box.advance()
	check("after the last speech it ends", [ended[0], box.is_queued_for_deletion()], [true, true])
	var cast := Cast.load_cast()
	var unknown := []
	for stage in StageList.scene_files():
		var story := FloorStory.of(load(stage))
		if story:
			for text in [story.before, story.coworker, story.after]:
				for speech in FloorStory.parse(text):
					if speech.speaker != "" and not cast.portraits.has(speech.speaker):
						unknown.append(speech.speaker)
	check("everyone who speaks in the stories has a portrait", unknown, [])


# ---- Languages ----

const FINNISH := "res://localization/fi.po"
# The folders whose scripts and scenes the player never sees: their texts aren't translated.
const UNTRANSLATED_FOLDERS := ["res://tests/", "res://addons/", "res://tools/", "res://.godot/"]
# Calls whose string arguments are names or messages for developers, not texts for players.
const NOT_TEXT := ["get_node(", "get_node_or_null(", "has_node(", "push_error(", "push_warning(", "print(", "preload(", "load(", "name = ", "is_action", "has_meta(", "set_meta(", "get_meta("]


# Every text a player can see has a Finnish translation, with the same %d and %s in it.
# The texts are found in the game's scripts (every string that reads like words), its
# scenes (labels, buttons, stage titles and goals), the modes and the story.
func test_translations() -> void:
	var finnish: Translation = load(FINNISH)
	check("the Finnish translation is loaded with the project", [finnish != null, finnish.locale, ProjectSettings.get_setting("internationalization/locale/translations")], [true, "fi", PackedStringArray([FINNISH])])
	var missing: Array[String] = []
	var wrong_format: Array[String] = []
	var texts := game_texts()
	for entry in texts:
		var translated: String = finnish.get_plural_message(entry.text, entry.plural, 2, entry.context) if entry.plural else finnish.get_message(entry.text, entry.context)
		if translated == "":
			missing.append("%s%s  (%s)" % ["[%s] " % entry.context if entry.context else "", entry.text, entry.where])
		elif placeholders(translated) != placeholders(entry.text):
			wrong_format.append("%s -> %s" % [entry.text, translated])
	check("texts found to translate", texts.size() > 300, true)
	check("every text has a Finnish translation", "\n".join(missing), "")
	check("each translation keeps the %d and %s of its text", "\n".join(wrong_format), "")


# The %d and %s in a text, in order.
func placeholders(text: String) -> Array:
	var found := []
	for match in RegEx.create_from_string("%[ds]").search_all(text):
		found.append(match.get_string())
	return found


# The texts to translate: each {text, plural, context, where}.
func game_texts() -> Array[Dictionary]:
	var texts: Array[Dictionary] = []
	for path in files_in("res://", ".gd"):
		texts.append_array(script_texts(path))
	for path in files_in("res://", ".tscn"):
		var state: SceneState = load(path).get_state()
		for node in state.get_node_count():
			for index in state.get_node_property_count(node):
				var property := state.get_node_property_name(node, index)
				var value = state.get_node_property_value(node, index)
				if property in ["text", "tooltip_text", "title", "goal_name"] and value is String and (reads_like_words(value) or property == "goal_name" and value != ""):
					texts.append({text = value, plural = "", context = "goal" if property == "goal_name" else "", where = path})
	for stage in stages:
		texts.append({text = StageList.english_title(stage), plural = "", context = "", where = stage.resource_path})
	for mode in root.get_node("App").MODES.values():
		texts.append({text = mode.title, plural = "", context = "", where = mode.resource_path})
		texts.append({text = mode.description, plural = "", context = "", where = mode.resource_path})
	for stage in stages:
		var story := FloorStory.of(stage)
		for dialogue in [story.before, story.coworker, story.after]:
			for speech in FloorStory.parse(dialogue):
				texts.append({text = speech.text, plural = "", context = "", where = story.resource_path})
				if speech.speaker != "":
					texts.append({text = speech.speaker, plural = "", context = "", where = story.resource_path})
	return texts


# The texts in a script: every string that reads like words, except names and messages for
# developers (see NOT_TEXT) and those on a line marked "not translated". The two texts of
# tr_n() are one plural entry.
func script_texts(path: String) -> Array[Dictionary]:
	var texts: Array[Dictionary] = []
	var strings := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var plurals := RegEx.create_from_string("tr_n\\(\"([^\"]*)\",\\s*\"([^\"]*)\"")
	var number := 0
	for line in FileAccess.get_file_as_string(path).split("\n"):
		number += 1
		var code := line.strip_edges()
		if code.begins_with("#") or code.to_lower().contains("not translated"):
			continue
		var plural_texts := []
		for match in plurals.search_all(line):
			texts.append({text = match.get_string(1), plural = match.get_string(2), context = "", where = "%s:%d" % [path, number]})
			plural_texts.append_array([match.get_string(1), match.get_string(2)])
		for match in strings.search_all(line):
			var text := match.get_string(1).c_unescape()
			var before := line.substr(0, match.get_start())
			if before.count("\"") % 2 == 1 or "#" in before.replace("\"#\"", ""):
				continue
			if text in plural_texts or not reads_like_words(text) or NOT_TEXT.any(func(call): return before.ends_with(call) or before.strip_edges().ends_with(call.strip_edges())):
				continue
			texts.append({text = text, plural = "", context = "", where = "%s:%d" % [path, number]})
	return texts


# Words, not a name in the code: a letter and a space, or a capitalized word.
func reads_like_words(text: String) -> bool:
	if "://" in text or text.begins_with("res:") or text.begins_with("user:"):
		return false
	if " " in text.strip_edges():
		return RegEx.create_from_string("[A-Za-z]{2}").search(text) != null
	return RegEx.create_from_string("^[A-Z][a-z]+[^/_.]*$").search(text) != null


func files_in(folder: String, extension: String) -> Array[String]:
	var found: Array[String] = []
	if folder in UNTRANSLATED_FOLDERS:
		return found
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(extension):
			found.append(folder + file)
	for sub in DirAccess.get_directories_at(folder):
		found.append_array(files_in(folder + sub + "/", extension))
	return found


# The game in Finnish: the objective and its goal in their Finnish forms, cards, the story,
# and the menu and settings switching the language.
func test_finnish() -> void:
	var app := root.get_node("App")
	SaveData.path = "user://test_save.cfg"
	DirAccess.remove_absolute(SaveData.path)
	SaveData.read_again()
	check("the game starts in English", [SaveData.language, TranslationServer.get_locale()], ["en", "en"])
	app.set_language("fi")
	check("Finnish is chosen and saved", [TranslationServer.get_locale(), SaveData.language], ["fi", "fi"])
	SaveData.read_again()
	check("the saved language is remembered", SaveData.language, "fi")
	setup(Vector2i(1, 1), [])
	arena.goal_name = "server"
	arena.add(Goal.new(Vector2i(4, 4)))
	arena.add(Keycard.new(Vector2i(2, 2)))
	arena.view.refresh()
	check("the objective with its goal and key in Finnish", arena.view.status_label.text, "Hae avainkortti ja mene sitten palvelimelle.")
	check("the abilities and prompt", ability_line().split("\n")[0].begins_with("> [1] Liiku / Tönäise   [2] Heitä paperit"), true)
	check("a card", [arena.player.card().title, arena.player.abilities[3].card().text.ends_with("Jäähtymisaika: 3 vuoroa.")], ["Joona", true])
	check("the floor names", [StageList.stage_title(stages[0]), StageList.stage_title(stages[-1])], ["Aula", "Ylin kerros"])
	var box := DialogueBox.new("Rival: Hand over that application! There's only one job!")
	root.add_child(box)
	check("the story", [box.name_label.text, box.text_label.text], ["Kilpailija", "Anna se hakemus tänne! Työpaikkoja on vain yksi!"])
	box.free()
	var menu = load("res://menu/main_menu.tscn").instantiate()
	root.add_child(menu)
	check("the menu", menu.main_box.get_children().slice(1, 4).map(func(button): return button.text), ["Tarina", "Speedrun", "Hardcore"])
	menu.show_mode(app.MODES.story)
	app.set_language("en")
	check("a change of language builds the menu again, on the same page", [menu.mode_title.text, menu.mode_screen.visible, menu.main_box.get_children()[1].text], ["Story", true, "Story"])
	menu.free()
	check("back in English", [TranslationServer.get_locale(), arena.player.card().title], ["en", "Joona"])
	DirAccess.remove_absolute(SaveData.path)


func test_stage_list() -> void:
	var list: StageList = StageList.load_list().duplicate()
	check("the stage list has every stage file, and only those", list.match_folder(), false)
	var first := list.stages[0]
	var second := list.stages[1]
	list.set_skipped(first, true)
	check("a skipped stage is not played", list.playable().has(first), false)
	list.set_skipped(first, false)
	var count := list.stages.size()
	list.move_to(first, count - 1)
	check("a stage can be moved to the end; the others move up", [list.stages[0], list.stages[-1], list.stages.size()], [second, first, count])
	list.move_to(first, 0)
	check("and back to the start", [list.stages[0], list.stages[1]], [first, second])
	list.move_to(second, 99)
	check("a place past the end means the end", list.stages[-1], second)
	list.stages.pop_back()
	list.stages.append(null)
	check("a new stage file is added at the end and a missing one dropped", [list.match_folder(), list.stages.size(), list.stages.has(null)], [true, StageList.scene_files().size(), false])


# Searches the turns the player can take on each stage, played or skipped, and fails for a
# stage none of them wins. Move / Shove alone is tried first, since it is quick; a stage it
# can't win within MOVE_ONLY_STATES board states (one that needs a desk thrown, say) is
# searched again with every ability.
const MOVE_ONLY_STATES := 3000
const EVERY_ABILITY_STATES := 20000
# How far from the player's start a stage's coworker may stand, so that talking to it
# costs no detour.
const COWORKER_DISTANCE := 4


func test_stages_can_be_won() -> void:
	for path in StageList.scene_files():
		var scene: PackedScene = load(path)
		if arena:
			arena.free()
		arena = scene.instantiate()
		root.add_child(arena)
		# The search shows nothing, and without the view a turn is much faster. The camera
		# follows the view, so it goes too.
		arena.view.free()
		arena.camera.free()
		arena.keeps_last_turn = false
		var start := snapshot()
		var start_cell := arena.player.cell
		var can_win := can_be_won(start, false, MOVE_ONLY_STATES) or can_be_won(start, true, EVERY_ABILITY_STATES)
		check("%s can be won" % scene.resource_path.get_file(), can_win, true)
		var coworkers := arena.entities.filter(func(entity): return entity is Npc)
		check("%s has a coworker for the story, and a story" % scene.resource_path.get_file(), [coworkers.size(), FloorStory.of(scene) != null], [1, true])
		if coworkers.size() == 1:
			check("%s: the coworker is on the way, near the start" % scene.resource_path.get_file(), arena.grid.distance(coworkers[0].cell, start_cell) <= COWORKER_DISTANCE, true)


# Is there a win from the board state, found within that many board states? The board
# states still to try are grouped by remaining(): the nearest to a win is tried first.
func can_be_won(start: Dictionary, every_ability: bool, most_states: int) -> bool:
	var seen := {state_key(start): true}
	var to_try: Array[Array] = [[start]]
	for tried in most_states:
		var nearest := to_try.find_custom(func(states): return not states.is_empty())
		if nearest == -1:
			return false
		var state: Dictionary = to_try[nearest].pop_back()
		for turn in turns(state, every_ability):
			restore(state)
			arena.take_turn(turn[0], turn[1])
			var after := snapshot()
			if arena.won:
				return true
			if not arena.finished and not seen.has(state_key(after)):
				seen[state_key(after)] = true
				var far := remaining()
				while to_try.size() <= far:
					to_try.append([])
				to_try[far].append(after)
	return false


# The turns the player can take from the board state: [ability, picked cells] for each.
# Talking takes no turn, and with Move alone a desk is not picked (that starts a throw).
func turns(state: Dictionary, every_ability: bool) -> Array:
	var result := []
	var abilities := arena.player.abilities
	for index in abilities.size() if every_ability else 1:
		restore(state)
		var ability: Ability = abilities[index]
		if ability.turns_until_ready > 0:
			continue
		arena.selection.ability = ability
		for cell in arena.selection.action_cells():
			if index == 0 and (arena.is_throwable(cell) or arena.npc_at(cell)):
				continue
			if ability.reaches.size() == 1:
				result.append([ability, [cell] as Array[Vector2i]])
				continue
			arena.selection.picks.assign([cell])
			for second in arena.selection.action_cells():
				result.append([ability, [cell, second] as Array[Vector2i]])
			arena.selection.picks.clear()
	return result


# Roughly how many turns the board is from a win: the way to what locks the goal and on to
# the goal, the turns still to wait, or the health the enemies have left.
func remaining() -> int:
	var result: int = max(arena.turns_left, 0)
	var goals := arena.goals()
	if not goals.is_empty():
		var at := arena.player.cell
		var locks := arena.entities.filter(func(entity): return entity.locks_goal)
		while not locks.is_empty():
			locks.sort_custom(func(a, b): return arena.grid.distance(at, a.cell) < arena.grid.distance(at, b.cell))
			result += arena.grid.distance(at, locks[0].cell)
			at = locks.pop_front().cell
		result += arena.grid.distance(at, goals[0].cell)
	elif result == 0:
		for enemy in arena.enemies():
			result += enemy.health
	return result


# The arena's own snapshot plus what else a turn changes: the turns left and cooldowns.
func snapshot() -> Dictionary:
	var saved := arena.snapshot()
	saved.turns_left = arena.turns_left
	saved.cooldowns = arena.player.abilities.map(func(ability): return ability.turns_until_ready)
	return saved


# A value that is equal for two snapshots of the same board state, so the search can skip
# states it has seen. It leaves out object references, which differ between snapshots.
func state_key(saved: Dictionary) -> Array:
	var values := func(state: Dictionary) -> Array: return state.values().filter(func(value): return typeof(value) != TYPE_OBJECT)
	return [saved.turns_left, saved.cooldowns, saved.board.map(func(entity): return entity.get_script()), saved.states.map(values)]


func restore(saved: Dictionary) -> void:
	arena.restore(saved)
	arena.paths = null
	arena.finished = false
	arena.won = false
	arena.announced = false
	arena.turns_left = saved.turns_left
	for index in arena.player.abilities.size():
		arena.player.abilities[index].turns_until_ready = saved.cooldowns[index]
	arena.selection.ability = arena.player.abilities[0]
	arena.selection.picks.clear()


func test_save_data() -> void:
	SaveData.path = "user://test_save.cfg"
	DirAccess.remove_absolute(SaveData.path)
	SaveData.read_again()
	check("a fresh save", [SaveData.cleared_count(stages), SaveData.next_floor(stages), SaveData.is_unlocked(stages, 0), SaveData.is_unlocked(stages, 1), SaveData.intro_seen], [0, 0, true, false, false])
	check("a first clear is a best", SaveData.record_clear(stages[0], 9), true)
	check("more turns is not", [SaveData.record_clear(stages[0], 12), SaveData.best(stages[0])], [false, 9])
	check("fewer turns is", [SaveData.record_clear(stages[0], 7), SaveData.best(stages[0])], [true, 7])
	check("the next floor opens", [SaveData.is_unlocked(stages, 1), SaveData.is_unlocked(stages, 2), SaveData.next_floor(stages)], [true, false, 1])
	SaveData.intro_seen = true
	SaveData.music_volume = 0.25
	SaveData.save()
	SaveData.read_again()
	check("the file keeps the floors and settings", [SaveData.best(stages[0]), SaveData.is_cleared(stages[1]), SaveData.intro_seen, SaveData.music_volume], [7, false, true, 0.25])
	for stage in stages:
		SaveData.record_clear(stage, 5)
	check("every floor cleared", [SaveData.cleared_count(stages), SaveData.next_floor(stages)], [stages.size(), -1])
	SaveData.reset_progress()
	SaveData.read_again()
	check("reset forgets the floors, keeps the settings", [SaveData.cleared_count(stages), SaveData.intro_seen, SaveData.music_volume], [0, false, 0.25])
	var app := root.get_node("App")
	check("volume 0 is silent, 1 is full", [app.volume_db(0.0), app.volume_db(1.0)], [-80.0, 0.0])


func times(table: String) -> Array:
	return SaveData.scores(table).map(func(score): return score.seconds)


func floors_and_turns(table: String) -> Array:
	return SaveData.scores(table).map(func(score): return [score.floors, score.turns])


# The high score tables: best first, ten at most, a tie below the score it ties with; the
# name is cleaned up, remembered for the next score, and saved with the tables.
func test_high_scores() -> void:
	SaveData.path = "user://test_save.cfg"
	DirAccess.remove_absolute(SaveData.path)
	SaveData.read_again()
	var speedrun := SaveData.SPEEDRUN
	var hardcore := SaveData.HARDCORE
	check("no high scores at first", [SaveData.scores(speedrun), SaveData.scores(hardcore), SaveData.player_name], [[], [], "Joona"])
	var places := [90.0, 60.0, 120.0, 60.0].map(func(seconds): return SaveData.add_speedrun_score(seconds, 5, 40))
	check("speedruns rank by time; a tie goes below the earlier one", [places, times(speedrun)], [[0, 0, 2, 1], [60.0, 60.0, 90.0, 120.0]])
	check("a score: who, what and when", SaveData.scores(speedrun)[0], {"name": "Joona", "floors": 5, "turns": 40, "seconds": 60.0, "date": Time.get_date_string_from_system()})
	for index in 6:
		SaveData.add_speedrun_score(100.0, 5, 40)
	check("ten scores at most: a slower run doesn't make it", [SaveData.scores(speedrun).size(), SaveData.add_speedrun_score(200.0, 5, 40), SaveData.scores(speedrun).size()], [10, -1, 10])
	check("a faster one does, and the slowest drops out", [SaveData.add_speedrun_score(30.0, 5, 40), SaveData.scores(speedrun).size(), times(speedrun)[0], times(speedrun)[-1]], [0, 10, 30.0, 100.0])

	check("a hardcore run that cleared nothing has no score", [SaveData.add_hardcore_score(0, 5), SaveData.scores(hardcore)], [-1, []])
	places = [[3, 50], [3, 40], [5, 100], [3, 40]].map(func(run): return SaveData.add_hardcore_score(run[0], run[1]))
	check("hardcore runs rank by floors, then by fewer turns", [places, floors_and_turns(hardcore)], [[0, 0, 0, 2], [[5, 100], [3, 40], [3, 40], [3, 50]]])

	SaveData.rename_score(hardcore, 1, "  Ritva\nfrom Mail ")
	check("a name, cleaned up and remembered", [SaveData.scores(hardcore)[1].name, SaveData.player_name], ["Ritva from Mail", "Ritva from Mail"])
	check("names: no longer than 16 characters, and never empty", [SaveData.clean_name("A very long name indeed"), SaveData.clean_name("   ")], ["A very long name", "Joona"])
	SaveData.rename_score(hardcore, 10, "Nobody")
	check("a place not in the table changes nothing", SaveData.player_name, "Ritva from Mail")
	SaveData.add_hardcore_score(1, 9)
	check("the next score is under the last name", SaveData.scores(hardcore)[-1].name, "Ritva from Mail")
	var saved := [SaveData.scores(speedrun).duplicate(true), SaveData.scores(hardcore).duplicate(true)]
	SaveData.read_again()
	check("the file keeps the tables and the name", [SaveData.scores(speedrun), SaveData.scores(hardcore), SaveData.player_name], saved + ["Ritva from Mail"])
	SaveData.reset_progress()
	SaveData.read_again()
	check("reset forgets the scores, keeps the name", [SaveData.scores(speedrun), SaveData.scores(hardcore), SaveData.player_name], [[], [], "Ritva from Mail"])

	# A save from before the high scores: its records become the first scores.
	var old := ConfigFile.new()
	old.set_value("records", "speedrun_best", 75.5)
	old.set_value("records", "hardcore_best", 4)
	old.save(SaveData.path)
	SaveData.read_again()
	check("old records carry over", [SaveData.scores(speedrun), SaveData.scores(hardcore)], [[SaveData.score_of("Joona", 0, -1, 75.5, "")], [SaveData.score_of("Joona", 4, -1, 0.0, "")]])
	check("a run with known turns ranks above an old record with as many floors", SaveData.add_hardcore_score(4, 30), 0)
	DirAccess.remove_absolute(SaveData.path)
	SaveData.read_again()


func game_text(game) -> Array:
	var dialog_text := ""
	if game.dialog:
		dialog_text = game.dialog.title_label.text
	return [game.stage, game.floor_label.text, dialog_text]


func dialog_buttons(game) -> Array:
	return game.dialog.buttons.get_children().map(func(button): return button.text)


func dialog_button(game, text: String) -> Button:
	return game.dialog.buttons.get_children().filter(func(button): return button.text == text)[0]


func floor_name(index: int, count := stages.size()) -> String:
	return "Floor %d of %d: %s" % [index + 1, count, StageList.stage_title(stages[index])]


# The game scene with the test's save file, in the mode, starting on `start_floor`.
func start_game(mode_id := "story", start_floor := 0):
	# The autoload's name isn't known yet when this script is compiled.
	var app := root.get_node("App")
	app.mode = app.MODES[mode_id]
	app.start_floor = start_floor
	var game = load("res://game/game.tscn").instantiate()
	game.pause = 0.0
	game.show_intro = false
	root.add_child(game)
	return game


# Ends the game's combat as if the last turn had won or lost it.
func end_combat(game, won: bool) -> void:
	game.arena.end(won, "Test ending.")
	game.arena.announce()
	await create_timer(0.05).timeout


# The first speech of the dialogue the game is telling; "" if none.
func telling(game) -> String:
	if game.dialogue == null:
		return ""
	return "%s: %s" % [game.dialogue.name_label.text, game.dialogue.text_label.text]


func wait_turn(game) -> void:
	var wait: Array[Vector2i] = [game.arena.player.cell]
	game.arena.take_turn(game.arena.player.abilities[0], wait)
	game.arena.view.finish()


func test_game() -> void:
	arena.free()
	arena = null
	SaveData.path = "user://test_save.cfg"
	DirAccess.remove_absolute(SaveData.path)
	SaveData.read_again()
	await test_story_mode()
	await test_speedrun_mode()
	await test_hardcore_mode()
	test_main_menu()
	DirAccess.remove_absolute(SaveData.path)


func test_story_mode() -> void:
	var game = start_game()
	var lobby := FloorStory.parse(FloorStory.of(stages[0]).before)
	check("story: starts on the first floor, telling its story", [game_text(game), game.arena.goal_name, game.turn_label.text, game.restart_button.visible, game.clock_label.visible, telling(game)], [[0, floor_name(0), ""], "elevator", "Turn 1", true, false, "%s: %s" % [lobby[0].speaker, lobby[0].text]])
	game.dialogue.close()
	var coworker: Npc = game.arena.entities.filter(func(entity): return entity is Npc)[0]
	check("a coworker on the floor, waiting to talk", [coworker.label(), telling(game)], ["!", ""])
	game.arena.player.cell = game.arena.grid.neighbors(coworker.cell)[0]
	game.arena.talk(coworker)
	var says := FloorStory.parse(FloorStory.of(stages[0]).coworker)
	check("talking tells what the coworker says, and takes no turn", [telling(game), game.arena.turns_taken, coworker.label()], ["%s: %s" % [says[0].speaker, says[0].text], 0, ""])
	game.dialogue.close()
	game.restart()
	await process_frame

	wait_turn(game)
	await end_combat(game, false)
	check("caught: the losing turn can be taken back", [game_text(game), dialog_buttons(game)], [[0, floor_name(0), "Caught!"], ["Undo last turn", "Restart floor (R)", "Main menu"]])
	game.take_back()
	check("taken back: the turn before it, and the floor goes on", [game.dialog, game.turn_label.text, game.arena.finished], [null, "Turn 1", false])
	await end_combat(game, false)
	game.restart()
	await process_frame
	check("start again closes it, without the story again", [game_text(game), game.arena.finished, game.dialogue], [[0, floor_name(0), ""], false, null])

	game.arena.turns_taken = 6
	await end_combat(game, true)
	check("cleared: the story after the floor first", [telling(game) != "", game.dialog], [true, null])
	game.dialogue.close()
	check("then a dialog with the turns", [game_text(game), game.dialog.text_label.text], [[0, floor_name(0), "Floor cleared!"], "Test ending. Cleared in 6 turns."])
	check("the clear is saved", [SaveData.best(stages[0]), SaveData.is_unlocked(stages, 1)], [6, true])
	game.restart()
	game.arena.turns_taken = 4
	await end_combat(game, true)
	game.dialogue.close()
	check("a better clear", [game.dialog.text_label.text, SaveData.best(stages[0])], ["Test ending. Cleared in 4 turns. New personal best!", 4])
	game.next_floor()
	await process_frame
	check("next floor, with its story", [game_text(game), game.arena.objective_text(), game.arena.enemies().size(), game.turn_label.text, telling(game) != ""], [[1, floor_name(1), ""], "Reach the stairs.", 2, "Turn 1", true])
	game.dialogue.close()

	game.open_pause_menu()
	check("the pause menu pauses", [game_text(game)[2], paused, game.arena.visible], ["Paused", true, true])
	game.close_dialog()
	check("resume", [game.dialog, paused], [null, false])
	game.free()

	game = start_game("story", stages.size() - 1)
	game.dialogue.close()
	check("starts on the floor asked for: the boss's", [game_text(game), game.turn_label.text, game.arena.objective_text()], [[stages.size() - 1, floor_name(stages.size() - 1), ""], "Turn 1", "Make the Owner give up."])
	await end_combat(game, true)
	game.dialogue.close()
	check("clearing the last floor ends the game", game_text(game)[2], "Kela is taken apart!")
	game.free()


func test_speedrun_mode() -> void:
	var app := root.get_node("App")
	var floors: Array = app.MODES.speedrun.stages()
	check("speedrun: five floors", floors.map(func(stage): return stage.resource_path.get_file()), ["lobby.tscn", "break_room.tscn", "elevator_hall.tscn", "managers_office.tscn", "employment.tscn"])
	var game = start_game("speedrun")
	check("a clock, no story, no coworkers", [game.floor_label.text, game.clock_label.visible, game.dialogue, game.arena.entities.any(func(entity): return entity is Npc), game.arena.introduces_pieces], ["Floor 1 of 5: Lobby", true, null, false, false])
	game.run_time = 0.0
	game._process(61.5)
	check("the clock runs", game.clock_label.text, "1:01.50")
	await end_combat(game, true)
	check("a cleared floor goes straight on", [game.stage, game.dialog, game.floor_label.text], [1, null, "Floor 2 of 5: Break room"])
	await end_combat(game, false)
	check("caught: restart the floor or the whole run, no taking back", [game_text(game)[2], dialog_buttons(game)], ["Caught!", ["Restart floor (R)", "Restart speedrun", "Main menu"]])
	check("and it says so", game.dialog.text_label.text.ends_with(" Restart the floor, or restart the whole speedrun."), true)
	var time_before: float = game.run_time
	game.restart()
	check("starting again keeps the clock", [game.stage, game.run_time >= time_before, game.clock_running], [1, true, true])
	game.open_pause_menu()
	check("pausing hides the board", [game.arena.visible, paused], [false, true])
	check("the pause menu can restart the floor or the whole run", ["Restart floor", "Restart speedrun"].all(func(text): return dialog_buttons(game).has(text)), true)
	game.close_dialog()
	check("resuming shows it", game.arena.visible, true)
	game.run_turns = 3
	await end_combat(game, false)
	dialog_button(game, "Restart speedrun").pressed.emit()
	check("caught, restart speedrun: floor 1, clock and turns back at 0", [game.stage, game.dialog, paused, game.run_time < 1.0, game.run_turns, game.clock_running], [0, null, false, true, 0, true])
	game.run_time = 61.5
	game.stage = 4
	game.start_stage()
	await end_combat(game, true)
	check("the last floor ends the run with its time", [game_text(game)[2], game.clock_running, SaveData.speedrun_best == game.run_time, game.dialog.text_label.text.begins_with("5 floors in 1:0")], ["Speedrun complete!", false, true, true])
	var field: LineEdit = game.dialog.find_child("NameField", true, false)
	var score: Dictionary = SaveData.scores(SaveData.SPEEDRUN)[0]
	check("the run makes the high scores: its place, and a field for the name", [game.dialog.text_label.text.ends_with("\n\nNew high score: #1!"), field.text if field else null, score.seconds == game.run_time, score.turns, score.floors], [true, "Joona", true, game.run_turns, 5])
	field.text = "Speedy"
	field.text_changed.emit(field.text)
	check("the name is saved as it is typed", [SaveData.scores(SaveData.SPEEDRUN)[0].name, SaveData.player_name], ["Speedy", "Speedy"])
	game.start_over()
	check("run again: from floor 1 with the clock at 0", [game.stage, game.dialog, game.run_time < 1.0], [0, null, true])
	game.free()


func test_hardcore_mode() -> void:
	var game = start_game("hardcore")
	check("hardcore: no restart, no coworkers", [game.restart_button.visible, game.dialogue, game.arena.entities.any(func(entity): return entity is Npc)], [false, null, false])
	game.restart()
	wait_turn(game)
	check("R does nothing", game.arena.turns_taken, 1)
	await end_combat(game, true)
	check("cleared: on to the next floor, no playing it again", [game_text(game)[2], dialog_buttons(game)], ["Floor cleared!", ["Next floor", "Main menu"]])
	game.next_floor()
	await end_combat(game, false)
	check("caught: the run is over", [game_text(game)[2], dialog_buttons(game), game.dialog.text_label.text], ["Caught!", ["Start over from floor 1", "Main menu"], "Test ending. The run is over. You cleared 1 of %d floors. New record!\n\nNew high score: #1!" % stages.size()])
	var field: LineEdit = game.dialog.find_child("NameField", true, false)
	check("the record is saved, and the run makes the high scores under the last name", [SaveData.hardcore_best, floors_and_turns(SaveData.HARDCORE), field.text if field else null], [1, [[1, 1]], "Speedy"])
	game.start_over()
	check("start over from floor 1", [game.stage, game.dialog, game.run_turns], [0, null, 0])
	await end_combat(game, false)
	check("caught on floor 1: no high score", [game.dialog.text_label.text.contains("high score"), game.dialog.find_child("NameField", true, false) == null, SaveData.scores(SaveData.HARDCORE).size()], [false, true, 1])
	game.free()


func test_main_menu() -> void:
	var menu = load("res://menu/main_menu.tscn").instantiate()
	root.add_child(menu)
	check("the menu continues the story from the first floor not cleared", [menu.continue_button.visible, menu.continue_button.text], [true, "Continue: floor 2, %s" % StageList.stage_title(stages[1])])
	check("a button for each mode", menu.main_box.get_children().slice(1, 4).map(func(button): return button.text), ["Story", "Speedrun", "Hardcore"])
	var app := root.get_node("App")
	menu.show_mode(app.MODES.speedrun)
	check("a mode's page: its record and how to start it", [menu.mode_title.text, menu.mode_record.text, menu.mode_buttons.get_children().map(func(button): return button.text)], ["Speedrun", "Best run: %s" % SaveData.clock(SaveData.speedrun_best), ["Start", "Back"]])
	menu.show_mode(app.MODES.hardcore)
	check("hardcore's record", menu.mode_record.text, "Record: 1 of %d floors in one run." % stages.size())
	menu.show_mode(app.MODES.story)
	check("story starts anew or from a floor", menu.mode_buttons.get_children().map(func(button): return button.text), ["New game", "Select floor", "Back"])
	menu.show_floors()
	var floor_buttons: Array = menu.floor_grid.get_children()
	check("cleared and open floors can be picked, the rest are locked", floor_buttons.map(func(button): return button.disabled), range(stages.size()).map(func(index): return index > 1 and index != stages.size() - 1))
	check("a floor button", floor_buttons[0].text, "1. %s\nCleared in 4 turns" % StageList.stage_title(stages[0]))
	test_high_scores_page(menu)
	menu.free()


# The builds: none carries the tests, the phone app may reach the online high scores, and the
# HTML version runs on any web host (without threads, which need special headers).
func test_export_presets() -> void:
	var presets := ConfigFile.new()
	check("the export presets read", presets.load("res://export_presets.cfg"), OK)
	var found := {}
	for section in presets.get_sections():
		if section.ends_with(".options"):
			continue
		var options := section + ".options"
		found[presets.get_value(section, "name")] = [presets.get_value(section, "exclude_filter"), presets.get_value(section, "export_path")]
		match presets.get_value(section, "platform"):
			"Android":
				check("the phone app may use the internet", presets.get_value(options, "permissions/internet"), true)
			"Web":
				check("the HTML version has no threads", presets.get_value(options, "variant/thread_support"), false)
				check("the HTML version has textures for phones too", [presets.get_value(options, "vram_texture_compression/for_desktop"), presets.get_value(options, "vram_texture_compression/for_mobile")], [true, true])
	check("every build, without the tests", found, {
		"Windows Desktop": ["tests/*", "../build/Kela-rotta.exe"],
		"Android": ["tests/*", "../build/Kela-rotta.apk"],
		"Linux": ["tests/*", "../build/Kela-rotta.x86_64"],
		"Web": ["tests/*", "../build/web/index.html"],
	})
	var app = root.get_node("App")
	check("not in a browser here, so the game has a Quit button", [app.is_web(), app.can_quit()], [false, true])


func cell_texts(row: Node) -> Array:
	return row.get_children().map(func(cell): return cell.text)


func test_high_scores_page(menu) -> void:
	var buttons: Array = menu.main_box.get_children().slice(4).map(func(row): return cell_texts(row))
	check("high scores, how to play, settings and quit in pairs", buttons, [["High scores", "How to play"], ["Settings", "Quit"]])
	menu.show_scores()
	var tabs: Array = menu.score_tab_buttons.values()
	var score: Dictionary = SaveData.scores(SaveData.SPEEDRUN)[0]
	check("the speedrun table first: place, name, time, turns and date", [menu.scores_screen.visible, menu.main_screen.visible, tabs.map(func(tab): return tab.button_pressed), cell_texts(menu.score_header.get_child(0)), menu.score_rows.get_children().map(func(row): return cell_texts(row))], [true, false, [true, false, false], ["#", "Name", "Time", "Turns", "Date"], [["1", "Speedy", SaveData.clock(score.seconds), str(score.turns), score.date]]])
	menu.show_scores(SaveData.HARDCORE)
	check("hardcore: floors in place of the time", [tabs.map(func(tab): return tab.button_pressed), cell_texts(menu.score_header.get_child(0))[2], cell_texts(menu.score_rows.get_child(0)).slice(0, 4)], [[false, true, false], "Floors", ["1", "Speedy", "1", "1"]])
	menu.show_scores("story")
	var rows: Array = menu.score_rows.get_children().map(func(row): return cell_texts(row))
	check("story: the fewest turns on each floor", [cell_texts(menu.score_header.get_child(0)), rows.size(), rows[0], rows[2]], [["#", "Floor", "Turns"], stages.size(), ["1", StageList.stage_title(stages[0]), "4"], ["3", StageList.stage_title(stages[2]), "-"]])
	for stage in stages:
		if not SaveData.is_cleared(stage):
			SaveData.record_clear(stage, 10)
	menu.show_scores("story")
	check("every floor cleared: their total", cell_texts(menu.score_rows.get_children()[-1]), ["", "Total", str(stages.reduce(func(total, stage): return total + SaveData.best(stage), 0))])
	SaveData.reset_progress()
	menu.show_scores(SaveData.SPEEDRUN)
	check("an empty table says so", [menu.score_rows.get_child_count(), menu.score_rows.get_child(0).text], [1, "No scores yet."])
	menu.show_main()
	check("back to the main page", [menu.scores_screen.visible, menu.main_screen.visible], [false, true])


func online() -> Node:
	# The autoload's name isn't known yet when this script is compiled.
	return root.get_node("Online")


func frames(count := 3) -> void:
	for i in count:
		await process_frame


func test_online_scores() -> void:
	SaveData.path = "user://test_save.cfg"
	DirAccess.remove_absolute(SaveData.path)
	SaveData.read_again()
	var site = online()
	var run := SaveData.score_of("Oona", 5, 42, 61.5, "2026-12-17")
	check("no project: no online high scores, and nothing is sent", [site.available(), await site.best(SaveData.SPEEDRUN)], [false, null])
	site.send(SaveData.SPEEDRUN, run)
	check("nor kept to send", SaveData.online_unsent, [])

	# What is stored, and how it is sorted.
	var hardcore := func(floors: int, turns: int): return site.rank_of(SaveData.HARDCORE, SaveData.score_of("", floors, turns, 0.0, ""))
	check("speedruns sort by time; hardcore runs by more floors, then fewer turns", [site.rank_of(SaveData.SPEEDRUN, run), hardcore.call(12, 400) < hardcore.call(11, 10), hardcore.call(5, 30) < hardcore.call(5, 31)], [61.5, true, true])
	var document: Dictionary = site.document_of(SaveData.SPEEDRUN, run)
	check("a run as a document", document.fields, {"name": {"stringValue": "Oona"}, "floors": {"integerValue": "5"}, "turns": {"integerValue": "42"}, "seconds": {"doubleValue": 61.5}, "date": {"stringValue": "2026-12-17"}, "rank": {"doubleValue": 61.5}})
	document.name = "projects/p/databases/(default)/documents/speedrun/abc123"
	var back: Dictionary = site.score_of(JSON.parse_string(JSON.stringify(document)))
	check("and back, with its id", back, SaveData.score_of("Oona", 5, 42, 61.5, "2026-12-17").merged({"id": "abc123"}))
	check("a document with a field missing is skipped", site.score_of({"fields": {"name": {"stringValue": "X"}}}), {})
	var id: String = site.new_id()
	check("ids: 20 letters and digits, a new one each time", [id.length(), id.is_valid_identifier() or id.is_valid_int() or id.length() == 20, id != site.new_id()], [20, true, true])

	# Sending.
	site.project = "test-project"
	net.requests.clear()
	net.reply(200, "{}")
	site.send(SaveData.SPEEDRUN, run)
	await frames()
	var sent: Dictionary = net.requests[0]
	var sent_id: String = sent.url.get_slice("documentId=", 1)
	check("a run is sent to its table, under an id of its own", [sent.url.get_slice("?", 0), sent.method, sent_id.length(), sent.body.fields.name], ["https://firestore.googleapis.com/v1/projects/test-project/databases/(default)/documents/speedrun", HTTPClient.METHOD_POST, 20, {"stringValue": "Oona"}])
	check("and remembered as this device's", [SaveData.online_unsent, SaveData.online_mine, site.is_mine({"id": sent_id}), site.is_mine({"id": "someone"})], [[], [sent_id], true, false])
	net.reply(0)
	site.send(SaveData.HARDCORE, SaveData.score_of("Oona", 3, 50, 0.0, "2026-12-17"))
	await frames()
	SaveData.read_again()
	check("no internet: the run waits in the save file", [SaveData.online_unsent.size(), SaveData.online_unsent[0].table, SaveData.online_unsent[0].score.floors], [1, SaveData.HARDCORE, 3])
	net.requests.clear()
	net.reply(503)
	await site.send_unsent()
	check("the server busy: it still waits", SaveData.online_unsent.size(), 1)
	net.reply(200, "{}")
	await site.send_unsent()
	check("then it is sent, with the same id", [SaveData.online_unsent, net.requests[-1].url == net.requests[0].url, SaveData.online_mine.size()], [[], true, 2])
	net.reply(409)
	site.send(SaveData.SPEEDRUN, run)
	await frames()
	net.reply(400)
	site.send(SaveData.SPEEDRUN, run)
	await frames()
	check("stored already counts as sent; a refused run is dropped", [SaveData.online_unsent, SaveData.online_mine.size()], [[], 3])
	SaveData.share_online = false
	net.requests.clear()
	site.send(SaveData.SPEEDRUN, run)
	await frames()
	check("sending turned off: nothing is sent or kept", [net.requests, SaveData.online_unsent], [[], []])
	SaveData.share_online = true

	# Reading the best runs.
	var stored := []
	for index in 3:
		var doc: Dictionary = site.document_of(SaveData.SPEEDRUN, SaveData.score_of("P%d" % index, 5, 40 + index, 60.0 + index, "2026-12-1%d" % index))
		doc.name = "projects/test-project/databases/(default)/documents/speedrun/" + (sent_id if index == 1 else "id%d" % index)
		stored.append({"document": doc, "readTime": "2026-12-17T10:00:00Z"})
	net.requests.clear()
	net.reply(200, JSON.stringify(stored))
	var list = await site.best(SaveData.SPEEDRUN)
	var query: Dictionary = net.requests[0].body.structuredQuery
	check("the best runs: sorted by rank, at most SHOWN", [net.requests[0].url.ends_with("/documents:runQuery"), query.from, query.orderBy, query.limit], [true, [{"collectionId": "speedrun"}], [{"direction": "ASCENDING", "field": {"fieldPath": "rank"}}], float(site.SHOWN)])
	check("each with its name, time and id", list.map(func(score): return [score.name, score.seconds, score.id]), [["P0", 60.0, "id0"], ["P1", 61.0, sent_id], ["P2", 62.0, "id2"]])
	net.reply(200, '[{"readTime": "2026-12-17T10:00:00Z"}]')
	check("an empty table", await site.best(SaveData.HARDCORE), [])
	net.reply(0)
	check("no internet", await site.best(SaveData.HARDCORE), null)
	net.reply(403, "{}")
	check("an error", await site.best(SaveData.HARDCORE), null)

	# A finished run is sent once its window closes, under the name typed in it.
	net.requests.clear()
	net.reply(200, "{}")
	var game = start_game("speedrun", 4)
	game.run_time = 75.25
	game.run_turns = 33
	game.speedrun_finished()
	var field: LineEdit = game.dialog.find_child("NameField", true, false)
	field.text = "Aino"
	field.text_changed.emit("Aino")
	check("nothing sent while the window is open", net.requests, [])
	game.close_dialog()
	await frames()
	var body: Dictionary = net.requests[0].body.fields if net.requests.size() == 1 else {}
	check("closed: sent under the typed name", [body.get("name"), body.get("seconds"), body.get("turns"), body.get("floors")], [{"stringValue": "Aino"}, {"doubleValue": 75.25}, {"integerValue": "33"}, {"integerValue": "5"}])
	game.free()
	net.requests.clear()
	game = start_game("hardcore")
	await end_combat(game, false)
	game.close_dialog()
	await frames()
	check("a hardcore run that cleared no floor isn't sent", net.requests, [])
	game.free()

	# The high scores page.
	var stored_hardcore := []
	for index in 2:
		var doc: Dictionary = site.document_of(SaveData.HARDCORE, SaveData.score_of("H%d" % index, 12 - index, 300, 0.0, "2026-12-17"))
		doc.name = "x/hardcore/h%d" % index
		stored_hardcore.append({"document": doc})
	net.reply(200, JSON.stringify(stored))
	var menu = load("res://menu/main_menu.tscn").instantiate()
	root.add_child(menu)
	menu.show_scores(SaveData.SPEEDRUN)
	var places: Array = menu.score_place_buttons.values()
	check("the page: this device first, or online", [menu.score_places.visible, places.map(func(button): return [button.text, button.visible, button.button_pressed])], [true, [["This device", true, true], ["Online", true, false]]])
	places[1].pressed.emit()
	check("online: loading first", [menu.score_rows.get_child(0).text, places[1].button_pressed], ["Loading...", true])
	await frames()
	var rows: Array = menu.score_rows.get_children()
	check("then everyone's runs", rows.map(func(row): return cell_texts(row)), [["1", "P0", "1:00.00", "40", "2026-12-10"], ["2", "P1", "1:01.00", "41", "2026-12-11"], ["3", "P2", "1:02.00", "42", "2026-12-12"]])
	check("this device's highlighted", rows.map(func(row): return row.get_child(1).has_theme_color_override("font_color")), [false, true, false])
	net.reply(200, JSON.stringify(stored_hardcore))
	menu.show_scores(SaveData.HARDCORE)
	await frames()
	check("the hardcore tab stays online", menu.score_rows.get_children().map(func(row): return cell_texts(row).slice(0, 4)), [["1", "H0", "12", "300"], ["2", "H1", "11", "300"]])
	net.reply(0)
	menu.show_scores(SaveData.SPEEDRUN)
	await frames()
	check("no internet: it says so", menu.score_rows.get_child(0).text, "The online high scores can't be reached right now.")
	net.reply(200, JSON.stringify(stored))
	menu.show_scores(SaveData.HARDCORE)
	menu.show_scores("story")
	await frames()
	check("story: no online table, and a late answer for another tab is dropped", [places.map(func(button): return button.visible), menu.score_rows.get_child_count(), cell_texts(menu.score_header.get_child(0))], [[false, false], stages.size(), ["#", "Floor", "Turns"]])
	places[0].pressed.emit()
	menu.show_scores(SaveData.SPEEDRUN)
	check("back on this device: the speedrun finished above", [cell_texts(menu.score_rows.get_child(0)).slice(0, 3), places[0].button_pressed], [["1", "Aino", "1:15.25"], true])
	var settings = load("res://menu/settings_panel.gd").new()
	var share: CheckButton = settings.get_children().filter(func(child): return child is CheckButton and not child == settings.fullscreen)[0]
	share.button_pressed = false
	check("the settings turn sending off", SaveData.share_online, false)
	share.button_pressed = true
	settings.free()
	menu.free()
	site.project = ""
	menu = load("res://menu/main_menu.tscn").instantiate()
	root.add_child(menu)
	check("a game without a project: no switch", menu.score_places.visible, false)
	menu.free()
	net.reply(0)
	DirAccess.remove_absolute(SaveData.path)
