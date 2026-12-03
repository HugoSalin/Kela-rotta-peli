extends SceneTree

# Makes the tile set the pieces of a stage are painted with: one tile per kind of piece,
# each drawn as the game draws that piece, with its skin's texture if it has one.
# The Combat stage tools plugin runs it when a skin changes, and from Project > Tools >
# Combat: Redraw piece tiles. Without the editor, run it from the repository root after
# adding a kind or changing a piece's look, then import the project:
#   godot --headless --path rotta-pohja --script res://combat/tools/make_piece_tiles.gd
#   godot --headless --path rotta-pohja --import
# The tile set file is written only when the kinds changed; otherwise only the image is.

const IMAGE_PATH := "res://combat/piece_tiles.png"
const TILE_SET_PATH := "res://combat/piece_tiles.tres"
const TILE := Vector2i(80, 70)
const FLOOR_LINE := 2.0
const MARK_SIZE := 0.85
const MARK_LINE := 5.0
const NONE := Color(0, 0, 0, 0)

var image: Image


func _initialize() -> void:
	var kinds := Kinds.ALL.keys()
	# The first row stays empty: a painted stage refers to a piece's tile by its place,
	# which is on the second row.
	image = Image.create_empty(TILE.x * kinds.size(), TILE.y * 2, false, Image.FORMAT_RGBA8)
	# A piece's color may depend on the board, so it gets an empty one.
	var arena := Arena.new()
	for kind in kinds:
		var entity := Kinds.create(kind, Vector2i.ZERO)
		entity.arena = arena
		var skin := Kinds.skin(kind)
		if skin:
			paint_skin(Kinds.tile(kind), skin)
			continue
		match entity.shape:
			Entity.Shape.HEX:
				paint_hex(Kinds.tile(kind), 1.0, entity.color(), ArenaView.LINE_COLOR, FLOOR_LINE)
			Entity.Shape.CIRCLE:
				paint_circle(Kinds.tile(kind), entity.radius, entity.color())
			Entity.Shape.MARK:
				paint_hex(Kinds.tile(kind), MARK_SIZE, NONE, entity.color(), MARK_LINE)
	arena.free()
	image.save_png(IMAGE_PATH)
	if painted_kinds() != kinds:
		ResourceSaver.save(tile_set(kinds), TILE_SET_PATH)
	print("Drew the tiles of %d kinds of piece." % kinds.size())
	quit()


# ---- The tile set ----

# The kinds the tile set on disk has tiles for, in their order; empty if there is none.
func painted_kinds() -> Array:
	if not ResourceLoader.exists(TILE_SET_PATH):
		return []
	var existing: TileSet = load(TILE_SET_PATH)
	var source := existing.get_source(0) as TileSetAtlasSource
	var result := []
	for index in source.get_tiles_count():
		var tile := source.get_tile_id(index)
		result.append(source.get_tile_data(tile, 0).get_custom_data("kind"))
	return result


func tile_set(kinds: Array) -> TileSet:
	var result := TileSet.new()
	result.tile_shape = TileSet.TILE_SHAPE_HEXAGON
	result.tile_offset_axis = TileSet.TILE_OFFSET_AXIS_VERTICAL
	result.tile_size = TILE
	result.add_custom_data_layer()
	result.set_custom_data_layer_name(0, "kind")
	result.set_custom_data_layer_type(0, TYPE_STRING)
	var source := TileSetAtlasSource.new()
	source.resource_name = "Pieces"
	# The tile set refers to the image file instead of holding a copy of it.
	var texture := ImageTexture.create_from_image(image)
	texture.take_over_path(IMAGE_PATH)
	source.texture = texture
	source.texture_region_size = TILE
	result.add_source(source)
	for kind in kinds:
		source.create_tile(Kinds.tile(kind))
		source.get_tile_data(Kinds.tile(kind), 0).set_custom_data("kind", kind)
	return result


# ---- Painting ----

# The skin's texture, placed on the tile as the game places it on a cell. What falls
# outside the tile is cut off.
func paint_skin(tile: Vector2i, skin: PieceSkin) -> void:
	var texture: Image = skin.texture.get_image()
	if texture.is_compressed():
		texture.decompress()
	texture.convert(Image.FORMAT_RGBA8)
	var place: Rect2 = skin.rect_at(Vector2(TILE) / 2)
	var size := Vector2i(place.size.round()).max(Vector2i.ONE)
	texture.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	var corner := Vector2i(place.position.round())
	var inside := Rect2i(corner, size).intersection(Rect2i(Vector2i.ZERO, TILE))
	if inside.has_area():
		image.blend_rect(texture, Rect2i(inside.position - corner, inside.size), tile * TILE + inside.position)


# A hex of that share of the tile, filled, with a line along its edge.
func paint_hex(tile: Vector2i, size: float, fill: Color, line: Color, line_width: float) -> void:
	var half := Vector2(TILE) / 2
	# How much shorter a step straight toward a slanted edge is than a step sideways.
	var slant := half.y / Vector2(half.x / 2, half.y).length()
	for x in TILE.x:
		for y in TILE.y:
			var offset := (Vector2(x, y) + Vector2(0.5, 0.5) - half).abs()
			var depth: float = min(half.y * size - offset.y, (half.x * size - offset.y * half.x / 2 / half.y - offset.x) * slant)
			if abs(depth) <= line_width / 2:
				image.set_pixel(tile.x * TILE.x + x, tile.y * TILE.y + y, line)
			elif depth > 0 and fill.a > 0:
				image.set_pixel(tile.x * TILE.x + x, tile.y * TILE.y + y, fill)


func paint_circle(tile: Vector2i, radius: float, fill: Color) -> void:
	var half := Vector2(TILE) / 2
	for x in TILE.x:
		for y in TILE.y:
			if (Vector2(x, y) + Vector2(0.5, 0.5) - half).length() <= radius:
				image.set_pixel(tile.x * TILE.x + x, tile.y * TILE.y + y, fill)
