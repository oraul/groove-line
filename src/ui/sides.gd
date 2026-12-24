extends RefCounted
## The sides of a machine: where goods go in and where they come out, in colours, shapes and words. Used
## by the outline while placing, the selected building, its card, the route tool and the pads on the ground.
##
## Blue is in: an arrow head that points into a notch at the machine. Orange is out: a whole arrow that
## leaves it. Ports for pipes are round. All shapes are drawn on the ground cell the port joins (port.to).
##
## Shapes are lists of points (along, across) in cells, measured from the middle of the footprint cell the
## port is on: `along` runs away from the machine, whose edge is at 0.5.

const Words := preload("res://src/systems/production/words.gd")
const Palette := preload("res://src/view/palette.gd")

static var IN: Color = Palette.of("port_in")
static var OUT: Color = Palette.of("port_out")
static var DARK: Color = Palette.of("port_edge")
## Side of the screen for (port direction + view turn) & 3.
const SIDE: Array[String] = ["lower right", "lower left", "upper left", "upper right"]
const LEGEND := "Blue is where goods go in, orange is where they come out."
const PIPE_NOTE := "Round marks are for pipes."

const HEAD_IN: Array[Vector2] = [Vector2(0.64, 0), Vector2(1.06, 0.28), Vector2(1.34, 0.28), Vector2(0.92, 0), Vector2(1.34, -0.28), Vector2(1.06, -0.28)]
const NOTCH: Array[Vector2] = [Vector2(0.86, -0.4), Vector2(0.56, -0.4), Vector2(0.56, 0.4), Vector2(0.86, 0.4)]
const ARROW_OUT: Array[Vector2] = [Vector2(0.58, 0.12), Vector2(0.92, 0.12), Vector2(0.92, 0.32), Vector2(1.34, 0),
	Vector2(0.92, -0.32), Vector2(0.92, -0.12), Vector2(0.58, -0.12)]
## Middle of the round marks.
const ROUND_AT := 0.94


# ---------------------------------------------------------------- words

## The side of the screen a port faces, such as "upper left".
static func side(dir: int, rot: int) -> String:
	return SIDE[(dir + rot) & 3]


## "upper left side", "upper left and lower left sides", "" without such ports. `ports` as from Building.ports().
static func where(ports: Array, io: String, rot: int) -> String:
	var parts: Array = []
	for p in ports:
		if p["io"] == io and not parts.has(side(p["dir"], rot)):
			parts.append(side(p["dir"], rot))
	if parts.size() == 4:
		return "all four sides"
	return "" if parts.is_empty() else "%s side%s" % [Words.list(parts), "" if parts.size() == 1 else "s"]


# ---------------------------------------------------------------- what passes through

## For every port of a building the items that belong there: ids, ["any"], or [] when nothing is known yet.
static func goods(b: Building, ports: Array) -> Array:
	var give := {"in": [], "out": []}
	var each := false
	match b.cls():
		"machine":
			each = true
			var r: Dictionary = Defs.recipes.get(b.recipe, {})
			give["in"] = r.get("in", {}).keys()
			give["out"] = r.get("out", {}).keys()
		"miner":
			give["out"] = [_dug(b)] if _dug(b) != "" else []
		"generator":
			give["in"] = b.def["params"].get("fuel", {}).keys()
		"elevator":
			give["in"] = b.wants.keys()
		_:
			var accept: Array = b.def["params"].get("accept", [])
			give["in"] = accept if not accept.is_empty() else ["any"]
			give["out"] = give["in"]
	var out: Array = []
	var used := {}
	for p in ports:
		var mine: Array = []
		for item in give[p["io"]]:
			if item != "any" and World.is_fluid(item) != (p["kind"] == "pipe"):
				continue
			if each and used.has(p["io"] + item):
				continue
			mine.append(item)
			used[p["io"] + item] = true
			if each or mine.size() == 3:
				break
		out.append(mine)
	return out


