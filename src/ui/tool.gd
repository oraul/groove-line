extends RefCounted
## The active building tool: what it is, where its outline stands and what confirming does.
## The HUD feeds it touches and shows status() beside its buttons.
##
## Modes: "piece" one building, "route" belts, pipes and track, "area" floors, "remove" one at a time,
## "remove_area" everything in a rectangle, "go" sends an astronaut to the next tapped cell.

const Kit := preload("res://src/ui/kit.gd")
const NONE := Vector2i(-1, -1)
const ROUTE_CLASSES := ["belt", "pipe", "track"]
## The colony cannot go on without these.
const KEEP_CLASSES := ["hub", "elevator"]
const AREA_CAP := 200
const OK := Color(0.45, 0.95, 0.5)
const NO := Color(1.0, 0.4, 0.34)
const MARK := Color("f2a63c")

var hud: Control
var view: WorldView
var mode: String = ""
var def_id: String = ""
var def: Dictionary = {}
var facing: int = 0
var level: int = 0
## Piece mode: minimum corner of the footprint. Other modes: the cell under the outline.
var cell := Vector2i.ZERO
var ok: bool = false
var reason: String = ""
## The two chosen corners or ends.
var from := NONE
var to := NONE
## Route: [{def_id, cell, facing, level}]. Area: cells that fit. Remove area: buildings.
var preview: Array = []
## Area cells that do not fit.
var blocked: Array = []
var astronaut: Object = null
## Each confirm of this session: an Array of Buildings, for undo.
var placed: Array = []
var _centre := Vector2.ZERO
## The outline has not moved since the last confirm, so "already here" is not worth saying.
var _just_placed: bool = false
var _too_big: bool = false
## A drag is moving the second point.
var _dragging_end: bool = false


func start_place(id: String, at: Vector2) -> void:
	def_id = id
	def = Defs.buildings[id]
	level = int(def["params"].get("level", 0))
	facing = 0
	if ROUTE_CLASSES.has(def.get("class", "")):
		mode = "route"
	elif def["height"] == "floor":
		mode = "area"
	else:
		mode = "piece"
	placed.clear()
	_clear_points()
	move_to(at)


func start_remove(area: bool) -> void:
	mode = "remove_area" if area else "remove"
	def_id = ""
	def = {}
	level = 0
	placed.clear()
	_clear_points()


func start_go(a: Object) -> void:
	mode = "go"
	astronaut = a
	def_id = ""
	def = {}
	level = 0
	_clear_points()


func _clear_points() -> void:
	from = NONE
	to = NONE
	preview = []
	blocked = []
	_too_big = false
	_just_placed = false


## Whether a one-finger drag moves an outline; otherwise it moves the camera.
func wants_drag() -> bool:
	return mode != "remove" and mode != "go"


# ---------------------------------------------------------------- input

## Moves the outline so its middle is on a (fractional) cell.
func move_to(at: Vector2) -> void:
	_centre = at
	if mode == "piece":
		var f := Iso.footprint(def["size"], facing)
		var c := Vector2i((at - (Vector2(f) - Vector2.ONE) * 0.5).round())
		if c != cell:
			_just_placed = false
		cell = c
	else:
		cell = Vector2i(at.round())
		if from != NONE and wants_drag() and to != cell and _dragging_end:
			to = cell
	refresh()


func drag(at: Vector2, finished: bool) -> void:
	_dragging_end = from != NONE
	move_to(at)
	_dragging_end = false
	if finished and mode != "piece" and from == NONE:
		from = cell
		refresh()


func tap(c: Vector2i) -> void:
	match mode:
		"piece":
			move_to(Vector2(c))
		"route", "area", "remove_area":
			cell = c
			if from == NONE:
				from = c
			else:
				to = c
			refresh()
		"remove":
			cell = c
			toggle_remove(hud.building_at(c))
		"go":
			var crew := Sim.sys("crew")
			if crew != null and astronaut != null and crew.has_method("send_to"):
				crew.send_to(astronaut, c)
				hud.notify("%s is on the way." % astronaut.get("name"))
			hud.end_tool()


