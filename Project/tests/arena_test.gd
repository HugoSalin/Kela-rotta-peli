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
	await test_cards()
	test_intro()
	test_stage_list()
	test_stages_can_be_won()
	test_undo()
	test_save_data()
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
	check("the camera starts centered on the player", [camera.is_current(), camera.position], [true, arena.grid.map_to_local(arena.player.cell)])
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
	check("C centers it on the player again", camera.position, arena.grid.map_to_local(arena.player.cell))
	check("the arrow keys pan the camera, and only WASD moves the cursor", [InputMap.action_get_events("camera_up")[0].physical_keycode, InputMap.action_get_events("combat_up").map(func(key): return key.physical_keycode)], [KEY_UP, [KEY_W]])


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
	check("a kind's properties are set on its piece", arena.entities.filter(func(entity): return entity is Document).map(func(entity): return entity.title()), ["application", "CV", "tax card"])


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
	check("the kinds met for the first time show together, one card each", [cards.visible, cards.title_label.text, card_titles(cards), cards.close_button.text], [true, "New on this floor", ["Rival", "Desk", "You"], "Start"])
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
	check("loss text", arena.view.status_label.text, "A rival took your form.")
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
	check("objective text for the queue", arena.view.status_label.text, "Your number is called in 2 turns.")
	press("WWE")
	check("one turn waited", [arena.turns_left, arena.finished, arena.view.status_label.text], [1, false, "Your number is called in 1 turn."])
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
	check("the ability line marks it", ability_line(), "[1] Move / Shove   > [2] Throw paperwork   [3] Throw desk   [4] Dash\nPick a rival.")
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
	check("a key card locks the goal", arena.objective_text(), "Get the key card, then reach the server.")
	for kind in ["application", "cv", "tax_card"]:
		arena.add(Kinds.create(kind, Vector2i(arena.entities.size(), 0)))
	check("documents lock it too, each by its name", arena.objective_text(), "Get the key card, the application, the CV and the tax card, then reach the server.")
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


# Searches every sequence of moves and shoves on each stage, played or skipped, and fails
# for a stage none of them wins. Throws and desk picks are left out because they make the
# search too slow; a stage that can be won without them can certainly be won with them.
func test_stages_can_be_won() -> void:
	for path in StageList.scene_files():
		var scene: PackedScene = load(path)
		if arena:
			arena.free()
		arena = scene.instantiate()
		root.add_child(arena)
		# The search shows nothing, and without the view a turn is much faster.
		arena.view.free()
		arena.keeps_history = false
		# Board states still to try, grouped by remaining(): the nearest to a win is tried first.
		var seen := {state_key(snapshot()): true}
		var to_try: Array[Array] = [[snapshot()]]
		var can_win := false
		while not can_win:
			var nearest := to_try.find_custom(func(states): return not states.is_empty())
			if nearest == -1:
				break
			var state: Dictionary = to_try[nearest].pop_back()
			restore(state)
			for cell in arena.selection.action_cells():
				if arena.is_throwable(cell):
					continue
				restore(state)
				arena.selection.pick(cell)
				var after := snapshot()
				if arena.won:
					can_win = true
				elif not arena.finished and not seen.has(state_key(after)):
					seen[state_key(after)] = true
					var far := remaining()
					while to_try.size() <= far:
						to_try.append([])
					to_try[far].append(after)
		check("%s can be won" % scene.resource_path.get_file(), can_win, true)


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


# Everything a turn changes (see Arena.turn_state).
func snapshot() -> Dictionary:
	return arena.turn_state()


# A value that is equal for two snapshots of the same board state, so the search can skip
# states it has seen. It leaves out object references, which differ between snapshots.
func state_key(saved: Dictionary) -> Array:
	var values := func(state: Dictionary) -> Array: return state.values().filter(func(value): return typeof(value) != TYPE_OBJECT)
	return [saved.turns_left, saved.cooldowns, saved.board.map(func(entity): return entity.get_script()), saved.states.map(values)]


func restore(saved: Dictionary) -> void:
	arena.restore_turn(saved)
	arena.selection.ability = arena.player.abilities[0]
	arena.selection.picks.clear()


