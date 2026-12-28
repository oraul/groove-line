extends RefCounted
## Draws cables and junction boxes. A cable is buried: a dark seam in the ground with a thin core, warm where the network
## has power and dull red where it has none.

## Above foundations, below everything that stands on the ground.
const DEPTH := -1300.0
const TRENCH := Color(0.13, 0.08, 0.08, 0.62)
const WARM := Color(1.0, 0.76, 0.34, 0.95)
const COLD := Color(0.62, 0.2, 0.17, 0.95)
const PLAN := Color(0.55, 0.8, 1.0, 0.7)
const GOING := Color(1.0, 0.45, 0.4, 0.8)
const CREAM := Color(0.93, 0.88, 0.76)
const BRASS := Color(0.8, 0.62, 0.3)
const DARK := Color(0.2, 0.17, 0.18)


## `list`: [[Building, [directions it is joined in], has power], ...]. All in a few draws, whatever its length.
static func cables(ci: CanvasItem, view: WorldView, list: Array) -> void:
	var trench := PackedVector2Array()
	var cores := {}
	var knots := {}
	for e in list:
		var b: Building = e[0]
		var col := PLAN if not b.built else GOING if b.remove_marked else WARM if e[2] else COLD
		if not cores.has(col):
			cores[col] = PackedVector2Array()
			knots[col] = PackedVector2Array()
		var mid := view.cell_pos(Vector2(b.cell))
		var dirs: Array = e[1]
		var under := World.object_at(b.cell) != null
		for d in dirs:
			var rim := view.cell_pos(Vector2(b.cell) + Vector2(Iso.DIRS[d]) * 0.52)
			if b.built:
				trench.append(mid)
				trench.append(rim)
			cores[col].append(mid)
			cores[col].append(rim)
		# A loose end shows as a knot, and a bend is rounded off.
		if not under and (dirs.size() < 2 or (int(dirs[0]) - int(dirs[1])) & 1):
			knots[col].append(mid)
			if dirs.size() < 2:
				ci.draw_colored_polygon(Art._ellipse(mid, 13, 6.5), TRENCH)
	if not trench.is_empty():
		ci.draw_multiline(trench, TRENCH, 10.0)
	for col: Color in cores:
		if not cores[col].is_empty():
			ci.draw_multiline(cores[col], col, 3.0)
		for p in knots[col]:
			ci.draw_colored_polygon(Art._ellipse(p, 4.5, 2.6, 10), col)


## A line that is being laid out: `cells` with the thing before the first and after the last, as fractional cells.
static func ghost(ci: CanvasItem, view: WorldView, cells: Array, clock: float) -> void:
	var pts := PackedVector2Array()
	for c: Vector2 in cells:
		pts.append(view.cell_pos(c))
	if pts.size() < 2:
		return
	ci.draw_polyline(pts, Color(TRENCH, 0.85), 12.0, true)
	ci.draw_polyline(pts, WARM, 4.0, true)
	# A spark runs along it.
	var n := pts.size() - 1
	var at := fposmod(clock * 6.0, float(n))
	ci.draw_circle(pts[int(at)].lerp(pts[int(at) + 1], fposmod(at, 1.0)), 7.0, Color(1.0, 0.95, 0.75))


## A low cream box with a brass rim and a lamp on its lid. A switch has a lever as well. `k` scales it (1 on the map).
static func box(ci: CanvasItem, p: Vector2, def: Dictionary, k: float, lit: bool, on: bool, tint: Color = Color.WHITE) -> void:
	var w := 24.0 * k
	var h := w * 0.5
	var up := Vector2(0, -15.0 * k)
	var l := p + Vector2(-w, 0)
	var r := p + Vector2(w, 0)
	var f := p + Vector2(0, h)
	var back := p + Vector2(0, -h)
	var body := CREAM * tint
	var brass := BRASS * tint
	ci.draw_colored_polygon(Art._ellipse(p + Vector2(0, 3) * k, 31 * k, 15 * k), Color(0, 0, 0, 0.25))
	ci.draw_colored_polygon(PackedVector2Array([l, f, f + up, l + up]), body.darkened(0.3))
	ci.draw_colored_polygon(PackedVector2Array([f, r, r + up, f + up]), body.darkened(0.14))
	ci.draw_colored_polygon(PackedVector2Array([l + up, f + up, r + up, back + up]), body)
	ci.draw_polyline(PackedVector2Array([l + up, f + up, r + up, back + up, l + up, f + up]), brass, 2.6 * k, true)
	ci.draw_polyline(PackedVector2Array([l, f, r]), brass.darkened(0.25), 2.6 * k, true)
	ci.draw_line(f, f + up, brass.darkened(0.2), 2.6 * k)
	var lamp := p + up
	var is_switch: bool = def.get("class", "") == "switch"
	if is_switch:
		lamp += Vector2(-9, 0) * k
	ci.draw_circle(lamp, 6.2 * k, DARK)
	if lit and on:
		ci.draw_circle(lamp, 9.0 * k, Color(1.0, 0.8, 0.35, 0.3))
	ci.draw_circle(lamp, 4.4 * k, (Color(1.0, 0.86, 0.42) if lit and on else Color(0.8, 0.26, 0.22)) * tint)
	if is_switch:
		var foot := p + up + Vector2(8, 0) * k
		var tip := foot + (Vector2(6, -15) if on else Vector2(-6, -15)) * k
		ci.draw_circle(foot, 4.0 * k, DARK)
		ci.draw_line(foot, tip, DARK, 4.0 * k)
		ci.draw_circle(tip, 4.6 * k, (Color(0.42, 0.85, 0.48) if on else Color(0.9, 0.35, 0.3)) * tint)


## The picture of a piece of cable in Build.
static func coil(ci: CanvasItem, c: Vector2, w: float, tint: Color) -> void:
	for i in 3:
		var r := w * (0.9 - i * 0.24)
		var ring := Art._ellipse(c + Vector2(0, 4 - i * 4), r, r * 0.5, 28)
		ring.append(ring[0])
		ci.draw_polyline(ring, Color(TRENCH, 1.0) * tint, w * 0.2, true)
		ci.draw_polyline(ring, WARM * tint, w * 0.07, true)