func rotate_piece() -> void:
	if can_rotate():
		facing = (facing + 1) & 3
		_just_placed = false
		move_to(_centre)


func can_rotate() -> bool:
	return mode == "piece" and def.get("rotatable", true)


## The raised level only matters once something can be put there.
func can_change_level() -> bool:
	if mode != "piece" and mode != "route":
		return false
	if level == 1:
		return true
	return not World.of_class("platform", false).is_empty()


func change_level() -> void:
	level = 1 - level
	_just_placed = false
	refresh()


## Recomputes what fits. Cheap enough to call a few times per second.
func refresh() -> void:
	match mode:
		"piece":
			var r := World.can_place(def_id, cell, facing, level)
			ok = r["ok"]
			reason = r["reason"]
		"route":
			preview = []
			if from != NONE and to != NONE:
				preview = _plan(from, to)
				ok = not preview.is_empty()
				reason = "" if ok else "No route there."
			else:
				# A line may start at a building, so anything the player can see will do.
				ok = World.is_seen(cell if from == NONE else from)
				reason = "" if ok else "This is still in the shadow."
		"area":
			_fill_area()
		"remove_area":
			_collect_area()


func _plan(a: Vector2i, b: Vector2i) -> Array:
	var belts := Sim.sys("belts")
	if belts != null and belts.has_method("plan_route"):
		return belts.plan_route(def_id, a, b, level)
	for x_first in [true, false]:
		var path := _corner_path(a, b, x_first)
		var out: Array = []
		for i in path.size():
			var dir := 0
			if path.size() > 1:
				dir = Iso.dir_index(path[i + 1] - path[i] if i < path.size() - 1 else path[i] - path[i - 1])
			if def.get("class", "") == "pipe":
				dir = 0
			if not World.can_place(def_id, path[i], dir, level)["ok"]:
				out = []
				break
			out.append({"def_id": def_id, "cell": path[i], "facing": dir, "level": level})
		if not out.is_empty():
			return out
	return []


func _corner_path(a: Vector2i, b: Vector2i, x_first: bool) -> Array[Vector2i]:
	var out: Array[Vector2i] = [a]
	var c := a
	var corner := Vector2i(b.x, a.y) if x_first else Vector2i(a.x, b.y)
	for goal in [corner, b]:
		while c != goal:
			c += (goal - c).sign()
			out.append(c)
	return out


## The rectangle between the two points, cut back to AREA_CAP cells on its longer side.
func rect() -> Rect2i:
	_too_big = false
	if from == NONE:
		return Rect2i(cell, Vector2i.ONE)
	var end := to if to != NONE else from
	var d := (end - from).abs() + Vector2i.ONE
	while d.x * d.y > AREA_CAP:
		_too_big = true
		if d.x >= d.y:
			d.x -= 1
		else:
			d.y -= 1
	var step := Vector2i(1 if end.x >= from.x else -1, 1 if end.y >= from.y else -1)
	var far := from + (d - Vector2i.ONE) * step
	var lo := Vector2i(mini(from.x, far.x), mini(from.y, far.y))
	return Rect2i(lo, d)


func _fill_area() -> void:
	preview = []
	blocked = []
	reason = ""
	var r := rect()
	var f := Iso.footprint(def["size"], facing)
	for y in range(r.position.y, r.end.y, f.y):
		for x in range(r.position.x, r.end.x, f.x):
			var c := Vector2i(x, y)
			var res := World.can_place(def_id, c, facing, level)
			if res["ok"]:
				preview.append(c)
			else:
				blocked.append(c)
				reason = res["reason"]
	ok = not preview.is_empty()


func _collect_area() -> void:
	preview = []
	var seen := {}
	if from == NONE:
		ok = false
		return
	var r := rect()
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, y)
			for l in 2:
				for b in [World.object_at(c, l), World.floor_at(c, l)]:
					if b != null and not seen.has(b.id) and not KEEP_CLASSES.has(b.cls()):
						seen[b.id] = true
						preview.append(b)
	ok = to != NONE and not preview.is_empty()


# ---------------------------------------------------------------- doing it

func can_confirm() -> bool:
	match mode:
		"piece": return ok and not _just_placed
		"route": return ok and to != NONE
		"area": return ok and from != NONE
		"remove_area": return ok
	return false


