extends Control
## A simple line picture for buttons, drawn in code on a 24 by 24 grid.

const CablePainter := preload("res://src/systems/power/painter.gd")
const StorePainter := preload("res://src/systems/storage/painter.gd")

var icon: String = "":
	set(v):
		if icon != v:
			icon = v
			queue_redraw()
var color: Color = Color.WHITE:
	set(v):
		if color != v:
			color = v
			queue_redraw()


func _init(icon_name: String = "", px: float = 40.0, tint: Color = Color.WHITE) -> void:
	icon = icon_name
	color = tint
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	paint(self, icon, size * 0.5, minf(size.x, size.y), color)


static func paint(ci: CanvasItem, what: String, centre: Vector2, px: float, col: Color) -> void:
	var s := px / 24.0
	var o := centre - Vector2(12, 12) * s
	var w := 2.4 * s
	var line := func(pts: Array, width: float = w) -> void:
		var p := PackedVector2Array()
		for i in range(0, pts.size(), 2):
			p.append(o + Vector2(pts[i], pts[i + 1]) * s)
		ci.draw_polyline(p, col, width, true)
	var fill := func(pts: Array) -> void:
		var p := PackedVector2Array()
		for i in range(0, pts.size(), 2):
			p.append(o + Vector2(pts[i], pts[i + 1]) * s)
		ci.draw_colored_polygon(p, col)
	var dot := func(x: float, y: float, r: float) -> void:
		ci.draw_circle(o + Vector2(x, y) * s, r * s, col, true, -1.0, true)
	var arc := func(x: float, y: float, r: float, from: float, to: float) -> void:
		ci.draw_arc(o + Vector2(x, y) * s, r * s, deg_to_rad(from), deg_to_rad(to), 28, col, w, true)
	match what:
		"build":
			line.call([5, 20, 13.5, 10.5], 3.6 * s)
			fill.call([8, 6.5, 12.5, 3, 20.5, 9.5, 17.5, 13.5, 14, 10.5, 12, 11.5])
		"remove":
			line.call([4.5, 6.5, 19.5, 6.5])
			line.call([9.5, 6, 9.5, 3.5, 14.5, 3.5, 14.5, 6])
			line.call([6.5, 7, 7.5, 20.5, 16.5, 20.5, 17.5, 7])
			line.call([10.3, 10.5, 10.6, 17])
			line.call([13.7, 10.5, 13.4, 17])
		"crew":
			arc.call(12, 9.5, 6, 0, 360)
			fill.call([8.5, 8, 15.5, 8, 15.5, 11, 14, 12.5, 10, 12.5, 8.5, 11])
			line.call([4.5, 21, 6, 17.5, 9, 16.5, 15, 16.5, 18, 17.5, 19.5, 21])
		"scan":
			arc.call(12, 12, 9, 0, 360)
			arc.call(12, 12, 4.5, 0, 360)
			line.call([12, 12, 18, 5.5])
			dot.call(7.8, 15.4, 1.8)
		"goals":
			line.call([6, 21.5, 6, 3])
			fill.call([6, 3.5, 19, 5, 15.5, 8.8, 19, 12.8, 6, 13.5])
		"turn_view":
			arc.call(12, 12, 8, -40, 220)
			fill.call([21.8, 9.5, 14.5, 8.6, 19.5, 2.8])
			fill.call([12, 8.5, 17, 11, 12, 13.5, 7, 11])
		"rotate":
			arc.call(12, 12.5, 7.5, -30, 250)
			fill.call([21.6, 10.8, 14, 9.6, 19.6, 4.2])
		"home":
			line.call([3.5, 12, 12, 4, 20.5, 12])
			line.call([6, 11, 6, 20, 18, 20, 18, 11])
			line.call([12, 20, 12, 14.5], 3.4 * s)
		"pause":
			line.call([8.5, 5, 8.5, 19], 3.6 * s)
			line.call([15.5, 5, 15.5, 19], 3.6 * s)
		"play":
			fill.call([7, 4, 20, 12, 7, 20])
		"left":
			line.call([14.5, 5.5, 8, 12, 14.5, 18.5], 3.0 * s)
		"stop":
			fill.call([6.5, 6.5, 17.5, 6.5, 17.5, 17.5, 6.5, 17.5])
		"pencil":
			line.call([7, 17, 17, 7], 4.4 * s)
			fill.call([3.5, 20.5, 4.6, 15.8, 8.2, 19.4])
		"note":
			dot.call(7.5, 17.5, 3.2)
			dot.call(17, 15.5, 3.2)
			line.call([10, 17.5, 10, 6, 19.4, 4, 19.4, 15.5])
			line.call([10, 7, 19.4, 5], 3.4 * s)
		"menu":
			for y in [6.0, 12.0, 18.0]:
				line.call([4, y, 20, y])
		"check":
			line.call([4.5, 12.5, 10, 18, 19.5, 6.5], 3.2 * s)
		"close":
			line.call([6, 6, 18, 18], 2.8 * s)
			line.call([18, 6, 6, 18], 2.8 * s)
		"undo":
			line.call([6, 9, 15, 9, 18.5, 11, 19.5, 14, 18.5, 17, 15, 19, 8, 19])
			fill.call([9.5, 3.8, 9.5, 14.2, 3, 9])
		"level":
			line.call([12, 3, 21, 8, 12, 13, 3, 8, 12, 3])
			line.call([3, 13, 12, 18, 21, 13])
		"area":
			for q in [[4, 9, 4, 4, 9, 4], [15, 4, 20, 4, 20, 9], [20, 15, 20, 20, 15, 20], [9, 20, 4, 20, 4, 15]]:
				line.call(q)
			dot.call(12, 12, 2.4)
		"single":
			line.call([12, 5, 20.5, 12, 12, 19, 3.5, 12, 12, 5])
			dot.call(12, 12, 2.4)
		"sun":
			dot.call(12, 12, 4.6)
			for i in 8:
				var a := TAU * i / 8.0
				line.call([12 + cos(a) * 7.4, 12 + sin(a) * 7.4, 12 + cos(a) * 10.4, 12 + sin(a) * 10.4])
		"bolt":
			fill.call([13.5, 2, 5, 13.5, 11, 13.5, 9.5, 22, 19, 9.5, 12.8, 9.5])
		"stock":
			line.call([12, 3.5, 20, 8, 20, 16.5, 12, 21, 4, 16.5, 4, 8, 12, 3.5])
			line.call([4, 8, 12, 12.5, 20, 8])
			line.call([12, 12.5, 12, 21])
		"line":
			for x in [3.0, 9.5, 16.0]:
				line.call([x, 6.5, x + 5, 12, x, 17.5], 2.8 * s)
		"info":
			arc.call(12, 12, 9, 0, 360)
			dot.call(12, 7.6, 1.6)
			line.call([12, 11, 12, 17], 2.8 * s)
		"good":
			var star: Array = []
			for i in 10:
				var r := 10.0 if i % 2 == 0 else 4.4
				star.append(12 + sin(TAU * i / 10.0) * r)
				star.append(12.6 - cos(TAU * i / 10.0) * r)
			fill.call(star)
		"lock":
			ci.draw_rect(Rect2(o + Vector2(5, 11) * s, Vector2(14, 9.5) * s), col)
			line.call([8, 11, 8, 7.5, 9.5, 5, 12, 4, 14.5, 5, 16, 7.5, 16, 11])
		"right":
			line.call([4, 12, 17, 12], 2.8 * s)
			fill.call([14, 5.5, 21.5, 12, 14, 18.5])
		"food":
			line.call([7.5, 3, 7.5, 21], 2.6 * s)
			line.call([4.5, 3, 4.5, 8.5, 10.5, 8.5, 10.5, 3], 1.8 * s)
			fill.call([15, 3, 18.5, 6, 18.5, 13.5, 15, 13.5])
			line.call([16, 3.5, 16, 21], 2.6 * s)
		"water":
			dot.call(12, 15, 6)
			fill.call([12, 2.5, 17.2, 12.2, 6.8, 12.2])
		"bottle":
			ci.draw_rect(Rect2(o + Vector2(9.6, 1.8) * s, Vector2(4.8, 3.4) * s), col)
			fill.call([10, 6.2, 14, 6.2, 17, 10, 17, 21.6, 7, 21.6, 7, 10])
		"cup":
			fill.call([3.5, 5, 16.5, 5, 15, 20.5, 5, 20.5])
			arc.call(16, 11.5, 4.2, -75, 80)
		"cup_empty":
			line.call([3.5, 5, 5, 20.5, 15, 20.5, 16.5, 5, 3.5, 5])
			arc.call(16, 11.5, 4.2, -75, 80)
		"bowl":
			fill.call([2.5, 11.5, 21.5, 11.5, 19.8, 16.2, 16, 20, 8, 20, 4.2, 16.2])
			line.call([8.5, 9, 9.6, 6.6, 8.5, 4.2], 2.0 * s)
			line.call([14, 9, 15.1, 6.6, 14, 4.2], 2.0 * s)
		"bowl_empty":
			line.call([2.5, 10, 4.4, 16.5, 8, 20, 16, 20, 19.6, 16.5, 21.5, 10], 2.6 * s)
		"bed":
			line.call([3, 5.5, 3, 20], 2.8 * s)
			line.call([3, 16, 21, 16, 21, 20], 2.8 * s)
			fill.call([5.2, 13.6, 5.2, 10, 9.6, 10, 9.6, 13.6])
			fill.call([11, 13.6, 11, 9, 19, 9, 21, 11, 21, 13.6])
		"zed":
			line.call([6, 5.5, 18, 5.5, 6, 18.5, 18, 18.5], 3.4 * s)
		"plus":
			ci.draw_rect(Rect2(o + Vector2(9.2, 3.5) * s, Vector2(5.6, 17) * s), col)
			ci.draw_rect(Rect2(o + Vector2(3.5, 9.2) * s, Vector2(17, 5.6) * s), col)
		"tower":
			line.call([12, 2, 12, 21])
			line.call([6, 21.5, 12, 6, 18, 21.5])
			line.call([4, 21.5, 20, 21.5])
		"health":
			dot.call(8, 8.8, 4.9)
			dot.call(16, 8.8, 4.9)
			fill.call([3.8, 11.4, 12, 9, 20.2, 11.4, 12, 20.8])
		"mood":
			arc.call(12, 12, 8.8, 0, 360)
			dot.call(8.8, 9.6, 1.5)
			dot.call(15.2, 9.6, 1.5)
			arc.call(12, 12.2, 4.4, 20, 160)
		"hurt":
			dot.call(12, 12, 10.5)
			ci.draw_rect(Rect2(o + Vector2(10, 6) * s, Vector2(4, 12) * s), Color.WHITE)
			ci.draw_rect(Rect2(o + Vector2(6, 10) * s, Vector2(12, 4) * s), Color.WHITE)
		"hat":
			fill.call([4.5, 13.5, 5.5, 8, 9, 5, 15, 5, 18.5, 8, 19.5, 13.5])
			line.call([2.5, 16.5, 21.5, 16.5], 3.2 * s)
		"pack":
			line.call([8.5, 7, 8.5, 3.5, 15.5, 3.5, 15.5, 7])
			fill.call([5, 9, 7.5, 6.5, 16.5, 6.5, 19, 9, 19, 21, 5, 21])
			ci.draw_rect(Rect2(o + Vector2(8.5, 13) * s, Vector2(7, 4.5) * s), Color(0, 0, 0, 0.55))
		"finger":
			dot.call(12, 9, 4)
			arc.call(12, 9, 8, 0, 360)


