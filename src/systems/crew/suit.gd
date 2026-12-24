extends RefCounted
## Draws an astronaut's picture with the trim of the suit in their own colour, on the map and in panels.
##
## MASK holds the trim of the eight astronaut sprites in white and grey, side by side in the order of FRAMES; it
## is laid over the sprite in the colour wanted. It only fits sprites of the size it was made from, so when the
## art changes (other sizes in the atlas) astronauts simply keep the colours they are painted with.

const Looks := preload("res://src/systems/crew/looks.gd")

const COLORS := [Color("ffb52e"), Color("3fc1b0"), Color("5b9bf0"), Color("ef5a4c"), Color("8fd14f"), Color("b98af0"),
	Color("f58ac0"), Color("f4f1ea"), Color("ffe95c"), Color("7ad7f5"), Color("c98a5a"), Color("4f6fd8")]
const LOOKS := ["astronautA", "astronautB"]
const WIDE := 42
## Heights of the eight sprites the mask was made from.
const TALL := {"astronautA_SE": 75, "astronautA_SW": 75, "astronautA_NW": 77, "astronautA_NE": 77,
	"astronautB_SE": 77, "astronautB_SW": 77, "astronautB_NW": 77, "astronautB_NE": 77}
## Rows of the picture above the legs.
const SEATED := 57.0
## Rows shown in a portrait: head and shoulders.
const BUST := 45.0

static var _mask: ImageTexture


static func mask() -> Texture2D:
	if _mask == null:
		var i := Image.new()
		if i.load_png_from_buffer(Marshalls.base64_to_raw(MASK)) != OK:
			return null
		_mask = ImageTexture.create_from_image(i)
	return _mask


static func color(trim: int) -> Color:
	return COLORS[posmod(trim, COLORS.size())]


## Column of a sprite in the mask, or -1 when it does not fit.
static func frame(sprite: String) -> int:
	var s: Array = Art.sprites.get(sprite, [])
	if s.is_empty() or int(s[2]) != WIDE or int(s[3]) != int(TALL.get(sprite, -1)):
		return -1
	return TALL.keys().find(sprite)


## Like Art.draw_sprite. `rows` > 0 draws only that much of the picture from the top. `who` adds their hair and the
## gear they wear, and unless `hat` is false the hat of their role.
static func draw(ci: CanvasItem, look: String, trim: int, facing: int, rot: int, pos: Vector2, tint: Color, scale: Vector2, rows: float = 0.0,
		who: Object = null, hat: bool = true) -> void:
	var side := Iso.suffix(facing, rot)
	var sprite := look + "_" + side
	var s: Array = Art.sprites.get(sprite, [])
	if s.is_empty():
		return
	var h: float = s[3] if rows <= 0.0 else minf(rows, s[3])
	var corner := pos + Vector2(s[4], s[5]) * scale
	if who != null:
		Looks.pack(ci, who, side, corner, scale, tint, true)
	_put(ci, sprite, trim, Rect2(corner, Vector2(s[2], h) * scale), Rect2(0, 0, s[2], h), tint, who)
	if who != null:
		Looks.pack(ci, who, side, corner, scale, tint, false)
		if hat:
			Looks.hat(ci, who.role, Vector2(pos.x, corner.y), scale, tint, 1.0 if side == "SE" or side == "NE" else -1.0)


## Head and shoulders, filling `r`; a little smaller under a hat. `who` as in draw().
static func bust(ci: CanvasItem, look: String, trim: int, r: Rect2, tint: Color = Color.WHITE, who: Object = null) -> void:
	var sprite := look + "_SE"
	if not Art.sprites.has(sprite):
		return
	var part := Rect2(0, 0, WIDE, BUST)
	var k := minf(r.size.x / part.size.x, r.size.y / (part.size.y + (Looks.hat_height(who) if who != null else 0.0)))
	var size := part.size * k
	var corner := r.position + Vector2((r.size.x - size.x) * 0.5, r.size.y - size.y)
	_put(ci, sprite, trim, Rect2(corner, size), part, tint, who)
	if who != null:
		Looks.hat(ci, who.role, corner + Vector2(20.0 * k, 0), Vector2(k, k), tint)


static func _put(ci: CanvasItem, sprite: String, trim: int, to: Rect2, part: Rect2, tint: Color, who: Object = null) -> void:
	var s: Array = Art.sprites[sprite]
	ci.draw_texture_rect_region(Art.texture, to, Rect2(Vector2(s[0], s[1]) + part.position, part.size), tint)
	var i := frame(sprite)
	# The first colour is the one in the picture.
	if posmod(trim, COLORS.size()) != 0 and i >= 0 and mask() != null:
		ci.draw_texture_rect_region(mask(), to, Rect2(Vector2(i * WIDE, 0) + part.position, part.size), tint * color(trim))
	if who != null and i >= 0:
		Looks.paint(ci, who, i, to, part, tint)


const MASK := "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"