## Carries out what is previewed. Returns how many pieces were placed or marked.
func confirm() -> int:
	refresh()
	if not can_confirm():
		return 0
	var made: Array = []
	match mode:
		"piece":
			made.append(World.place(def_id, cell, facing, level))
		"route":
			for p in preview:
				made.append(World.place(p["def_id"], p["cell"], int(p["facing"]), int(p["level"])))
		"area":
			for c in preview:
				made.append(World.place(def_id, c, facing, level))
		"remove_area":
			return _remove_all()
	made = made.filter(func(b: Variant) -> bool: return b != null)
	if not made.is_empty():
		placed.append(made)
	_clear_points()
	_just_placed = mode == "piece"
	refresh()
	return made.size()


func _remove_all() -> int:
	var n := 0
	var kept := 0
	# What stands on a floor has to go before the floor.
	preview.sort_custom(func(x: Building, y: Building) -> bool: return x.def["height"] != "floor" and y.def["height"] == "floor")
	for b in preview:
		if b.remove_marked or not World.buildings.has(b.id):
			continue
		if World.can_remove(b)["ok"]:
			World.mark_remove(b)
			n += 1
		else:
			kept += 1
	_clear_points()
	if kept > 0:
		hud.notify("Floors stay until what stands on them is gone.")
	return n


## Marks a building for removal, or takes the mark off again.
func toggle_remove(b: Building) -> void:
	if b == null:
		reason = "Nothing to remove here."
		return
	reason = remove_or_keep(b)


## Returns a message for the player: why it cannot go, or what will happen.
static func remove_or_keep(b: Building) -> String:
	if b.remove_marked:
		b.remove_marked = false
		World.building_changed.emit(b)
		return "%s stays." % b.def["name"]
	if KEEP_CLASSES.has(b.cls()):
		return "The colony needs this one."
	var r := World.can_remove(b)
	if not r["ok"]:
		return r["reason"]
	var planned := not b.built
	World.mark_remove(b)
	return "%s cancelled." % b.def["name"] if planned else "%s will be taken down." % b.def["name"]


func can_undo() -> bool:
	for group in placed:
		for b in group:
			if not b.built and World.buildings.has(b.id):
				return true
	return false


## Takes back the last confirm, as far as it is still a blueprint.
func undo() -> int:
	while not placed.is_empty():
		var n := 0
		for b in placed.pop_back():
			if not b.built and World.buildings.has(b.id):
				World.remove(b, true)
				n += 1
		if n > 0:
			_just_placed = false
			refresh()
			return n
	return 0


## Steps back: clears the chosen points first. Returns false when there was nothing to clear.
func step_back() -> bool:
	if from == NONE:
		return false
	_clear_points()
	refresh()
	return true


## How many pieces the current preview would place.
func count() -> int:
	match mode:
		"piece": return 1
		"route": return maxi(1, preview.size())
		"area": return maxi(1, preview.size())
	return 0


## What to tell the player: [text, "ok" | "bad" | "info"].
func status() -> Array:
	match mode:
		"piece":
			if _just_placed:
				return ["Placed. Drag to the next spot.", "ok"]
			return ["It fits here.", "ok"] if ok else [reason, "bad"]
		"route":
			if from == NONE:
				return ["Tap where it starts.", "info"]
			if to == NONE:
				return ["Tap where it ends.", "info"] if ok else [reason, "bad"]
			return [Kit.count(preview.size(), "piece") + ". Confirm to build.", "ok"] if ok else [reason, "bad"]
		"area":
			if from == NONE:
				return ["Tap the first corner.", "info"]
			if to == NONE:
				return ["Tap the opposite corner.", "info"]
			if not ok:
				return [reason, "bad"]
			var t := Kit.count(preview.size(), "tile") + "."
			if _too_big:
				t += " That is the most at once."
			elif not blocked.is_empty():
				t += " %d will be skipped." % blocked.size()
			return [t, "ok"]
		"remove":
			return [reason, "info"] if reason != "" else ["Tap a building to remove it.", "info"]
		"remove_area":
			if from == NONE:
				return ["Tap the first corner.", "info"]
			if to == NONE:
				return ["Tap the opposite corner.", "info"]
			return ["Remove %s?" % Kit.count(preview.size(), "piece"), "bad"] if ok else ["Nothing to remove here.", "info"]
		"go":
			return ["Tap where %s should go." % (astronaut.get("name") if astronaut != null else "the astronaut"), "info"]
	return ["", "info"]


