extends Node
## Autoload "Art": the sprite atlas and shared drawing helpers.
##
## Atlas sprites are named "<base>_<SE|SW|NW|NE>". Each has an offset from its anchor, and the anchor
## is the ground centre of the tile the piece stands on, so draw_sprite() takes the world pixel
## position of that tile centre (Iso.to_screen).
##
## Our own pictures live in the atlas beside the placeholders. art/map.json, which tools/make_atlas.py copies into
## atlas.json, says who uses them: `dress` applies it to the building table, `swaps` to pictures drawn by name.

const Tokens := preload("res://src/view/tokens.gd")

var texture: Texture2D
## name -> [x, y, w, h, offset_x, offset_y]
var sprites: Dictionary = {}
## Placeholder name -> {sprite, scale}: pictures drawn instead of it wherever it is asked for by name.
var swaps: Dictionary = {}
var _looks: Dictionary = {}
var _icons: Dictionary = {}
var _frames: Dictionary = {}


func _ready() -> void:
	texture = load("res://assets/atlas.png")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/atlas.json"))
	sprites = data["sprites"]
	use_map(data.get("map", {}))


## Takes over a map of our own pictures. Entries without a picture are left out, so their pieces keep the placeholder.
func use_map(map: Dictionary) -> void:
	_looks = {}
	swaps = {}
	for id in map.get("buildings", {}):
		if has(map["buildings"][id].get("sprite", "")):
			_looks[id] = map["buildings"][id]
	for base in map.get("pictures", {}):
		if has(map["pictures"][base].get("sprite", "")):
			swaps[base] = map["pictures"][base]
	_icons.clear()
	_frames.clear()


## Gives a building definition its own picture, if the map has one: sprite, turn, scale and tint are all replaced,
## and the door that is drawn over pictures without one goes away unless the entry says "draw_door".
func dress(id: String, def: Dictionary) -> void:
	var look: Dictionary = _looks.get(id, {})
	if look.is_empty():
		return
	def["sprite"] = look["sprite"]
	def["sprite_turn"] = int(look.get("sprite_turn", 0))
	def["sprite_scale"] = float(look.get("sprite_scale", 1.0))
	def.erase("tint")
	if look.has("tint"):
		def["tint"] = Color(String(look["tint"]))
	if def.has("door") and not look.get("draw_door", false):
		def["door"] = def["door"].duplicate()
		def["door"].erase("wall")


func has(base: String) -> bool:
	return sprites.has(base + "_SE")


## How many working frames a picture has, named "<base>_w1", "<base>_w2" and so on: 0 for a still one.
## Such a picture may also have "<base>_off" for a building that stands idle.
func frames(base: String) -> int:
	if not _frames.has(base):
		var n := 0
		while sprites.has("%s_w%d_SE" % [base, n + 1]):
			n += 1
		_frames[base] = n
	return _frames[base]


## Draws an atlas sprite with its anchor at `pos`. `facing` is the piece's facing on the map and `rot`
## the view rotation; together they pick which of the four pictures to use.
func draw_sprite(ci: CanvasItem, base: String, facing: int, rot: int, pos: Vector2,
		modulate: Color = Color.WHITE, scale: float = 1.0) -> void:
	if swaps.has(base):
		scale *= float(swaps[base].get("scale", 1.0))
		base = swaps[base]["sprite"]
	var s: Array = sprites.get(base + "_" + Iso.suffix(facing, rot), [])
	if s.is_empty():
		return
	ci.draw_texture_rect_region(texture, Rect2(pos + Vector2(s[4], s[5]) * scale, Vector2(s[2], s[3]) * scale),
		Rect2(s[0], s[1], s[2], s[3]), modulate)


## A texture of one sprite for use in UI (buttons, cards). Cached.
func icon(base: String, facing: int = 0) -> AtlasTexture:
	if swaps.has(base):
		base = swaps[base]["sprite"]
	var key := base + "_" + Iso.SUFFIX[facing & 3]
	if _icons.has(key):
		return _icons[key]
	var s: Array = sprites.get(key, [])
	if s.is_empty():
		return null
	var t := AtlasTexture.new()
	t.atlas = texture
	t.region = Rect2(s[0], s[1], s[2], s[3])
	_icons[key] = t
	return t


## Draws an item as a small token centred on `pos`. `size` is its width in pixels.
## Items have no art in the pack: view/tokens.gd draws each from its colour and shape in Defs.items. The shape of an
## instrument or a set is its own id.
func draw_item(ci: CanvasItem, item_id: String, pos: Vector2, size: float = 22.0) -> void:
	Tokens.paint(ci, item_id, pos, size)


## The outline of an item filled with one colour, for what nobody has seen yet.
func draw_item_silhouette(ci: CanvasItem, item_id: String, pos: Vector2, size: float, color: Color) -> void:
	Tokens.paint_silhouette(ci, item_id, pos, size, color)


## Whether an item is an instrument, by its shape. Sets of instruments are not.
func is_instrument(item_id: String) -> bool:
	return Tokens.is_instrument(item_id)


func _ellipse(c: Vector2, rx: float, ry: float, n: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