static func _dug(b: Building) -> String:
	if b.data.get("item", "") != "":
		return b.data["item"]
	for c in b.cells():
		var d: Dictionary = World.deposits.get(c, {})
		if d.get("found", false) and b.def.get("needs_deposit", []).has(d["item"]):
			return d["item"]
	return ""


# ---------------------------------------------------------------- drawing on the map

static func color(io: String) -> Color:
	return IN if io == "in" else OUT


## Turns shape points into world pixels for one port. `shift` moves them away from the machine.
static func place(view: WorldView, port: Dictionary, level: float, shape: Array, shift: float = 0.0) -> PackedVector2Array:
	var from := Vector2(port["cell"])
	var u := Vector2(Iso.DIRS[port["dir"]])
	var v := Vector2(-u.y, u.x)
	var out := PackedVector2Array()
	for p: Vector2 in shape:
		out.append(view.cell_pos(from + u * (p.x + shift) + v * p.y, level))
	return out


static func circle(along: float, r: float, n: int = 20) -> Array:
	var out: Array = []
	for i in n:
		out.append(Vector2(along, 0) + Vector2.from_angle(TAU * i / n) * r)
	return out


## The full-size mark of one port. `beat` runs 0..1 over and over and moves the arrow along; leave it at 0
## to hold still.
static func mark(ci: CanvasItem, view: WorldView, port: Dictionary, level: float, beat: float = 0.0, alpha: float = 1.0) -> void:
	var into: bool = port["io"] == "in"
	var col := Color(color(port["io"]), alpha)
	var dark := Color(DARK, 0.85 * alpha)
	var go := 0.07 * sin(beat * TAU)
	if port["kind"] == "pipe":
		var ring := place(view, port, level, circle(ROUND_AT, 0.4))
		ring.append(ring[0])
		ci.draw_colored_polygon(ring.slice(0, -1), Color(DARK, 0.55 * alpha))
		ci.draw_polyline(ring, dark, 11.0, true)
		ci.draw_polyline(ring, col, 6.0, true)
		var small: Array = (HEAD_IN if into else ARROW_OUT).map(func(p: Vector2) -> Vector2:
			return Vector2(ROUND_AT, 0) + (p - Vector2(0.99 if into else 0.96, 0)) * 0.72)
		_solid(ci, place(view, port, level, small, go * 0.6), col, dark)
		return
	if into:
		var notch := place(view, port, level, NOTCH)
		ci.draw_polyline(notch, dark, 11.0, true)
		ci.draw_polyline(notch, col, 6.0, true)
	_solid(ci, place(view, port, level, HEAD_IN if into else ARROW_OUT, (0.07 if into else 0.0) + go), col, dark)


static func _solid(ci: CanvasItem, pts: PackedVector2Array, col: Color, dark: Color) -> void:
	for edge in Geometry2D.offset_polygon(pts, 3.5, Geometry2D.JOIN_ROUND):
		ci.draw_colored_polygon(edge, dark)
	ci.draw_colored_polygon(pts, col)


## A glow around the cell a port joins, for the port a belt is about to snap to.
static func glow(ci: CanvasItem, view: WorldView, port: Dictionary, level: float) -> void:
	var pulse := 0.5 + 0.5 * sin(view.clock * 6.0)
	var d := Iso.diamond(Vector2(port["to"]), view.rot, level, 2.0 + 10.0 * pulse)
	d.append(d[0])
	d.append(d[1])
	ci.draw_polyline(d, Color(color(port["io"]), 1.0 - 0.6 * pulse), 6.0, true)