# ---------------------------------------------------------------- drawing (world space)

func paint(ci: CanvasItem) -> void:
	if not wants_drag():
		return
	var c := Vector2(cell)
	if mode == "piece":
		c = Iso.centre(cell, def["size"], facing)
	elif to != NONE:
		c = Vector2(to)
	paint_grid(ci, c)
	match mode:
		"piece":
			_paint_piece(ci)
		"route":
			_paint_route(ci)
		"area":
			for p in preview:
				_paint_cell(ci, p, OK, facing)
			for p in blocked:
				_paint_cell(ci, p, NO, facing)
			_paint_rect(ci, rect(), OK if ok else NO)
		"remove_area":
			for b in preview:
				for p in b.cells():
					_diamond(ci, Vector2(p), b.level, NO, 0.4)
			_paint_rect(ci, rect(), NO)


## A faint ground grid that fades out around the outline.
func paint_grid(ci: CanvasItem, around: Vector2) -> void:
	const R := 6
	var mid := Vector2i(around.round())
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(-R, R + 2):
		for j in range(-R, R + 1):
			for flip in 2:
				var a := Vector2(i, j) if flip == 0 else Vector2(j, i)
				var b := a + (Vector2(0, 1) if flip == 0 else Vector2(1, 0))
				var far := ((a + b) * 0.5 - Vector2(0.5, 0.5)).length() / float(R)
				if far >= 1.0:
					continue
				pts.append(view.cell_pos(Vector2(mid) + a - Vector2(0.5, 0.5), level))
				pts.append(view.cell_pos(Vector2(mid) + b - Vector2(0.5, 0.5), level))
				cols.append(Color(1, 1, 1, 0.3 * (1.0 - far)))
	ci.draw_multiline_colors(pts, cols, 1.5 / view.zoom)


func _diamond(ci: CanvasItem, c: Vector2, lvl: int, col: Color, alpha: float) -> void:
	ci.draw_colored_polygon(Iso.diamond(c, view.rot, lvl, -3.0), Color(col, alpha))


func _paint_rect(ci: CanvasItem, r: Rect2i, col: Color) -> void:
	outline(ci, view, Vector2(r.position), Vector2(r.size), level, col)


## Outline around a block of cells.
static func outline(ci: CanvasItem, v: WorldView, origin: Vector2, extent: Vector2, lvl: int, col: Color, px: float = 4.0) -> void:
	var a := origin - Vector2(0.5, 0.5)
	var pts := PackedVector2Array([v.cell_pos(a, lvl), v.cell_pos(a + Vector2(extent.x, 0), lvl), v.cell_pos(a + extent, lvl), v.cell_pos(a + Vector2(0, extent.y), lvl)])
	pts.append(pts[0])
	pts.append(pts[1])
	ci.draw_polyline(pts, col, px / v.zoom, true)


func _paint_cell(ci: CanvasItem, c: Vector2i, col: Color, f: int) -> void:
	for p in Iso.cells(c, def["size"], f):
		_diamond(ci, Vector2(p), level, col, 0.34)


func _paint_piece(ci: CanvasItem) -> void:
	var good := ok or _just_placed
	var col := OK if good else NO
	for p in Iso.cells(cell, def["size"], facing):
		_diamond(ci, Vector2(p), level, col, 0.36)
	outline(ci, view, Vector2(cell), Vector2(Iso.footprint(def["size"], facing)), level, col, 3.0)
	if not _just_placed:
		_paint_body(ci, Color(0.72, 1.0, 0.75, 0.85) if good else Color(1.0, 0.5, 0.45, 0.8))
	var ghost := Building.new()
	ghost.def = def
	ghost.cell = cell
	ghost.facing = facing
	for p in ghost.ports():
		var tint := Color("7cc0f0") if p["kind"] == "pipe" else MARK
		var dir := Vector2(Iso.DIRS[p["dir"]])
		var at := Vector2(p["cell"]) + dir * 0.86
		_arrow(ci, at, dir if p["io"] == "out" else -dir, tint, 0.3)
	if ghost.ports().is_empty() and def.get("rotatable", true):
		var dir := Vector2(Iso.DIRS[facing])
		var reach := Vector2(Iso.footprint(def["size"], facing)) * 0.5
		_arrow(ci, Iso.centre(cell, def["size"], facing) + dir * (absf(dir.dot(reach)) + 0.3), dir, Color(1, 1, 1, 0.8), 0.22)


