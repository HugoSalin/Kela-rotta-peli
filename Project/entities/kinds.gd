class_name Kinds

# Every kind of piece a stage can paint on its Entities layer.
#
# Each kind has:
#   type        the class of the piece it makes.
#   name        what the stage editor calls it: the name of its tile source in the palette.
#   properties  (optional) values set on the new piece, for kinds that share a class.
#
# In piece_tiles.tres each kind is its own tile source, whose id is the kind's place in this
# list, and whose one tile carries the kind's key as its custom data `kind`. Painted stages
# store that id, so add new kinds at the end and never reorder or remove one.
# How a kind looks is set by its skin, skins/<kind>.tres (see piece_skin.gd).

static var ALL: Dictionary[String, Dictionary] = {
	"player": {type = Player, name = "Player start"},
	"enemy": {type = Enemy, name = "Rival"},
	"intern": {type = Intern, name = "Intern"},
	"manager": {type = Manager, name = "Manager"},
	"desk": {type = Desk, name = "Desk"},
	"pillar": {type = Pillar, name = "Pillar"},
	"chair": {type = Chair, name = "Office chair"},
	"keycard": {type = Keycard, name = "Key card"},
	"wet_floor": {type = WetFloor, name = "Wet floor"},
	"elevator": {type = Elevator, name = "Elevator (brings rivals)"},
	"goal": {type = Goal, name = "Goal"},
	"application": {type = Document, name = "Document: application", properties = {called = "the application"}},
	"cv": {type = Document, name = "Document: CV", properties = {called = "the CV", body_color = Color(0.7, 0.85, 0.95)}},
	"tax_card": {type = Document, name = "Document: tax card", properties = {called = "the tax card", body_color = Color(0.75, 0.93, 0.7)}},
	"coworker": {type = Npc, name = "Ritva, the ally (story mode only)"},
	"boss": {type = Boss, name = "The Owner (boss)"},
}
# Each kind's tile source in piece_tiles.tres holds one tile, at these atlas coordinates.
const PIECE_TILE := Vector2i(0, 0)
# The plain floor tile in floor_tiles.tres. Any tile of that set counts as floor.
const FLOOR_TILE := Vector2i(0, 0)
const SKIN_FOLDER := "res://skins/"
# Pieces the game makes during play that no stage paints. They can have a skin too.
const UNPAINTED := ["paperwork"]

# Skins already loaded, by kind; null for a kind without a skin file.
static var skins: Dictionary[String, PieceSkin] = {}


# A new piece of that kind on the cell.
static func create(kind: String, cell: Vector2i) -> Entity:
	var entity: Entity = ALL[kind].type.new(cell)
	entity.kind = kind
	var properties: Dictionary = ALL[kind].get("properties", {})
	for property in properties:
		entity.set(property, properties[property])
	return entity


# The id of the kind's tile source in piece_tiles.tres.
static func source_id(kind: String) -> int:
	return ALL.keys().find(kind)


# The kind's skin, or null if it has no skin file or its skin has no texture.
static func skin(kind: String) -> PieceSkin:
	if not skins.has(kind):
		var path := SKIN_FOLDER + kind + ".tres"
		skins[kind] = load(path) if ResourceLoader.exists(path) else null
	var result := skins[kind]
	return result if result and result.texture else null