func test_undo() -> void:
	setup(Vector2i(4, 3), [FAR])
	var start := [arena.player.cell, arena.enemies()[0].cell, arena.enemies()[0].turns_until_dash, arena.turns_taken]
	check("nothing to take back before the first turn", arena.can_undo(), false)
	press("DWE")
	check("a turn moves the player and the rival", [arena.player.cell, arena.enemies()[0].cell != FAR, arena.turns_taken], [Vector2i(5, 2), true, 1])
	arena.undo()
	check("undo puts the pieces and the turn count back", [arena.player.cell, arena.enemies()[0].cell, arena.enemies()[0].turns_until_dash, arena.turns_taken, arena.can_undo()], start + [false])
	check("the cursor and the drawing follow", [arena.selection.point, arena.view.position_of(arena.player)], [arena.selection.cell_to_point(Vector2i(4, 3)), arena.grid.map_to_local(Vector2i(4, 3))])

	setup(Vector2i(4, 3), [FAR])
	press("4")
	press("WWWWE")
	check("dash cools down", [arena.player.cell, arena.player.abilities[3].turns_until_ready > 0], [Vector2i(4, 1), true])
	arena.undo()
	check("undo makes the dash ready again", [arena.player.cell, arena.player.abilities[3].turns_until_ready], [Vector2i(4, 3), 0])

	setup(Vector2i(4, 3), [Vector2i(4, 1)])
	arena.enemies()[0].health = 1
	press("2")
	press("WWWWE")
	check("thrown paperwork makes a rival with 1 motivation give up", arena.enemies().size(), 0)
	arena.undo()
	check("undo brings the rival back", [arena.enemies().size(), arena.enemies()[0].cell if arena.enemies().size() else null, arena.enemies()[0].health if arena.enemies().size() else null], [1, Vector2i(4, 1), 1])

	setup(Vector2i(4, 3), [Vector2i(6, 3)])
	press("DSE")
	check("caught", [arena.finished, results], [true, [false]])
	check("a loss can be taken back", arena.can_undo(), true)
	arena.undo()
	check("after undo the combat goes on", [arena.finished, arena.player.cell, arena.view.status_label.text == "A rival took your form."], [false, Vector2i(4, 3), false])
	press("AWE")
	check("and takes turns again", arena.turns_taken, 1)

	setup(Vector2i(7, 3), [])
	arena.add(Goal.new(Vector2i(8, 3)))
	arena.view.finish()
	press("DWE")
	check("a win can't be taken back", [arena.finished, arena.can_undo()], [true, false])

	setup(Vector2i(4, 3), [])
	for turn in Arena.UNDO_LIMIT + 5:
		press("E")
	check("only the last turns are kept", arena.history.size(), Arena.UNDO_LIMIT)


func test_save_data() -> void:
	SaveData.path = "user://test_save.cfg"
	DirAccess.remove_absolute(SaveData.path)
	SaveData.reload()
	check("a fresh save", [SaveData.cleared_count(stages), SaveData.next_floor(stages), SaveData.is_unlocked(stages, 0), SaveData.is_unlocked(stages, 1), SaveData.intro_seen], [0, 0, true, false, false])
	check("a first clear is a best", SaveData.record_clear(stages[0], 9), true)
	check("more turns is not", [SaveData.record_clear(stages[0], 12), SaveData.best(stages[0])], [false, 9])
	check("fewer turns is", [SaveData.record_clear(stages[0], 7), SaveData.best(stages[0])], [true, 7])
	check("the next floor opens", [SaveData.is_unlocked(stages, 1), SaveData.is_unlocked(stages, 2), SaveData.next_floor(stages)], [true, false, 1])
	SaveData.intro_seen = true
	SaveData.music_volume = 0.25
	SaveData.save()
	SaveData.reload()
	check("the file keeps the floors and settings", [SaveData.best(stages[0]), SaveData.is_cleared(stages[1]), SaveData.intro_seen, SaveData.music_volume], [7, false, true, 0.25])
	for stage in stages:
		SaveData.record_clear(stage, 5)
	check("every floor cleared", [SaveData.cleared_count(stages), SaveData.next_floor(stages)], [stages.size(), -1])
	SaveData.reset_progress()
	SaveData.reload()
	check("reset forgets the floors, keeps the settings", [SaveData.cleared_count(stages), SaveData.intro_seen, SaveData.music_volume], [0, false, 0.25])
	var app := root.get_node("App")
	check("volume 0 is silent, 1 is full", [app.volume_db(0.0), app.volume_db(1.0)], [-80.0, 0.0])