func _paint_body(ci: CanvasItem, tint: Color) -> void:
	var c := Iso.centre(cell, def["size"], facing)
	var base: String = def.get("sprite", "")
	if base != "" and Art.has(base):
		Art.draw_sprite(ci, base, facing + int(def.get("sprite_turn", 0)), view.rot, view.cell_pos(c, level), tint, float(def.get("sprite_scale", 1.0)))
		return
	# No picture of its own: a plain block of the right size.
	var h := 46.0 if def["height"] == "tall" else 12.0
	var half := Vector2(Iso.footprint(def["size"], facing)) * 0.5 - Vector2(0.12, 0.12)
	var px: Array[Vector2] = []
	for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		px.append(view.cell_pos(c + k * half, level))
	# Start from the farthest corner so the front faces are drawn last.
	var top := 0
	for i in 4:
		if px[i].y < px[top].y:
			top = i
	var q: Array[Vector2] = []
	for i in 4:
		q.append(px[(top + i) & 3])
	var up := Vector2(0, -h)
	var body := Color(tint.r * 0.72, tint.g * 0.76, tint.b * 0.8, tint.a)
	ci.draw_colored_polygon(PackedVector2Array([q[3], q[2], q[2] + up, q[3] + up]), body.darkened(0.25))
	ci.draw_colored_polygon(PackedVector2Array([q[2], q[1], q[1] + up, q[2] + up]), body.darkened(0.42))
	ci.draw_colored_polygon(PackedVector2Array([q[0] + up, q[1] + up, q[2] + up, q[3] + up]), body)


func _paint_route(ci: CanvasItem) -> void:
	if preview.is_empty():
		for p in [from, to]:
			if p != NONE:
				_diamond(ci, Vector2(p), level, OK if ok else NO, 0.45)
				outline(ci, view, Vector2(p), Vector2.ONE, level, OK if ok else NO, 3.0)
		if from == NONE:
			outline(ci, view, Vector2(cell), Vector2.ONE, level, OK if ok else NO, 3.0)
		return
	for p in preview:
		var lvl := int(p["level"])
		_diamond(ci, Vector2(p["cell"]), lvl, OK, 0.42)
	for p in preview:
		if Defs.buildings.get(p["def_id"], {}).get("class", "") == "pipe":
			ci.draw_circle(view.cell_pos(Vector2(p["cell"]), int(p["level"])), 9.0, Color("7cc0f0"))
		else:
			_arrow(ci, Vector2(p["cell"]), Vector2(Iso.DIRS[int(p["facing"]) & 3]), Color.WHITE, 0.3, int(p["level"]))
	var ends := [[from, MARK], [to, OK]]
	for e in ends:
		outline(ci, view, Vector2(e[0]), Vector2.ONE, level, e[1], 3.0)


## A flat arrowhead on the ground, `half` cells long each way.
func _arrow(ci: CanvasItem, at: Vector2, dir: Vector2, col: Color, half: float, lvl: int = -1) -> void:
	var l := float(level if lvl < 0 else lvl)
	var side := Vector2(-dir.y, dir.x) * half * 0.85
	var tri := PackedVector2Array([view.cell_pos(at + dir * half, l), view.cell_pos(at - dir * half * 0.6 + side, l), view.cell_pos(at - dir * half * 0.6 - side, l)])
	ci.draw_colored_polygon(tri, col)
	tri.append(tri[0])
	ci.draw_polyline(tri, Color(0, 0, 0, 0.45), 1.5 / view.zoom, true)
