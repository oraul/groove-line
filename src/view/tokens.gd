extends RefCounted
## Draws the tokens of items: the small pictures on belts, in machines, on cards. Everything is code: `shape` in
## Defs.items says which drawing, `color` its main colour. Art.draw_item is the way in for everybody else.
##
## A drawing is a list of areas and strokes in units where the token reaches from -1 to 1 both ways (y down). Each
## one is drawn twice: first all of it a little wider in EDGE, which gives every token the same light rim and keeps
## dark goods visible on the dark belt, then in its own colours.
##
## A new instrument needs a `_shape_NAME` function here and NAME in INSTRUMENTS.

## Shapes that are instruments. "instrument" is the plain one for those without a drawing of their own.
const INSTRUMENTS := ["bell", "chime_set", "cymbal", "xylophone", "drum", "tambourine", "guitar", "violin", "banjo", "harp", "piano",
	"accordion", "trumpet", "horn", "saxophone", "electric_guitar", "electric_piano", "synthesizer", "organ", "instrument"]
## Shapes that are an open case, and the drawing that lies in it.
const CASES := {"drum_kit": "drum", "marching_set": "trumpet", "percussion_section": "bell", "strings_section": "violin",
	"brass_section": "horn", "electric_section": "electric_guitar", "orchestra_crate": "note"}
## Everything else.
const GOODS := ["ore", "ingot", "plate", "rod", "coil", "box", "drop", "gem", "log", "food", "discs", "skin", "valve", "plug",
	"tool_belt", "medic_kit", "carry_frame", "boots", "suit"]

const EDGE := Color("fff4de")
const GOLD := Color("ffcf3f")
const CREAM := Color("fdf3dc")
const INK := Color("241d22")
const WOOD := Color("7a4522")
## Width of the light rim: this part of the size, but at most RIM_MOST pixels.
const RIM := 0.08
const RIM_MOST := 3.4
## Polygons are widened at this scale, because the rounding of corners is coarse in small units.
const FINE := 100.0

## "id|colour|shape|rim" -> [rim parts, own parts]; a part is [points, width, colour], width 0 for an area.
static var _made: Dictionary = {}


## The name of the drawing of an item. An instrument without one of its own falls back on its id, so that
## "tuned_guitar" with the shape "instrument" is a guitar.
static func shape_of(id: String) -> String:
	var shape: String = Defs.items.get(id, {}).get("shape", "box")
	if shape == "instrument":
		var plain := id.trim_prefix("tuned_")
		if INSTRUMENTS.has(plain):
			return plain
	return shape


static func is_instrument(id: String) -> bool:
	return INSTRUMENTS.has(shape_of(id))


## Several instruments packed together. The empty crate is not one.
static func is_set(id: String) -> bool:
	var shape := shape_of(id)
	return CASES.has(shape) and CASES[shape] != "note"


static func paint(ci: CanvasItem, id: String, pos: Vector2, size: float) -> void:
	var h := size * 0.5
	ci.draw_colored_polygon(Transform2D(0.0, Vector2(h, h), 0.0, pos) * Pen._oval(Vector2(0, 0.62), 0.95, 0.38), Color(0, 0, 0, 0.28))
	var parts := _parts(id, minf(size * RIM, RIM_MOST) / h)
	_show(ci, parts[0], pos, h, EDGE)
	_show(ci, parts[1], pos, h)


## Only the outline of an item, filled with one colour.
static func paint_silhouette(ci: CanvasItem, id: String, pos: Vector2, size: float, color: Color) -> void:
	_show(ci, _parts(id, minf(size * RIM, RIM_MOST) / (size * 0.5))[0], pos, size * 0.5, color)


static func _show(ci: CanvasItem, parts: Array, pos: Vector2, h: float, one: Color = Color.TRANSPARENT) -> void:
	var to := Transform2D(0.0, Vector2(h, h), 0.0, pos)
	for p in parts:
		var c: Color = p[2] if one.a == 0.0 else one
		if p[1] > 0.0:
			ci.draw_polyline(to * (p[0] as PackedVector2Array), c, p[1] * h)
		else:
			ci.draw_colored_polygon(to * (p[0] as PackedVector2Array), c)