func game_text(game) -> Array:
	var dialog_text := ""
	if game.dialog:
		dialog_text = game.dialog.title_label.text
	return [game.stage, game.floor_label.text, dialog_text]


func floor_name(index: int) -> String:
	return "Floor %d of %d: %s" % [index + 1, stages.size(), StageList.stage_title(stages[index])]


# The game scene with the test's save file, starting on `start_floor`.
func start_game(start_floor := 0):
	# The autoload's name isn't known yet when this script is compiled.
	root.get_node("App").start_floor = start_floor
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


func test_game() -> void:
	arena.free()
	arena = null
	SaveData.path = "user://test_save.cfg"
	DirAccess.remove_absolute(SaveData.path)
	SaveData.reload()
	var game = start_game()
	check("starts on the first floor", [game_text(game), game.arena.goal_name, game.turn_label.text, game.undo_button.disabled], [[0, floor_name(0), ""], "elevator", "Turn 1", true])
	var wait: Array[Vector2i] = [game.arena.player.cell]
	game.arena.take_turn(game.arena.player.abilities[0], wait)
	game.arena.view.finish()
	check("a turn counts and can be taken back", [game.turn_label.text, game.undo_button.disabled], ["Turn 2", false])
	game.undo()
	check("undo from the game", [game.turn_label.text, game.arena.turns_taken, game.undo_button.disabled], ["Turn 1", 0, true])

	await end_combat(game, false)
	check("caught: a dialog, the floor stays", game_text(game), [0, floor_name(0), "Caught!"])
	game.restart()
	await process_frame
	check("start again closes it", [game_text(game), game.arena.finished], [[0, floor_name(0), ""], false])

	game.arena.turns_taken = 6
	await end_combat(game, true)
	check("cleared: a dialog with the turns", [game_text(game), game.dialog.text_label.text], [[0, floor_name(0), "Floor cleared!"], "Test ending. Cleared in 6 turns."])
	check("the clear is saved", [SaveData.best(stages[0]), SaveData.is_unlocked(stages, 1)], [6, true])
	game.restart()
	game.arena.turns_taken = 4
	await end_combat(game, true)
	check("a better clear", [game.dialog.text_label.text, SaveData.best(stages[0])], ["Test ending. Cleared in 4 turns. A new best!", 4])
	game.next_floor()
	await process_frame
	check("next floor", [game_text(game), game.arena.objective_text(), game.arena.enemies().size(), game.turn_label.text], [[1, floor_name(1), ""], "Reach the stairs.", 2, "Turn 1"])

	game.open_pause_menu()
	check("the pause menu pauses", [game_text(game)[2], paused], ["Paused", true])
	game.close_dialog()
	check("resume", [game.dialog, paused], [null, false])
	game.free()

	game = start_game(stages.size() - 1)
	check("starts on the floor asked for", game_text(game), [stages.size() - 1, floor_name(stages.size() - 1), ""])
	check("with the best so far", game.turn_label.text, "Turn 1")
	await end_combat(game, true)
	check("clearing the last floor ends the game", game_text(game)[2], "You got the job!")
	game.free()

	var menu = load("res://menu/main_menu.tscn").instantiate()
	root.add_child(menu)
	check("the menu continues from the first floor not cleared", [menu.continue_button.visible, menu.continue_button.text], [true, "Continue: floor 2, %s" % StageList.stage_title(stages[1])])
	menu.show_floors()
	var floor_buttons: Array = menu.floor_grid.get_children()
	check("cleared and open floors can be picked, the rest are locked", floor_buttons.map(func(button): return button.disabled), range(stages.size()).map(func(index): return index > 1 and index != stages.size() - 1))
	check("a floor button", floor_buttons[0].text, "1. %s\nCleared in 4 turns" % StageList.stage_title(stages[0]))
	menu.free()
	DirAccess.remove_absolute(SaveData.path)
