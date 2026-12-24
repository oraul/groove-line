extends RefCounted
## What tells astronauts apart on top of their suit: the colour of their hair, the hat of their role and the gear
## they wear. Used by suit.gd for every picture of them, on the map and in panels.
##
## MASK holds, for the same eight sprites and in the same order as the mask in suit.gd, the hair (and beard) in its
## upper rows, a belt across the waist and the boots below, in white and grey. Each is laid over the sprite in the
## colour wanted. Hats and packs are drawn. All numbers are pixels of the sprite; `k` is how large one is drawn.

const HAIR := [Color("2b2a30"), Color("6b4226"), Color("e8824a"), Color("d9b36c"), Color("a9adb5"), Color("7d2f2a")]
const Gear := preload("res://src/data/gear.gd")
const WIDE := 42
## Where the hair ends, the belt begins and ends, and the boots begin.
const NECK := 42.0
const WAIST := 46.0
const HIPS := 56.0
const ANKLES := 60.0
## How far a hat reaches above the head.
const TALL := {"builder": 7.0, "hauler": 5.0, "scout": 19.0, "medic": 9.0}

const YELLOW := Color("ffcf2e")
const CAP := Color("9a5f34")
const GREEN := Color("2f9f74")
const LIGHT := Color("5ff0ff")
const RED := Color("d8322c")
const INK := Color("2a2226")

static var _mask: ImageTexture


static func mask() -> Texture2D:
	if _mask == null:
		var i := Image.new()
		if i.load_png_from_buffer(Marshalls.base64_to_raw(MASK)) != OK:
			return null
		_mask = ImageTexture.create_from_image(i)
	return _mask


## Lays hair, belt and boots over a picture. `column` is that of the sprite in the mask, `part` the piece of the
## sprite that is drawn into `to`.
static func paint(ci: CanvasItem, who: Object, column: int, to: Rect2, part: Rect2, tint: Color) -> void:
	if mask() == null:
		return
	_rows(ci, column, to, part, 0.0, NECK, tint * HAIR[posmod(who.hair, HAIR.size())])
	if who.gear.has("tool"):
		_rows(ci, column, to, part, WAIST, HIPS, tint * _color(who, "tool"))
	if who.gear.has("suit"):
		_rows(ci, column, to, part, ANKLES, 80.0, tint * _color(who, "suit"))


static func _color(who: Object, slot: String) -> Color:
	return Gear.ALL.get(who.gear[slot], {}).get("worn", Color.WHITE)


static func _rows(ci: CanvasItem, column: int, to: Rect2, part: Rect2, from: float, end: float, tint: Color) -> void:
	end = minf(end, part.size.y)
	if end <= from:
		return
	var k := to.size / part.size
	ci.draw_texture_rect_region(mask(), Rect2(to.position + Vector2(0, from * k.y), Vector2(to.size.x, (end - from) * k.y)),
		Rect2(column * WIDE, from, part.size.x, end - from), tint)


# ---------------------------------------------------------------- packs

## The pack on their back. `behind` = true is called before the body is drawn and does something when they look
## towards us, false after it. `corner` is the upper left corner of the sprite, `view` its direction on the screen.
static func pack(ci: CanvasItem, who: Object, view: String, corner: Vector2, k: Vector2, tint: Color, behind: bool) -> void:
	if not who.gear.has("pack") or behind != (view == "SE" or view == "SW"):
		return
	var col := _color(who, "pack") * tint
	var flip := view == "SE" or view == "NE"
	var at := func(x: float, y: float) -> Vector2:
		return corner + Vector2(WIDE - x if flip else x, y) * k
	# Two uprights that reach above the shoulders, with bars between them.
	var posts: Array = [[30.0, 15.0, 53.0], [43.0, 11.0, 47.0]] if not behind else [[38.0, 12.0, 50.0], [45.0, 15.0, 52.0]]
	for w in [4.2, 2.4]:
		var c := INK * tint if w > 4.0 else col
		for p in posts:
			ci.draw_line(at.call(p[0], p[1]), at.call(p[0], p[2]), c, w * k.x * 1.15)
		for y in [5.0, 17.0, 29.0]:
			ci.draw_line(at.call(posts[0][0], posts[0][1] + y), at.call(posts[1][0], posts[1][1] + y), c, w * k.x)


# ---------------------------------------------------------------- hats

## Height of the hat of someone, in pixels of the sprite.
static func hat_height(who: Object) -> float:
	return TALL.get(who.role, 0.0)


## The hat of a role. `top` is the middle of the top of the head.
static func hat(ci: CanvasItem, role: String, top: Vector2, k: Vector2, tint: Color = Color.WHITE, side: float = 1.0) -> void:
	var at := func(x: float, y: float) -> Vector2: return top + Vector2(x * side, y) * k
	var shape := func(xy: Array, c: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(0, xy.size(), 2):
			pts.append(at.call(xy[i], xy[i + 1]))
		ci.draw_colored_polygon(pts, c * tint)
	var oval := func(y: float, rx: float, ry: float, c: Color) -> void:
		var pts := PackedVector2Array()
		for i in 18:
			pts.append(at.call(cos(TAU * i / 18.0) * rx, y + sin(TAU * i / 18.0) * ry))
		ci.draw_colored_polygon(pts, c * tint)
	match role:
		"builder":
			oval.call(9.0, 21.5, 9.5, INK)
			oval.call(8.0, 20.5, 8.5, YELLOW.darkened(0.22))
			shape.call([-15, 7, -14, 0, -9, -5, -3, -7, 3, -7, 9, -5, 14, 0, 15, 7, 8, 11, 0, 13, -8, 11], YELLOW)
			shape.call([-3, -7.5, 3, -7.5, 4, 12.5, -4, 12.5], YELLOW.lightened(0.45))
		"hauler":
			shape.call([-2, 12, 16, 5, 25, 11, 20, 16, 6, 18], CAP.darkened(0.45))
			oval.call(5.5, 18.5, 9.5, INK)
			oval.call(4.0, 18.0, 9.0, CAP)
			oval.call(1.5, 12.0, 5.0, CAP.lightened(0.2))
		"scout":
			shape.call([-18, 9, 0, 17, 18, 9, 18, 15, 0, 23.5, -18, 15], GREEN)
			shape.call([-18, 9, 0, 1, 18, 9, 0, 17], GREEN.darkened(0.25))
			ci.draw_line(at.call(11, 8), at.call(15, -13), INK * tint, 2.6 * k.x)
			ci.draw_circle(at.call(15, -14), 5.0 * k.x, INK * tint)
			ci.draw_circle(at.call(15, -14), 3.9 * k.x, LIGHT * tint)
		"medic":
			shape.call([-17, 9, -19, -5, 0, -10, 19, -5, 17, 9, 0, 17], Color("fdfdff"))
			shape.call([-17, 9, 0, 17, 17, 9, 17.6, 5, 0, 13, -17.6, 5], Color("c9d2de"))
			shape.call([-2.6, -7, 2.6, -7, 2.6, 9, -2.6, 9], RED)
			shape.call([-8, -2, 8, -2, 8, 3.4, -8, 3.4], RED)


const MASK := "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" \
		+ "SUVORK5CYII="
