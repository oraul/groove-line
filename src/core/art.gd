extends Node
## Autoload "Art": the sprite atlas and shared drawing helpers.
##
## Atlas sprites are named "<base>_<SE|SW|NW|NE>". Each has an offset from its anchor, and the anchor
## is the ground centre of the tile the piece stands on, so draw_sprite() takes the world pixel
## position of that tile centre (Iso.to_screen).
##
## Our own pictures live in the atlas beside the placeholders. art/map.json, which tools/make_atlas.py copies into
## atlas.json, says who uses them: `dress` applies it to the building table, `swaps` to pictures drawn by name.

var texture: Texture2D
## name -> [x, y, w, h, offset_x, offset_y]
var sprites: Dictionary = {}
## Placeholder name -> {sprite, scale}: pictures drawn instead of it wherever it is asked for by name.
var swaps: Dictionary = {}
var _looks: Dictionary = {}
var _icons: Dictionary = {}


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


## Draws an item as a small shaded token centred on `pos`. `size` is its width in pixels.
## Items have no art in the pack, so every item is drawn from its colour and shape in Defs.items.
func draw_item(ci: CanvasItem, item_id: String, pos: Vector2, size: float = 22.0) -> void:
	var def: Dictionary = Defs.items.get(item_id, {})
	var col: Color = def.get("color", Color(0.8, 0.8, 0.8))
	var dark := col.darkened(0.35)
	var light := col.lightened(0.3)
	var h := size * 0.5
	ci.draw_colored_polygon(_ellipse(pos + Vector2(0, h * 0.55), h * 0.95, h * 0.4), Color(0, 0, 0, 0.28))
	match def.get("shape", "box"):
		"ore":
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-h, h * 0.3), pos + Vector2(-h * 0.5, -h * 0.6),
				pos + Vector2(h * 0.3, -h * 0.8), pos + Vector2(h, -h * 0.1), pos + Vector2(h * 0.6, h * 0.6), pos + Vector2(-h * 0.4, h * 0.7)]), dark)
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-h * 0.5, -h * 0.6), pos + Vector2(h * 0.3, -h * 0.8),
				pos + Vector2(h * 0.2, 0), pos + Vector2(-h * 0.5, h * 0.1)]), col)
		"ingot":
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-h, 0), pos + Vector2(-h * 0.2, -h * 0.45),
				pos + Vector2(h, 0), pos + Vector2(h, h * 0.4), pos + Vector2(h * 0.2, h * 0.8), pos + Vector2(-h, h * 0.4)]), dark)
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-h, 0), pos + Vector2(-h * 0.2, -h * 0.45),
				pos + Vector2(h, 0), pos + Vector2(h * 0.2, h * 0.45)]), light)
		"plate":
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-h, h * 0.1), pos + Vector2(0, -h * 0.4),
				pos + Vector2(h, h * 0.1), pos + Vector2(h, h * 0.3), pos + Vector2(0, h * 0.8), pos + Vector2(-h, h * 0.3)]), dark)
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-h, h * 0.1), pos + Vector2(0, -h * 0.4),
				pos + Vector2(h, h * 0.1), pos + Vector2(0, h * 0.6)]), col)
		"rod":
			ci.draw_line(pos + Vector2(-h * 0.8, h * 0.5), pos + Vector2(h * 0.8, -h * 0.5), dark, size * 0.3)
			ci.draw_line(pos + Vector2(-h * 0.8, h * 0.38), pos + Vector2(h * 0.8, -h * 0.62), light, size * 0.1)
		"coil":
			ci.draw_arc(pos, h * 0.65, 0, TAU, 16, dark, size * 0.26)
			ci.draw_arc(pos, h * 0.65, PI, TAU, 10, light, size * 0.1)
		"drop":
			ci.draw_colored_polygon(_ellipse(pos + Vector2(0, h * 0.15), h * 0.7, h * 0.7), col)
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-h * 0.5, -h * 0.25), pos + Vector2(0, -h), pos + Vector2(h * 0.5, -h * 0.25)]), col)
			ci.draw_circle(pos + Vector2(-h * 0.25, 0), h * 0.18, light)
		"gem":
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -h), pos + Vector2(h * 0.7, -h * 0.2),
				pos + Vector2(0, h * 0.8), pos + Vector2(-h * 0.7, -h * 0.2)]), col)
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -h), pos + Vector2(h * 0.7, -h * 0.2), pos + Vector2(0, -h * 0.1)]), light)
		"log":
			ci.draw_line(pos + Vector2(-h * 0.8, h * 0.3), pos + Vector2(h * 0.6, -h * 0.4), dark, size * 0.42)
			ci.draw_circle(pos + Vector2(h * 0.6, -h * 0.4), size * 0.21, light)
		"food":
			ci.draw_colored_polygon(_ellipse(pos, h * 0.85, h * 0.6), dark)
			ci.draw_colored_polygon(_ellipse(pos + Vector2(0, -h * 0.15), h * 0.7, h * 0.42), col)
		"instrument", "xylophone", "harp", "accordion", "saxophone", "organ":
			ci.draw_colored_polygon(_ellipse(pos + Vector2(-h * 0.2, h * 0.25), h * 0.6, h * 0.5), col)
			ci.draw_line(pos + Vector2(0, 0), pos + Vector2(h * 0.8, -h * 0.9), dark, size * 0.16)
			ci.draw_circle(pos + Vector2(-h * 0.2, h * 0.25), h * 0.18, dark)
		_:
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-h * 0.8, -h * 0.1), pos + Vector2(0, -h * 0.55),
				pos + Vector2(h * 0.8, -h * 0.1), pos + Vector2(h * 0.8, h * 0.45), pos + Vector2(0, h * 0.9), pos + Vector2(-h * 0.8, h * 0.45)]), dark)
			ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-h * 0.8, -h * 0.1), pos + Vector2(0, -h * 0.55),
				pos + Vector2(h * 0.8, -h * 0.1), pos + Vector2(0, h * 0.35)]), col)


func _ellipse(c: Vector2, rx: float, ry: float, n: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