static func _parts(id: String, rim: float) -> Array:
	var col: Color = Defs.items.get(id, {}).get("color", Color(0.8, 0.8, 0.8))
	var shape := shape_of(id)
	rim = snappedf(rim, 0.01)
	var key := "%s|%s|%s|%.2f" % [id, col.to_html(), shape, rim]
	if not _made.has(key):
		var pen := Pen.new(col)
		pen.draw(shape)
		if id.begins_with("tuned_"):
			pen.gold_note()
		_made[key] = [pen.widened(rim), pen.parts]
	return _made[key]


class Pen extends RefCounted:
	var parts: Array = []
	var col: Color
	var dark: Color
	var deep: Color
	var light: Color
	## Where the drawing goes: used to put an instrument into a case.
	var place := Transform2D.IDENTITY

	func _init(c: Color) -> void:
		col = c
		dark = c.darkened(0.35)
		deep = c.darkened(0.6)
		light = c.lightened(0.4)

	func draw(shape: String) -> void:
		if CASES.has(shape):
			_case(CASES[shape])
		elif has_method("_shape_" + shape):
			call("_shape_" + shape)
		else:
			_shape_box()

	## The same parts, wider all round by `rim`.
	func widened(rim: float) -> Array:
		var out: Array = []
		for p in parts:
			if p[1] > 0.0:
				var line: PackedVector2Array = p[0]
				var w: float = p[1] + rim * 2.0
				if line[0] != line[-1]:
					line = line.duplicate()
					line[0] += line[1].direction_to(line[0]) * rim
					line[-1] += line[-2].direction_to(line[-1]) * rim
				out.append([line, w, p[2]])
				continue
			var big: PackedVector2Array = Transform2D(0.0, Vector2(FINE, FINE), 0.0, Vector2.ZERO) * (p[0] as PackedVector2Array)
			# Areas may be listed either way round; what comes back the other way round would be a hole.
			if Geometry2D.is_polygon_clockwise(big):
				big.reverse()
			for g in Geometry2D.offset_polygon(big, rim * FINE, Geometry2D.JOIN_ROUND):
				if not Geometry2D.is_polygon_clockwise(g):
					out.append([Transform2D(0.0, Vector2(1.0 / FINE, 1.0 / FINE), 0.0, Vector2.ZERO) * g, 0.0, p[2]])
		return out

	# ---------------------------------------------------------------- strokes; points are x, y, x, y ...

	static func _pts(xy: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, xy.size(), 2):
			out.append(Vector2(xy[i], xy[i + 1]))
		return out

	static func _oval(c: Vector2, rx: float, ry: float, turn: float = 0.0, n: int = 20) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in n:
			var a := TAU * i / n
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(turn))
		return pts

	func fill(points: PackedVector2Array, c: Color) -> void:
		parts.append([place * points, 0.0, c])

	func area(xy: Array, c: Color) -> void:
		fill(_pts(xy), c)

	func stroke(points: PackedVector2Array, w: float, c: Color) -> void:
		parts.append([place * points, w * place.get_scale().x, c])

	func line(xy: Array, w: float, c: Color) -> void:
		stroke(_pts(xy), w, c)

	func rect(x0: float, y0: float, x1: float, y1: float, c: Color) -> void:
		area([x0, y0, x1, y0, x1, y1, x0, y1], c)

	func dot(x: float, y: float, r: float, c: Color) -> void:
		oval(x, y, r, r, c)

	func oval(x: float, y: float, rx: float, ry: float, c: Color, turn: float = 0.0) -> void:
		fill(_oval(Vector2(x, y), rx, ry, turn), c)

	func ring(x: float, y: float, rx: float, ry: float, w: float, c: Color, from: float = 0.0, to: float = TAU) -> void:
		var pts := PackedVector2Array()
		for i in 25:
			var a := lerpf(from, to, i / 24.0)
			pts.append(Vector2(x + cos(a) * rx, y + sin(a) * ry))
		if to - from >= TAU:
			pts[24] = pts[0]
		stroke(pts, w, c)

	## Turns (along, across) into places on the diagonal from the lower left to the upper right.
	static func _slant(xy: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, xy.size(), 2):
			out.append(Vector2(xy[i] + xy[i + 1], xy[i + 1] - xy[i]) * 0.7071)
		return out

	func slant_dot(u: float, v: float, r: float, c: Color) -> void:
		var p := _slant([u, v])[0]
		dot(p.x, p.y, r, c)

	# ---------------------------------------------------------------- goods

	func _shape_ore() -> void:
		area([-1, 0.3, -0.5, -0.6, 0.3, -0.8, 1, -0.1, 0.6, 0.6, -0.4, 0.7], dark)
		area([-0.5, -0.6, 0.3, -0.8, 0.2, 0, -0.5, 0.1], col)

	func _shape_ingot() -> void:
		area([-1, 0, -0.2, -0.45, 1, 0, 1, 0.4, 0.2, 0.8, -1, 0.4], dark)
		area([-1, 0, -0.2, -0.45, 1, 0, 0.2, 0.45], col.lightened(0.3))

	func _shape_plate() -> void:
		area([-1, 0.1, 0, -0.4, 1, 0.1, 1, 0.3, 0, 0.8, -1, 0.3], dark)
		area([-1, 0.1, 0, -0.4, 1, 0.1, 0, 0.6], col)

	func _shape_rod() -> void:
		line([-0.8, 0.5, 0.8, -0.5], 0.6, dark)
		line([-0.8, 0.38, 0.8, -0.62], 0.24, light)

	func _shape_coil() -> void:
		ring(0, 0, 0.65, 0.65, 0.52, dark)
		ring(0, 0, 0.65, 0.65, 0.2, light, PI, TAU)

	func _shape_drop() -> void:
		var pts := PackedVector2Array([Vector2(0, -1)])
		for i in 17:
			var a := lerpf(-0.6, PI + 0.6, i / 16.0)
			pts.append(Vector2(0, 0.15) + Vector2(cos(a), sin(a)) * 0.7)
		fill(pts, col)
		dot(-0.25, 0.1, 0.18, light)

	func _shape_gem() -> void:
		area([0, -1, 0.7, -0.2, 0, 0.8, -0.7, -0.2], col)
		area([0, -1, 0.7, -0.2, 0, -0.1], light)

	func _shape_log() -> void:
		line([-0.8, 0.3, 0.6, -0.4], 0.84, dark)
		dot(0.6, -0.4, 0.42, light)

	func _shape_food() -> void:
		oval(0, 0, 0.85, 0.6, dark)
		oval(0, -0.15, 0.7, 0.42, col)

	func _shape_box() -> void:
		area([-0.8, -0.1, 0, -0.55, 0.8, -0.1, 0.8, 0.45, 0, 0.9, -0.8, 0.45], dark)
		area([-0.8, -0.1, 0, -0.55, 0.8, -0.1, 0, 0.35], col)

	## A leaning row of small round discs.
	func _shape_discs() -> void:
		for x in [0.42, 0.0, -0.42]:
			oval(x + 0.1, 0.05, 0.34, 0.68, deep)
			oval(x, 0.0, 0.34, 0.68, col if x > -0.4 else light)
		dot(-0.42, 0.0, 0.12, deep)

	## A round skin with a loose rim, one side rolled up.
	func _shape_skin() -> void:
		oval(0, 0.1, 0.92, 0.6, dark)
		oval(0, 0.0, 0.92, 0.58, col)
		ring(0, 0.0, 0.68, 0.4, 0.09, dark)
		area([0.2, 0.52, 0.55, -0.1, 0.92, -0.02, 0.82, 0.3], light)
		line([0.2, 0.52, 0.55, -0.1, 0.92, -0.02], 0.1, dark)

	## A piston with a button on top and a pipe through it.
	func _shape_valve() -> void:
		line([-0.88, 0.28, 0.88, 0.28], 0.36, dark)
		rect(-0.38, -0.3, 0.38, 0.88, col)
		rect(-0.24, -0.3, -0.06, 0.88, light)
		rect(-0.46, -0.36, 0.46, -0.16, dark)
		rect(-0.09, -0.7, 0.09, -0.36, deep)
		oval(0, -0.76, 0.34, 0.16, CREAM)

	## A cable with a plug at its end.
	func _shape_plug() -> void:
		var pts := PackedVector2Array()
		for i in 13:
			var a := lerpf(PI * 0.5, PI * 1.5, i / 12.0)
			pts.append(Vector2(-0.3 + cos(a) * 0.5, 0.25 + sin(a) * 0.5))
		pts.append(Vector2(0.0, -0.25))
		stroke(PackedVector2Array([Vector2(0.75, 0.75)]) + pts, 0.24, deep)
		for y in [-0.45, -0.05]:
			line([0.5, y, 0.92, y], 0.15, Color("c9d2dc"))
		area([-0.1, -0.5, 0.15, -0.7, 0.55, -0.7, 0.55, 0.2, 0.15, 0.2, -0.1, 0.0], col)
		rect(0.15, -0.55, 0.3, 0.05, deep)

	# ---------------------------------------------------------------- gear

	## A belt with a buckle and two tools hanging from it.
	func _shape_tool_belt() -> void:
		line([-0.45, 0.0, -0.45, 0.86], 0.2, Color("8d97a5"))
		area([-0.8, 0.5, -0.1, 0.5, -0.1, 0.9, -0.8, 0.9], Color("6b7686"))
		line([0.5, 0.0, 0.5, 0.9], 0.2, Color("e8483f"))
		line([0.5, 0.5, 0.5, 0.9], 0.3, Color("e8483f"))
		area([-1, -0.5, -0.4, -0.36, 0.4, -0.36, 1, -0.5, 1, -0.02, 0.4, 0.12, -0.4, 0.12, -1, -0.02], col)
		line([-0.95, -0.4, -0.4, -0.27, 0.4, -0.27, 0.95, -0.4], 0.08, light)
		rect(-0.24, -0.46, 0.24, 0.22, GOLD)
		rect(-0.11, -0.3, 0.11, 0.06, deep)

	## A small case with a cross.
	func _shape_medic_kit() -> void:
		line([-0.34, -0.45, -0.34, -0.82, 0.34, -0.82, 0.34, -0.45], 0.17, dark)
		rect(-0.92, -0.5, 0.92, 0.82, CREAM)
		rect(-0.92, 0.58, 0.92, 0.82, Color("c9bfa8"))
		rect(-0.17, -0.32, 0.17, 0.62, col)
		rect(-0.47, -0.02, 0.47, 0.32, col)

	## Two uprights with bars and a shelf to put goods on.
	func _shape_carry_frame() -> void:
		for y in [-0.55, -0.12]:
			line([-0.46, y, 0.46, y], 0.17, light)
		for x in [-0.5, 0.5]:
			line([x, -0.95, x, 0.7], 0.24, col)
		area([-0.8, 0.5, 0.8, 0.5, 0.95, 0.86, -0.95, 0.86], dark)
		area([-0.62, -0.02, 0.62, -0.02, 0.62, 0.52, -0.62, 0.52], Color("d9b36c"))
		line([-0.62, 0.24, 0.62, 0.24], 0.1, dark)

	func _shape_boots() -> void:
		for x in [-0.42, 0.44]:
			area([x - 0.36, -0.8, x + 0.12, -0.8, x + 0.12, 0.16, x + 0.5, 0.3, x + 0.5, 0.66, x - 0.36, 0.66], col)
			rect(x - 0.4, -0.86, x + 0.16, -0.6, light)
			rect(x - 0.4, 0.62, x + 0.54, 0.84, INK)
			line([x - 0.1, -0.3, x + 0.16, -0.3], 0.1, CREAM)
			line([x - 0.1, -0.04, x + 0.16, -0.04], 0.1, CREAM)

	## A padded suit with a hood.
	func _shape_suit() -> void:
		line([-0.42, -0.2, -0.82, 0.42], 0.34, dark)
		line([0.42, -0.2, 0.82, 0.42], 0.34, dark)
		area([-0.5, -0.35, 0.5, -0.35, 0.56, 0.92, 0.1, 0.92, 0, 0.55, -0.1, 0.92, -0.56, 0.92], col)
		dot(0, -0.55, 0.42, col)
		dot(0, -0.52, 0.26, CREAM)
		line([0, -0.1, 0, 0.5], 0.1, CREAM)
		for y in [0.1, 0.36]:
			line([-0.44, y, 0.44, y], 0.07, dark)

	# ---------------------------------------------------------------- cases

	func _case(lead: String) -> void:
		# The lid leans back behind the case; the instrument lies on the dark lining.
		area([-0.74, -0.86, 0.74, -0.86, 0.92, -0.42, -0.92, -0.42], dark)
		area([-0.62, -0.75, 0.62, -0.75, 0.74, -0.46, -0.74, -0.46], light)
		rect(-0.94, -0.46, 0.94, 0.88, col)
		rect(-0.76, -0.32, 0.76, 0.7, INK)
		for x in [-0.52, 0.52]:
			rect(x - 0.1, 0.68, x + 0.1, 0.92, GOLD)
		var in_case := Pen.new(col.lightened(0.3))
		in_case.place = Transform2D(0.0, Vector2(0.56, 0.56), 0.0, Vector2(0, 0.19))
		if lead == "note":
			in_case._shape_note()
		else:
			in_case.draw(lead)
		# Its outline in cream, filled with the colour of the lining.
		for p in in_case.widened(0.055):
			p[2] = CREAM
			parts.append(p)
		for p in in_case.parts:
			p[2] = deep.lerp(INK, 0.3) if p[2].get_luminance() < 0.6 else light
			parts.append(p)

	func _shape_note() -> void:
		line([-0.35, 0.55, -0.35, -0.7, 0.65, -0.88, 0.65, 0.35], 0.2, light)
		oval(-0.55, 0.6, 0.34, 0.26, light, -0.3)
		oval(0.45, 0.42, 0.34, 0.26, light, -0.3)

	func gold_note() -> void:
		line([0.6, 0.66, 0.6, 0.02, 0.86, 0.16], 0.13, GOLD)
		oval(0.46, 0.7, 0.2, 0.15, GOLD, -0.3)

	# ---------------------------------------------------------------- instruments

	## The plain one: a small lute.
	func _shape_instrument() -> void:
		oval(-0.2, 0.25, 0.6, 0.5, col)
		line([0, 0, 0.8, -0.9], 0.32, dark)
		dot(-0.2, 0.25, 0.18, dark)

	func _shape_bell() -> void:
		dot(0, 0.72, 0.2, deep)
		ring(0, -0.78, 0.14, 0.14, 0.12, dark)
		area([-0.22, -0.64, 0.22, -0.64, 0.42, -0.4, 0.5, 0.05, 0.6, 0.35, 0.86, 0.62, -0.86, 0.62, -0.6, 0.35, -0.5, 0.05, -0.42, -0.4], col)
		area([-0.2, -0.52, -0.02, -0.52, -0.14, 0.3, -0.42, 0.3, -0.3, -0.2], light)
		rect(-0.62, 0.34, 0.62, 0.47, dark)

	func _shape_chime_set() -> void:
		var ends := [0.88, 0.66, 0.44, 0.22, 0.0]
		for i in 5:
			var x := -0.7 + i * 0.35
			line([x, -0.7, x, ends[i]], 0.2, col if i % 2 == 0 else light)
			line([x + 0.06, -0.6, x + 0.06, ends[i]], 0.06, dark)
		line([-0.92, -0.76, 0.92, -0.76], 0.22, WOOD)

	## On a stand, tilted.
	func _shape_cymbal() -> void:
		line([0, -0.3, 0, 0.6], 0.13, Color("8d97a5"))
		line([-0.45, 0.88, 0, 0.45, 0.45, 0.88], 0.13, Color("8d97a5"))
		oval(0, -0.24, 0.98, 0.38, dark, -0.22)
		oval(-0.01, -0.3, 0.96, 0.35, col, -0.22)
		oval(-0.01, -0.31, 0.62, 0.21, light, -0.22)
		oval(-0.01, -0.33, 0.52, 0.16, col, -0.22)
		oval(-0.03, -0.42, 0.24, 0.16, light, -0.22)
		dot(-0.04, -0.58, 0.09, INK)

	func _shape_xylophone() -> void:
		var bars := [Color("e8483f"), Color("f59a2e"), Color("f4d53c"), Color("5fbf57"), Color("4a9be8"), Color("9a6fe0")]
		line([-0.9, -0.42, 0.9, -0.14], 0.12, WOOD)
		line([-0.9, 0.6, 0.9, 0.3], 0.12, WOOD)
		for i in 6:
			var x := -0.76 + i * 0.304
			var half := 0.74 - i * 0.085
			rect(x - 0.125, 0.1 - half, x + 0.125, 0.1 + half, bars[i])
		line([0.12, 0.9, 0.76, 0.68], 0.11, CREAM)
		dot(0.78, 0.68, 0.17, col)

	func _shape_drum() -> void:
		var body := PackedVector2Array([Vector2(-0.8, -0.38)])
		for i in 13:
			var a := lerpf(PI, 0.0, i / 12.0)
			body.append(Vector2(cos(a) * 0.8, 0.52 + sin(a) * 0.32))
		body.append(Vector2(0.8, -0.38))
		fill(body, col)
		line([-0.78, -0.1, -0.45, 0.68, -0.12, 0.05, 0.12, 0.05, 0.45, 0.68, 0.78, -0.1], 0.1, CREAM)
		ring(0, 0.52, 0.8, 0.32, 0.16, dark, 0.0, PI)
		oval(0, -0.38, 0.86, 0.36, dark)
		oval(0, -0.42, 0.74, 0.27, CREAM)
		line([-0.1, -0.42, 0.8, -0.86], 0.13, WOOD)
		dot(-0.12, -0.42, 0.13, WOOD)

	func _shape_tambourine() -> void:
		dot(0, 0, 0.6, CREAM)
		ring(0, 0, 0.7, 0.7, 0.44, dark)
		ring(0, 0, 0.74, 0.74, 0.3, col)
		for i in 5:
			var mid := TAU * i / 5.0 - PI * 0.5
			ring(0, 0, 0.74, 0.74, 0.24, INK, mid - 0.4, mid + 0.4)
			for side: float in [-0.17, 0.17]:
				var at := Vector2.from_angle(mid + side) * 0.76
				dot(at.x, at.y, 0.13, GOLD)

	func _shape_guitar() -> void:
		_neck(0.1, 0.98, 0.17, WOOD.darkened(0.35))
		stroke(_slant([0.92, 0, 1.2, 0]), 0.3, dark)
		slant_dot(-0.56, 0, 0.55, dark)
		slant_dot(-0.02, 0, 0.4, dark)
		slant_dot(-0.56, 0, 0.46, col)
		slant_dot(-0.02, 0, 0.31, col)
		slant_dot(-0.18, 0, 0.2, INK)
		stroke(_slant([-0.72, -0.24, -0.72, 0.24]), 0.13, INK)
		stroke(_slant([-0.72, 0, 0.9, 0]), 0.05, CREAM)

	func _neck(from: float, to: float, w: float, c: Color) -> void:
		stroke(_slant([from, 0, to, 0]), w, c)

	## Upright, with its bow across it.
	func _shape_violin() -> void:
		line([-0.26, 0.1, -0.26, -0.78], 0.16, INK)
		dot(-0.26, -0.82, 0.14, dark)
		line([-0.46, -0.66, -0.06, -0.66], 0.09, INK)
		var half: Array = [0.12, -0.32, 0.36, -0.26, 0.46, -0.08, 0.42, 0.1, 0.22, 0.24, 0.24, 0.38, 0.46, 0.46, 0.55, 0.64, 0.47, 0.84, 0.24, 0.94]
		var pts := _pts(half)
		for i in range(half.size() - 2, -1, -2):
			pts.append(Vector2(-half[i], half[i + 1]))
		fill(Transform2D(0.0, Vector2(-0.26, 0)) * pts, col.lightened(0.15))
		for x in [-0.56, 0.04]:
			line([x, 0.44, x, 0.72], 0.09, INK)
		line([-0.26, 0.62, -0.26, -0.6], 0.14, INK)
		line([-0.44, 0.66, -0.08, 0.66], 0.11, CREAM)
		line([0.52, 0.9, 0.84, -0.86], 0.12, WOOD)
		line([0.66, 0.86, 0.94, -0.72], 0.07, CREAM)

	func _shape_banjo() -> void:
		_neck(-0.1, 0.98, 0.18, WOOD)
		stroke(_slant([0.88, 0, 1.18, 0]), 0.32, dark)
		for u in [0.92, 1.1]:
			stroke(_slant([u, -0.27, u, 0.27]), 0.09, GOLD)
		slant_dot(-0.42, 0, 0.64, Color("8a5a2c"))
		for i in 8:
			var at := _slant([-0.42, 0])[0] + Vector2.from_angle(TAU * i / 8.0) * 0.58
			dot(at.x, at.y, 0.08, GOLD)
		slant_dot(-0.42, 0, 0.48, col.lightened(0.3))
		stroke(_slant([-0.62, -0.18, -0.62, 0.18]), 0.11, WOOD)
		stroke(_slant([-0.62, 0, 0.88, 0]), 0.06, INK)

	func _shape_harp() -> void:
		area([-0.58, -0.55, 0.55, -0.4, -0.45, 0.72], Color(INK, 1.0))
		for i in 5:
			var x := -0.42 + i * 0.19
			line([x, -0.55, x, 0.66 - i * 0.24], 0.07, CREAM)
		line([-0.5, 0.74, 0.62, -0.5], 0.3, dark)
		line([-0.62, 0.78, -0.62, -0.74], 0.22, col)
		line([-0.62, -0.72, -0.34, -0.8, -0.05, -0.62, 0.25, -0.5, 0.55, -0.62, 0.68, -0.5], 0.22, col)
		dot(-0.62, -0.78, 0.17, GOLD)
		line([-0.82, 0.86, -0.2, 0.86], 0.2, dark)

	## A grand piano from its long side: the lid stands open like a wing.
	func _shape_piano() -> void:
		var body := col.lightened(0.1)
		area([-0.86, -0.05, -0.62, -0.88, 0.0, -0.84, 0.32, -0.52, 0.88, -0.36, 0.88, -0.05], body)
		area([-0.66, -0.1, -0.5, -0.74, -0.05, -0.7, 0.26, -0.4, 0.62, -0.28, 0.62, -0.1], Color("c98a3a"))
		line([0.3, -0.05, 0.08, -0.6], 0.08, INK)
		for x in [-0.7, 0.7]:
			line([x, 0.4, x, 0.9], 0.18, body)
		line([0.0, 0.4, 0.0, 0.78], 0.12, body)
		rect(-0.92, -0.08, 0.92, 0.46, body)
		_keys(-0.76, 0.06, 0.76, 0.34, 7)

	func _keys(x0: float, y0: float, x1: float, y1: float, n: int) -> void:
		rect(x0, y0, x1, y1, Color.WHITE)
		var w := (x1 - x0) / n
		for i in range(1, n):
			if i % 7 != 3:
				rect(x0 + w * i - w * 0.27, y0, x0 + w * i + w * 0.27, lerpf(y0, y1, 0.62), INK)

	func _shape_accordion() -> void:
		var folds := 5
		for i in folds:
			var x := -0.42 + i * 0.17
			area([x, -0.6, x + 0.085, -0.76, x + 0.17, -0.6, x + 0.17, 0.6, x + 0.085, 0.76, x, 0.6], INK if i % 2 == 0 else CREAM)
		area([-0.94, -0.62, -0.4, -0.76, -0.4, 0.76, -0.94, 0.62], col)
		area([0.42, -0.76, 0.94, -0.62, 0.94, 0.62, 0.42, 0.76], col)
		for i in 3:
			dot(-0.67, -0.36 + i * 0.36, 0.12, GOLD)
		rect(0.6, -0.5, 0.9, 0.5, Color.WHITE)
		for i in 3:
			rect(0.6, -0.36 + i * 0.27, 0.78, -0.22 + i * 0.27, INK)

	func _shape_trumpet() -> void:
		line([-0.44, -0.1, -0.44, 0.36, -0.34, 0.46, 0.34, 0.46, 0.44, 0.36, 0.44, -0.1], 0.14, dark)
		for x in [-0.22, 0.02, 0.26]:
			line([x, -0.44, x, 0.24], 0.15, dark)
			line([x, -0.6, x, -0.44], 0.07, INK)
			line([x - 0.08, -0.6, x + 0.08, -0.6], 0.12, CREAM)
		line([-0.84, -0.1, 0.5, -0.1], 0.2, col)
		area([-0.94, -0.26, -0.76, -0.18, -0.76, -0.02, -0.94, 0.06], dark)
		area([0.3, -0.2, 0.56, -0.28, 0.92, -0.72, 0.92, 0.52, 0.56, 0.08, 0.3, 0.0], col)
		oval(0.88, -0.1, 0.1, 0.6, dark)

	## A French horn: a coil with a wide bell.
	func _shape_horn() -> void:
		line([-0.12, -0.72, 0.4, -0.72, 0.86, -0.9], 0.13, dark)
		ring(-0.14, -0.14, 0.58, 0.58, 0.2, col)
		ring(-0.14, -0.14, 0.3, 0.3, 0.12, dark)
		line([-0.5, -0.14, 0.2, -0.14], 0.11, dark)
		area([-0.55, 0.2, -0.36, 0.28, 0.12, 0.0, 0.28, 0.18, 0.72, 0.2, 0.92, 0.42, 0.34, 0.94, 0.1, 0.8, -0.1, 0.55, -0.4, 0.5], col)
		oval(0.6, 0.62, 0.42, 0.24, light, -0.72)
		oval(0.62, 0.64, 0.28, 0.14, deep, -0.72)

	func _shape_saxophone() -> void:
		line([-0.86, -0.62, -0.72, -0.84, -0.42, -0.84], 0.13, INK)
		line([-0.6, -0.86, -0.34, -0.8, -0.26, -0.6], 0.15, dark)
		area([-0.36, -0.66, -0.16, -0.7, 0.1, 0.4, 0.22, 0.52, 0.36, 0.42, 0.4, 0.0, 0.22, -0.26, 0.9, -0.34, 0.76, 0.0,
			0.74, 0.5, 0.56, 0.82, 0.24, 0.92, -0.06, 0.76, -0.2, 0.46], col)
		oval(0.56, -0.3, 0.36, 0.13, deep, -0.1)
		for i in 4:
			dot(-0.2 + i * 0.075, -0.4 + i * 0.27, 0.1, CREAM)
		line([-0.42, -0.2, -0.24, 0.44], 0.08, dark)

	## Pointed horns, a pick guard and an angular head.
	func _shape_electric_guitar() -> void:
		_neck(0.0, 1.0, 0.16, Color("e2b877"))
		fill(_slant([0.86, -0.12, 1.14, -0.28, 1.24, -0.06, 1.16, 0.16, 0.86, 0.12]), INK)
		fill(_slant([0.02, -0.14, 0.34, -0.36, 0.3, -0.48, -0.1, -0.5, -0.36, -0.36, -0.6, -0.42, -0.86, -0.6, -1.06, -0.5, -1.02, 0.36,
			-0.86, 0.52, -0.6, 0.44, -0.34, 0.34, -0.1, 0.44, 0.16, 0.44, 0.2, 0.32, 0.02, 0.14]), col)
		fill(_slant([-0.02, -0.14, -0.28, -0.26, -0.72, -0.24, -0.72, 0.3, -0.24, 0.26, -0.02, 0.14]), Color.WHITE)
		for u in [-0.2, -0.46]:
			stroke(_slant([u, -0.17, u, 0.17]), 0.13, INK)
		stroke(_slant([-0.72, 0, 0.9, 0]), 0.05, INK)

	## A thin keyboard on crossed legs.
	func _shape_electric_piano() -> void:
		for s in [-1.0, 1.0]:
			line([-0.52 * s, -0.05, 0.52 * s, 0.9], 0.14, Color("8d97a5"))
		area([-0.8, -0.62, 0.8, -0.62, 0.94, -0.3, -0.94, -0.3], dark)
		rect(-0.94, -0.32, 0.94, 0.2, col)
		_keys(-0.8, -0.2, 0.8, 0.1, 9)

	## A desk of knobs over the keys, seen from above.
	func _shape_synthesizer() -> void:
		rect(-0.94, -0.72, 0.94, 0.76, dark)
		rect(-0.94, -0.72, 0.94, 0.1, col)
		rect(-0.8, -0.58, -0.22, -0.12, INK)
		line([-0.74, -0.35, -0.62, -0.5, -0.46, -0.2, -0.36, -0.42, -0.28, -0.35], 0.08, Color("7dffc8"))
		for x in [0.06, 0.4, 0.74]:
			dot(x, -0.36, 0.16, INK)
			line([x, -0.36, x + 0.07, -0.48], 0.07, CREAM)
		_keys(-0.82, 0.08, 0.82, 0.62, 7)

	## Pipes standing over a case with a row of keys.
	func _shape_organ() -> void:
		var tops := [-0.42, -0.64, -0.9, -0.64, -0.42]
		for i in 5:
			var x := -0.68 + i * 0.34
			line([x, tops[i], x, 0.3], 0.26, GOLD if i % 2 == 0 else Color("e9e3d2"))
			rect(x - 0.08, 0.0, x + 0.08, 0.12, INK)
		rect(-0.94, 0.24, 0.94, 0.9, col)
		_keys(-0.76, 0.36, 0.76, 0.62, 7)