## Draws the picture of a building definition: its sprite, or a plain stand-in when it has none.
class Piece extends Control:
	const Shapes := preload("res://src/systems/logistics/shapes.gd")
	const Palette := preload("res://src/view/palette.gd")
	static var _shapes: Shapes = Shapes.new()
	var def: Dictionary = {}

	func _init(d: Dictionary, px: Vector2) -> void:
		def = d
		custom_minimum_size = px
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var tint: Color = def.get("tint", Color.WHITE)
		var base: String = def.get("sprite", "")
		if base != "":
			var t := Art.icon(base, int(def.get("sprite_turn", 0)))
			if t != null:
				var ts := t.region.size
				var k := minf(minf(size.x / ts.x, size.y / ts.y), 1.6)
				draw_texture_rect_region(t.atlas, Rect2((size - ts * k) * 0.5, ts * k), t.region, tint)
				return
		if not _belt_piece(def.get("class", "")):
			_stand_in(tint)

	## Belt pieces as they look on the map, with their arrows.
	func _belt_piece(kind: String) -> bool:
		var list: Array = []
		var rail: Color = def.get("tint", Shapes.RAIL)
		var belt := func(at: Vector2, dir: int, side: int = 0) -> void: list.append([at, _shapes.belt(dir, 1 << side, 0, rail, Shapes.Look.BUILT)])
		match kind:
			"belt": belt.call(Vector2.ZERO, 0)
			"splitter", "smart_splitter":
				list.append([Vector2.ZERO, _shapes.junction(0, [Shapes.CHEVRON, Shapes.CHEVRON, Shapes.CHEVRON], def.get("tint", Palette.of(kind)), Shapes.Look.BUILT)])
			"merger":
				list.append([Vector2.ZERO, _shapes.junction(0, [], def.get("tint", Palette.of(kind)), Shapes.Look.BUILT)])
			"belt_bridge": list.append([Vector2.ZERO, _shapes.bridge(0, 1, 0, rail, Shapes.Look.BUILT)])
			"underground": list.append([Vector2.ZERO, _shapes.underground(0, false, 0, rail, Shapes.Look.BUILT)])
			"belt_lift": list.append([Vector2.ZERO, _shapes.lift(0, true, 0, rail, Shapes.Look.BUILT)])
			_: return false
		# All of it, scaled to fit.
		_shapes.begin()
		for e in list:
			_shapes.put(e[0], 0, 0, e[1])
		var batches: Array = _shapes.finish()
		batches.sort_custom(func(a: Object, b: Object) -> bool:
			return Iso.depth(a.cell, 0) + a.level * 1.5 + a.bias < Iso.depth(b.cell, 0) + b.level * 1.5 + b.bias)
		var lo := Vector2(1e9, 1e9)
		var hi := -lo
		for b in batches:
			for v: Vector2 in b.verts:
				lo = lo.min(v)
				hi = hi.max(v)
		var k := minf(minf(size.x / (hi.x - lo.x), size.y / (hi.y - lo.y)) * 0.96, 1.8)
		draw_set_transform(size * 0.5 - (lo + hi) * 0.5 * k, 0.0, Vector2(k, k))
		for b in batches:
			b.paint(self)
		draw_set_transform(Vector2.ZERO)
		return true

	func _stand_in(tint: Color) -> void:
		var c := size * 0.5
		var w := minf(size.x, size.y * 1.6) * 0.46
		var kind: String = def.get("class", "")
		var body := Color("8d99a6") * tint
		if kind == "track":
			_slab(c, w, 8.0, Color("5d6670") * tint)
			for i in 2:
				var m := c + Vector2(-0.22 + 0.44 * i, -0.11 + 0.22 * i) * w - Vector2(0, 2)
				draw_polyline(PackedVector2Array([m + Vector2(-0.02, -0.17) * w, m + Vector2(0.18, 0.09) * w, m + Vector2(-0.3, 0.05) * w]), Color("f2a63c"), 4.0, true)
		elif kind == "pipe" or kind == "valve":
			draw_line(c - Vector2(w, w * 0.5) * 0.8, c + Vector2(w, w * 0.5) * 0.8, body.darkened(0.35), w * 0.4, true)
			draw_line(c - Vector2(w, w * 0.5) * 0.8 - Vector2(0, 3), c + Vector2(w, w * 0.5) * 0.8 - Vector2(0, 3), body.lightened(0.2), w * 0.16, true)
		elif kind == "cable":
			CablePainter.coil(self, c, w * 0.8, tint)
		elif kind == "pole" or kind == "switch":
			CablePainter.box(self, c + Vector2(0, w * 0.18), def, w / 32.0, true, true, tint)
		elif kind == "pile":
			for i in StorePainter.HEAP.size():
				Art.draw_item(self, ["iron_ore", "iron_ingot", "iron_plate"][i % 3], c + (StorePainter.HEAP[i] + Vector2(0, 8)) * w / 42.0, w * 0.75)
		elif kind == "storage":
			var k := w / 65.0
			var at := func(p: Vector2, h: float) -> Vector2:
				return c + Vector2((p.x - p.y) * Iso.HALF_W, (p.x + p.y) * Iso.HALF_H - h) * k * 1.25
			StorePainter.draw_pallet(self, at, {"iron_ore": 12, "iron_ingot": 6}, tint, k * 1.25)
		elif def.get("height", "tall") == "tall":
			_slab(c + Vector2(0, w * 0.1), w * 0.8, w * 0.7, body)
		else:
			_slab(c, w, 10.0, body)

	func _slab(c: Vector2, w: float, h: float, col: Color) -> void:
		var top := c - Vector2(0, h * 0.5)
		var l := Vector2(-w, 0); var r := Vector2(w, 0); var f := Vector2(0, w * 0.5); var d := Vector2(0, h)
		draw_colored_polygon(PackedVector2Array([top + l, top + f, top + f + d, top + l + d]), col.darkened(0.3))
		draw_colored_polygon(PackedVector2Array([top + f, top + r, top + r + d, top + f + d]), col.darkened(0.48))
		draw_colored_polygon(PackedVector2Array([top + l, top - f, top + r, top + f]), col)