## All sides of the selected building, moving, with what belongs there.
static func selected(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var ports := b.ports()
	if ports.is_empty():
		return
	var what := goods(b, ports)
	var beat := fposmod(view.clock * 0.9, 1.0)
	for p in ports:
		mark(ci, view, p, b.level, beat)
	for i in ports.size():
		if not what[i].is_empty():
			var at := place(view, ports[i], b.level, [Vector2(1.84, 0)])[0]
			_tag(ci, at, what[i], color(ports[i]["io"]))


static func _tag(ci: CanvasItem, at: Vector2, items: Array, col: Color) -> void:
	const PX := 34.0
	var any: bool = items == ["any"]
	var half := Vector2(29.0 if any else PX * 0.5 * items.size() + 7.0, 22.0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(DARK, 0.88)
	box.border_color = col
	box.set_border_width_all(3)
	box.set_corner_radius_all(22)
	ci.draw_style_box(box, Rect2(at - half, half * 2.0))
	if any:
		ci.draw_string(ThemeDB.fallback_font, at + Vector2(-half.x, 8), "Any", HORIZONTAL_ALIGNMENT_CENTER, half.x * 2.0, 23, Color.WHITE)
		return
	for i in items.size():
		Art.draw_item(ci, items[i], at + Vector2((i - (items.size() - 1) * 0.5) * PX, 0), 27.0)


# ---------------------------------------------------------------- for the card

## A tiny plan of the footprint as it lies on the screen, with its sides marked.
class Plan extends Control:
	const Sides := preload("res://src/ui/sides.gd")
	var _foot: Vector2
	var _at: Vector2
	var _ports: Array
	var _rot: int

	func _init(b: Building, rot: int, px: Vector2 = Vector2(156, 96)) -> void:
		_foot = Vector2(Iso.footprint(b.size(), b.facing))
		_at = Vector2(b.cell)
		_ports = b.ports()
		_rot = rot
		custom_minimum_size = px
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# Room for the footprint and most of a cell around it.
		var span := _foot.x + _foot.y + 1.7
		var k := minf(size.x / (span * Iso.HALF_W), size.y / (span * Iso.HALF_H))
		var mid := Iso.to_screen(_at + (_foot - Vector2.ONE) * 0.5, _rot)
		var px := func(c: Vector2) -> Vector2: return size * 0.5 + (Iso.to_screen(c, _rot) - mid) * k
		var a := _at - Vector2(0.5, 0.5)
		var block := PackedVector2Array([px.call(a), px.call(a + Vector2(_foot.x, 0)), px.call(a + _foot), px.call(a + Vector2(0, _foot.y))])
		draw_colored_polygon(block, Color("a89f9a"))
		for x in range(1, int(_foot.x)):
			draw_line(px.call(a + Vector2(x, 0)), px.call(a + Vector2(x, _foot.y)), Color("7d7571"), 2.0, true)
		for y in range(1, int(_foot.y)):
			draw_line(px.call(a + Vector2(0, y)), px.call(a + Vector2(_foot.x, y)), Color("7d7571"), 2.0, true)
		for p in _ports:
			var u := Vector2(Iso.DIRS[p["dir"]])
			var v := Vector2(-u.y, u.x)
			var shape: Array = Sides.IN_PLAN if p["io"] == "in" else Sides.OUT_PLAN
			if p["kind"] == "pipe":
				shape = Sides.circle(0.84, 0.3)
			var pts := PackedVector2Array()
			for q: Vector2 in shape:
				pts.append(px.call(Vector2(p["cell"]) + u * q.x + v * q.y))
			draw_colored_polygon(pts, Sides.color(p["io"]))
			if p["kind"] == "pipe" and p["io"] == "in":
				var hole := PackedVector2Array()
				for q: Vector2 in Sides.circle(0.84, 0.14):
					hole.append(px.call(Vector2(p["cell"]) + u * q.x + v * q.y))
				draw_colored_polygon(hole, Sides.DARK)


const IN_PLAN: Array[Vector2] = [Vector2(0.54, 0), Vector2(1.0, 0.36), Vector2(1.4, 0.36), Vector2(0.94, 0), Vector2(1.4, -0.36), Vector2(1.0, -0.36)]
const OUT_PLAN: Array[Vector2] = [Vector2(0.56, 0.16), Vector2(0.8, 0.16), Vector2(0.8, 0.42), Vector2(1.34, 0), Vector2(0.8, -0.42), Vector2(0.8, -0.16), Vector2(0.56, -0.16)]
