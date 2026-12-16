extends SceneTree

# Draws the tiles that stages paint their pieces with, and makes the tile set that holds them.
#
# Each kind of piece (see Kinds.ALL) gets its own image, tiles/pieces/<kind>.png,
# drawn as the game draws the piece: its skin's texture if it has one, otherwise its plain
# shape. In the tile set each kind is a separate tile source named after the kind, so the
# editor's tile palette lists the pieces by name.
#
# The Combat stage tools plugin runs this whenever a skin changes, and from
# Project > Tools > Combat: Redraw piece tiles. To run it by hand, from the repository root:
#   godot --headless --path Project --script res://tools/make_piece_tiles.gd
#   godot --headless --path Project --import
#
# The images are always drawn again. The tile set file is only written when the kinds, their
# names or the cell size changed, so the editor doesn't have to reload it for a new look.

const IMAGE_FOLDER := "res://tiles/pieces/"
const TILE_SET_PATH := "res://tiles/piece_tiles.tres"
# The size of a cell, the same as in floor_tiles.tres.
const TILE := Vector2i(160, 140)
const EDGE_WIDTH := 4.0
# Pieces that others can stand on (a goal, wet floor) are drawn as a hex outline this much
# smaller than the cell, with a thicker line.
const OUTLINE_SIZE := 0.85
const OUTLINE_WIDTH := 10.0
const TRANSPARENT := Color(0, 0, 0, 0)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(IMAGE_FOLDER)
	# Some pieces pick their color from the board (a goal is grey while locked), so they
	# are drawn on an empty one.
	var arena := Arena.new()
	for kind in Kinds.ALL:
		var entity := Kinds.create(kind, Vector2i.ZERO)
		entity.arena = arena
		draw_piece(entity).save_png(image_path(kind))
	arena.free()
	var tile_set := load_tile_set()
	if tile_set == null or tile_set.tile_size != TILE or tile_sources(tile_set) != wanted_sources():
		ResourceSaver.save(make_tile_set(), TILE_SET_PATH)
	print("Drew the tiles of %d kinds of piece." % Kinds.ALL.size())
	quit()


func image_path(kind: String) -> String:
	return IMAGE_FOLDER + kind + ".png"


# ---- The tile set ----

func load_tile_set() -> TileSet:
	return load(TILE_SET_PATH) if ResourceLoader.exists(TILE_SET_PATH) else null


# What each tile source of the tile set is: [source id, kind, name], sorted by id.
func tile_sources(tile_set: TileSet) -> Array:
	var result := []
	if tile_set == null:
		return result
	for index in tile_set.get_source_count():
		var id := tile_set.get_source_id(index)
		var source := tile_set.get_source(id) as TileSetAtlasSource
		var tile := source.get_tile_data(Kinds.PIECE_TILE, 0) if source.has_tile(Kinds.PIECE_TILE) else null
		result.append([id, tile.get_custom_data("kind") if tile else "", source.resource_name])
	result.sort()
	return result


func wanted_sources() -> Array:
	return Kinds.ALL.keys().map(func(kind): return [Kinds.source_id(kind), kind, Kinds.ALL[kind].name])


func make_tile_set() -> TileSet:
	var result := TileSet.new()
	result.tile_shape = TileSet.TILE_SHAPE_HEXAGON
	result.tile_offset_axis = TileSet.TILE_OFFSET_AXIS_VERTICAL
	result.tile_size = TILE
	result.add_custom_data_layer()
	result.set_custom_data_layer_name(0, "kind")
	result.set_custom_data_layer_type(0, TYPE_STRING)
	for kind in Kinds.ALL:
		var source := TileSetAtlasSource.new()
		source.resource_name = Kinds.ALL[kind].name
		# The tile set refers to the image file instead of holding a copy of it.
		var texture := ImageTexture.create_from_image(Image.load_from_file(image_path(kind)))
		texture.take_over_path(image_path(kind))
		source.texture = texture
		source.texture_region_size = TILE
		result.add_source(source, Kinds.source_id(kind))
		source.create_tile(Kinds.PIECE_TILE)
		source.get_tile_data(Kinds.PIECE_TILE, 0).set_custom_data("kind", kind)
	return result


# ---- Drawing ----

func draw_piece(entity: Entity) -> Image:
	var image := Image.create_empty(TILE.x, TILE.y, false, Image.FORMAT_RGBA8)
	var skin := Kinds.skin(entity.kind)
	if skin:
		draw_skin(image, skin)
		return image
	match entity.shape:
		Entity.Shape.HEX:
			draw_hex(image, 1.0, entity.color(), ArenaView.LINE_COLOR, EDGE_WIDTH)
		Entity.Shape.CIRCLE:
			draw_circle(image, entity.radius, entity.color())
		Entity.Shape.MARK:
			draw_hex(image, OUTLINE_SIZE, TRANSPARENT, entity.color(), OUTLINE_WIDTH)
	return image


# The skin's texture, placed as the game places it on a cell. What falls outside the tile
# is cut off.
func draw_skin(image: Image, skin: PieceSkin) -> void:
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
		image.blend_rect(texture, Rect2i(inside.position - corner, inside.size), inside.position)


# A flat-topped hex centered in the image, `size` times as big as the cell, filled with
# `fill` and edged with a line of `line_color`.
func draw_hex(image: Image, size: float, fill: Color, line_color: Color, line_width: float) -> void:
	var half := Vector2(TILE) / 2
	# Distances to a slanted edge are measured across x and y; this turns them into the
	# distance straight toward the edge, so the line is equally thick all around.
	var slant := half.y / Vector2(half.x / 2, half.y).length()
	for x in TILE.x:
		for y in TILE.y:
			var offset := (Vector2(x, y) + Vector2(0.5, 0.5) - half).abs()
			# How far inside the hex the pixel is: negative outside it.
			var depth: float = min(half.y * size - offset.y, (half.x * size - offset.y * half.x / 2 / half.y - offset.x) * slant)
			if abs(depth) <= line_width / 2:
				image.set_pixel(x, y, line_color)
			elif depth > 0 and fill.a > 0:
				image.set_pixel(x, y, fill)


func draw_circle(image: Image, radius: float, fill: Color) -> void:
	var center := Vector2(TILE) / 2
	for x in TILE.x:
		for y in TILE.y:
			if (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(center) <= radius:
				image.set_pixel(x, y, fill)
