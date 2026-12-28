extends RefCounted
## The active building tool: what it is, where its outline stands and what confirming does.
## The HUD feeds it touches and shows status() beside its buttons.
##
## Modes: "piece" one building, "route" belts, pipes, track and cables, "area" floors, "remove" one at a time,
## "remove_area" everything in a rectangle, "go" sends an astronaut to the next tapped cell.

const Kit := preload("res://src/ui/kit.gd")
const Sides := preload("res://src/ui/sides.gd")
const Words := preload("res://src/systems/production/words.gd")
const Swap := preload("res://src/systems/logistics/swap.gd")
const NONE := Vector2i(-1, -1)
const Grid := preload("res://src/systems/power/grid.gd")
const CablePainter := preload("res://src/systems/power/painter.gd")
const ROUTE_CLASSES := ["belt", "pipe", "track", "cable"]
## The colony cannot go on without these.
const KEEP_CLASSES := ["hub", "elevator", "pile"]
const AREA_CAP := 200
## A line end this close to the cell of a free port, in cells, snaps to it.
const SNAP := 1.5
## How far from the middle of the screen a new outline looks for a place where it fits, in cells.
const LOOK := 12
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
## Route: the ports the two chosen ends snap to, as from Building.ports() with "b" added, or {}. While no
## start is chosen, start_port belongs to the cell under the finger.
var start_port: Dictionary = {}
var end_port: Dictionary = {}
## Cable: the piece of another cable it ends on, which becomes a junction box when the line is laid, or NONE.
var split := NONE
## Pieces that stay in place but become something better or a splitter: [[definition id, Building], ...].
var swaps: Array = []
## The player has put the outline somewhere: from then on a tap on it confirms.
var touched: bool = false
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
	touched = false
	_clear_points()
	move_to(at)
	if mode == "piece" and not ok:
		_settle()


## Moves the first outline to the nearest place where it fits, so it does not start with an error.
func _settle() -> void:
	var best := NONE
	var near := 1 << 30
	for y in range(-LOOK, LOOK + 1):
		for x in range(-LOOK, LOOK + 1):
			var far := x * x + y * y
			if far < near and World.can_place(def_id, cell + Vector2i(x, y), facing, level)["ok"]:
				near = far
				best = cell + Vector2i(x, y)
	if best != NONE:
		move_to(Iso.centre(best, def["size"], facing))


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
	split = NONE
	swaps = []
	blocked = []
	start_port = {}
	end_port = {}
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


## Whether a tap on this cell means "yes, there": the outline or the end of the line is already on it.
func confirms(c: Vector2i) -> bool:
	if not touched or def_id == "" or not can_confirm():
		return false
	match mode:
		"piece": return Iso.cells(cell, def["size"], facing).has(c)
		"route":
			var b := thing_on(to)
			return c == to or (b != null and thing_on(c) == b)
		"area": return c == to
	return false


func drag(at: Vector2, finished: bool) -> void:
	touched = true
	_dragging_end = from != NONE
	move_to(at)
	_dragging_end = false
	if finished and mode != "piece" and from == NONE:
		from = cell
		refresh()


func tap(c: Vector2i) -> void:
	touched = true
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
			toggle_remove(hud.building_at(c), c)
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
	if mode != "piece" and mode != "route" or is_cable():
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
			swaps = []
			var old := World.object_at(cell, level)
			if Swap.BOXES.has(def.get("class", "")) and (old == null or World.goes_over(old.def)) and level == 0 and World.buried_at(cell) != null:
				old = World.buried_at(cell)
			if not ok and old != null and old.cell == cell:
				_try_swap([[def_id, old]])
		"route":
			preview = []
			split = NONE
			swaps = []
			_snap_ends()
			if from != NONE and to != NONE:
				if _plan_swap():
					return
				# From one taken side to another: say so, rather than offer the line the wrong way round.
				var a := World.object_at(from, level)
				var z := World.object_at(to, level)
				if is_reversed() and a != null and z != null and _side_taken(a, "out") and _side_taken(z, "in"):
					start_port = {}
					end_port = {}
				elif not _joined():
					_plan_route()
				ok = not preview.is_empty()
				reason = "" if ok else _why_no_route()
			else:
				# A line may start at a building, so anything the player can see will do.
				var first := cell if from == NONE else from
				ok = World.is_seen(first)
				reason = "" if ok else "This is still in the shadow."
				if ok and is_cable():
					reason = _no_cable_at(first)
					ok = reason == ""
		"area":
			_fill_area()
		"remove_area":
			_collect_area()


# ---------------------------------------------------------------- better pieces in the place of others

## Takes over the swaps of a list that are possible; `ok` and `reason` say how it stands.
func _try_swap(list: Array) -> bool:
	var why := ""
	for s in list:
		var r := Swap.check(s[0], s[1])
		if r["ok"]:
			swaps.append(s)
		elif r["reason"] != "":
			why = r["reason"]
	if swaps.is_empty():
		if why != "":
			reason = why
		return false
	reason = Swap.short_of(swaps)
	ok = reason == ""
	return true


## Both ends on one line of belts: the better belt in hand takes the place of every piece between them.
func _plan_swap() -> bool:
	var belts := Sim.sys("belts")
	var a := World.object_at(from, level)
	var z := World.object_at(to, level)
	if def["class"] != "belt" or a == null or z == null or belts == null or not belts.has_method("line_between"):
		return false
	if not start_port.is_empty() and not end_port.is_empty():
		return false
	var line: Array = belts.line_between(a, z)
	if line.is_empty():
		line = belts.line_between(z, a)
	if not _try_swap(line.map(func(b: Building) -> Array: return [def_id, b])):
		return false
	for s in swaps:
		preview.append({"def_id": def_id, "cell": s[1].cell, "facing": s[1].facing, "level": s[1].level})
	return true


## What the pieces in the outline cost: {item: n}.
func price() -> Dictionary:
	var out := {}
	if not swaps.is_empty():
		var diff := Swap.price(swaps)
		for k in diff:
			if int(diff[k]) > 0:
				out[k] = diff[k]
		return out
	for k in def["cost"]:
		out[k] = int(def["cost"][k]) * count()
	if split != NONE:
		var box: Dictionary = Defs.buildings[_box_id()]["cost"]
		for k in box:
			out[k] = int(out.get(k, 0)) + int(box[k])
	return out


# ---------------------------------------------------------------- lines between ports

## Finds the ports the two ends belong to. An end on a machine takes the port of the right kind nearest to
## the finger; an end on open ground takes a port close by.
func _snap_ends() -> void:
	start_port = {}
	end_port = {}
	var a := cell if from == NONE else from
	start_port = _snap(a, "", null, to)
	if to != NONE:
		var want: String = "in" if start_port.is_empty() else _other(start_port["io"])
		end_port = _snap(to, want, start_port.get("b"), a)
		if end_port.is_empty() and start_port.is_empty():
			end_port = _snap(to, "out", null, a)


static func _other(io: String) -> String:
	return "in" if io == "out" else "out"


## The free port an end at `at` snaps to, or {}. io "" takes either side and prefers outputs. `far` is the
## other end: of ports equally near the finger the one closer to it wins.
func _snap(at: Vector2i, io: String, not_on: Building, far: Vector2i) -> Dictionary:
	var kind: String = def.get("class", "")
	if kind != "belt" and kind != "pipe":
		return {}
	var here := World.object_at(at, level)
	var near := {}
	if here != null:
		# A line may also join a belt or pipe that is there; the route planner sees to that.
		near[here] = true
	else:
		for y in range(-2, 3):
			for x in range(-2, 3):
				var b := World.object_at(at + Vector2i(x, y), level)
				if b != null:
					near[b] = true
	var best := {}
	var best_score := INF
	for b: Building in near:
		if b == not_on:
			continue
		for p in b.ports():
			if p["kind"] != kind or (io != "" and p["io"] != io):
				continue
			var d := Vector2(p["to"] - at).length()
			if here == null and d > SNAP:
				continue
			var score := d + (0.0 if far == NONE else Vector2(p["to"] - far).length() * 0.001)
			if io == "" and p["io"] == "in":
				# On the machine itself an output always comes first.
				score += 100.0 if here != null else 0.1
			if score < best_score and World.can_place(def_id, p["to"], 0, level)["ok"]:
				best_score = score
				best = p
				best["b"] = b
	return best


## Whether every port of one side of a building already has its belt or pipe.
func _side_taken(b: Building, io: String) -> bool:
	if b == null:
		return false
	var mine := b.ports().filter(func(p: Dictionary) -> bool: return p["io"] == io and p["kind"] == def["class"])
	return not mine.is_empty() and mine.all(func(p: Dictionary) -> bool:
		var there := World.object_at(p["to"], b.level)
		return there != null and there.def["height"] == "low")


## Whether pipes join the two ends already.
func _joined() -> bool:
	var pipes := Sim.sys("pipes")
	var a := World.object_at(from, level)
	var z := World.object_at(to, level)
	if def["class"] != "pipe" or pipes == null or a == null or z == null:
		return false
	var there: Array = pipes.network_at(z, "in" if not is_reversed() else "out")
	return not there.is_empty() and pipes.network_at(a, "out" if not is_reversed() else "in").any(func(p: Building) -> bool: return there.has(p))


## What a line can start from or end at on a cell: for a cable whatever takes power, or an end of another cable.
func thing_on(c: Vector2i) -> Building:
	if not is_cable():
		return World.object_at(c, level)
	var b := Grid.thing_at(c)
	return b if b != null else Grid.cable_at(c)


func is_cable() -> bool:
	return def.get("class", "") == "cable"


## The junction box that is put into a cable where another one ends on it, "" while there is none.
static func _box_id() -> String:
	for id in World.unlocked_buildings:
		var d: Dictionary = Defs.buildings.get(id, {})
		if d.get("class", "") == "pole" and not d.get("retired", false):
			return id
	return ""


## Whether a line can end on a cell by splitting the cable that is there.
func _can_split(c: Vector2i) -> bool:
	var b := thing_on(c)
	return b != null and Grid.is_cable(b) and not Grid.is_open(b) and _box_id() != "" and Swap.check(_box_id(), b)["ok"]


## Why no cable can start or end on a cell, or "".
func _no_cable_at(c: Vector2i) -> String:
	var b := thing_on(c)
	if b == null:
		return World.can_place(def_id, c, 0, 0)["reason"]
	if c == to and to != from and Grid.is_cable(b) and not Grid.is_open(b) and _box_id() != "":
		return Swap.check(_box_id(), b)["reason"]
	return "Cables cannot branch. Put a junction box here." if Grid.is_cable(b) and not Grid.is_open(b) else ""


func _why_no_cable() -> String:
	for c in [from, to]:
		var why := _no_cable_at(c)
		if why != "":
			return why
	if thing_on(from) != null and thing_on(from) == thing_on(to):
		return "Both ends are at the same place."
	for c in [from, to]:
		var b := thing_on(c)
		if b != null and not Grid.has_room(b):
			return "Every side of the %s is taken. Put a junction box in one of its cables." % Words.lower_first(b.def["name"])
	return "No way there. Cables cannot cross each other or run under machines."


## Why no line can be laid between the two ends.
func _why_no_route() -> String:
	if is_cable():
		return _why_no_cable()
	var a := World.object_at(from, level)
	var z := World.object_at(to, level)
	if is_reversed():
		var t := a
		a = z
		z = t
	var line := Words.lower_first(def["name"].get_slice(" ", 0))
	if _joined():
		return "These two are already joined."
	if def["class"] == "belt":
		for e in [[a, "out", "Start from the end of its %s."], [z, "in", "End on its %s to join it."]]:
			if _side_taken(e[0], e[1]):
				return "That side of the %s is already connected. %s" % [Words.lower_first(e[0].def["name"]), e[2] % line]
	return "No route there."


## Goods run from an output to an input, whichever end was chosen first.
func is_reversed() -> bool:
	return start_port.get("io", "") == "in" or end_port.get("io", "") == "out"


func _plan_route() -> void:
	if is_cable():
		preview = [] if thing_on(from) != null and thing_on(from) == thing_on(to) or _no_cable_at(from) != "" or _no_cable_at(to) != "" else _plan(from, to)
		split = to if not preview.is_empty() and _can_split(to) else NONE
		return
	var a := [from, start_port]
	var b := [to, end_port]
	if is_reversed():
		a = [to, end_port]
		b = [from, start_port]
	var p: Dictionary = a[1]
	var q: Dictionary = b[1]
	preview = _plan(a[0] if p.is_empty() else p["to"], b[0] if q.is_empty() else q["to"],
		-1 if p.is_empty() else int(p["dir"]), -1 if q.is_empty() else (int(q["dir"]) + 2) & 3)
	if not preview.is_empty() or (p.is_empty() and q.is_empty()):
		return
	# That port cannot be reached; another one of the same machine may do.
	preview = _plan(a[0] if p.is_empty() else p["b"].cell, b[0] if q.is_empty() else q["b"].cell)
	if preview.is_empty():
		return
	if not p.is_empty():
		_use_port(p, preview[0]["cell"])
	if not q.is_empty():
		_use_port(q, preview[-1]["cell"])


## Changes a snapped port to the one of the same building that joins `at`.
func _use_port(port: Dictionary, at: Vector2i) -> void:
	for p in port["b"].ports():
		if p["to"] == at and p["io"] == port["io"] and p["kind"] == port["kind"]:
			port.merge(p, true)


## `a_dir` and `b_dir`: the way goods enter the first piece and leave the last one, -1 for any.
func _plan(a: Vector2i, b: Vector2i, a_dir: int = -1, b_dir: int = -1) -> Array:
	var belts := Sim.sys("belts")
	if belts != null and belts.has_method("plan_route"):
		return belts.plan_route(def_id, a, b, level, a_dir, b_dir)
	for x_first in [true, false]:
		var path := _corner_path(a, b, x_first)
		var out: Array = []
		for i in path.size():
			var dir := maxi(a_dir, 0)
			if path.size() > 1:
				dir = Iso.dir_index(path[i + 1] - path[i] if i < path.size() - 1 else path[i] - path[i - 1])
			if i == path.size() - 1 and b_dir >= 0:
				dir = b_dir
			if def.get("class", "") == "pipe":
				dir = 0
			if not World.can_place(def_id, path[i], dir, level)["ok"]:
				out = []
				break
			out.append({"def_id": def_id, "cell": path[i], "facing": dir, "level": level})
		if not out.is_empty():
			return out
	return []


## "Belt runs from the smelter to the crate.", or "" when neither end is at a port.
func _route_text() -> String:
	if is_cable():
		var both := [_end_name(from), _end_name(to)]
		if both[0] != "" and both[1] != "":
			return "Cable from %s to %s." % both
		return "" if both[0] + both[1] == "" else "Cable at %s." % (both[0] + both[1])
	var ends := [start_port, end_port]
	if is_reversed():
		ends.reverse()
	var names := ends.map(func(p: Dictionary) -> String:
		return "" if p.is_empty() else "the " + Words.lower_first(p["b"].def["name"]))
	if names[0] != "" and names[1] != "":
		return "%s runs from %s to %s." % [def["name"], names[0], names[1]]
	if names[0] != "":
		return "%s starts at %s." % [def["name"], names[0]]
	return "%s ends at %s." % [def["name"], names[1]] if names[1] != "" else ""


## "the smelter", or "" where a cable ends in open ground.
func _end_name(c: Vector2i) -> String:
	var b := thing_on(c)
	return "" if b == null else "a new junction box" if c == split else "the end of the other cable" if Grid.is_cable(b) else "the " + Words.lower_first(b.def["name"])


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
				for b in [World.object_at(c, l), World.floor_at(c, l)] + ([World.buried_at(c)] if l == 0 else []):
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
		"piece" when swaps.is_empty():
			made.append(World.place(def_id, cell, facing, level))
		"piece":
			return _swap_all()
		"route":
			if not swaps.is_empty():
				return _swap_all()
			if is_cable():
				if split != NONE:
					made.append(Grid.put_box(split, _box_id()))
				made.append_array(Grid.lay(preview))
			else:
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


func _swap_all() -> int:
	var n := Swap.apply(swaps).size()
	_clear_points()
	_just_placed = mode == "piece"
	refresh()
	return n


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
## Where a cable lies under a belt or floor on cell `c` the first tap means what is on top, the next one the cable.
func toggle_remove(b: Building, c: Vector2i = NONE) -> void:
	if b == null:
		reason = "Nothing to remove here."
		return
	var below := World.buried_at(c) if c != NONE else null
	if below != null and below != b:
		if below.remove_marked:
			reason = remove_or_keep(below)
			return
		if b.remove_marked:
			reason = remove_or_keep(b) + " " + remove_or_keep(below)
			return
	var there := World.buildings.has(b.id)
	reason = remove_or_keep(b)
	if below != null and below != b and there and b.remove_marked:
		reason += " Tap again for the cable below it."


## Returns a message for the player: why it cannot go, or what will happen.
static func remove_or_keep(b: Building) -> String:
	if b.remove_marked:
		b.remove_marked = false
		World.building_changed.emit(b)
		return "%s stays." % b.def["name"]
	if KEEP_CLASSES.has(b.cls()):
		return "The colony needs this one." if b.cls() != "pile" else "The crew clears these when storage has room."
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
			if ok and not swaps.is_empty():
				return ["It takes the place of the %s, at once." % Words.lower_first(swaps[0][1].def["name"]), "ok"]
			return ["It fits here.", "ok"] if ok else [reason, "bad"]
		"route":
			if from == NONE:
				return ["Tap where it starts." if not is_cable() else "Tap a power plant, a junction box or a machine.", "info"]
			if to == NONE:
				if not ok:
					return [reason, "bad"]
				if is_cable():
					return [("Tap where the cable ends." if _end_name(from) == "" else "From %s. Tap where the cable ends." % _end_name(from)), "info"]
				if start_port.is_empty():
					var b := World.object_at(from, level)
					if def["class"] == "pipe" and b != null and (_side_taken(b, "out") or _side_taken(b, "in")):
						return ["From the pipes of the %s. Tap where it ends." % Words.lower_first(b.def["name"]), "info"]
					return ["Tap where it ends.", "info"]
				var at := Words.lower_first(start_port["b"].def["name"])
				return ["From the %s. Tap where it ends." % at if start_port["io"] == "out" else "Into the %s. Tap where it comes from." % at, "info"]
			if not ok:
				return [reason, "bad"]
			if not swaps.is_empty():
				return ["It takes the place of %s. Confirm to swap." % Kit.count(swaps.size(), "piece"), "ok"]
			return [(_route_text() + " " + Kit.count(preview.size(), "piece") + ". Confirm to build.").strip_edges(), "ok"]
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
	var way := facing if swaps.is_empty() else Swap.facing(def_id, swaps[0][1])
	for p in Iso.cells(cell, def["size"], way):
		_diamond(ci, Vector2(p), level, col, 0.36)
	outline(ci, view, Vector2(cell), Vector2(Iso.footprint(def["size"], way)), level, col, 3.0)
	if not _just_placed:
		_paint_body(ci, Color(0.72, 1.0, 0.75, 0.85) if good else Color(1.0, 0.5, 0.45, 0.8), way)
	var ghost := Building.new()
	ghost.def = def
	ghost.cell = cell
	ghost.facing = way
	for p in ghost.ports():
		Sides.mark(ci, view, p, level)
	if ghost.ports().is_empty() and def.get("rotatable", true):
		var dir := Vector2(Iso.DIRS[way])
		var reach := Vector2(Iso.footprint(def["size"], way)) * 0.5
		_arrow(ci, Iso.centre(cell, def["size"], way) + dir * (absf(dir.dot(reach)) + 0.3), dir, Color(1, 1, 1, 0.8), 0.22)


func _paint_body(ci: CanvasItem, tint: Color, way: int) -> void:
	var c := Iso.centre(cell, def["size"], way)
	var base: String = def.get("sprite", "")
	if base != "" and Art.has(base):
		Art.draw_sprite(ci, base, way + int(def.get("sprite_turn", 0)), view.rot, view.cell_pos(c, level), tint, float(def.get("sprite_scale", 1.0)))
		return
	if Swap.BOXES.has(def.get("class", "")):
		CablePainter.box(ci, view.cell_pos(c, level), def, 1.0, true, true, tint)
		return
	# No picture of its own: a plain block of the right size.
	var h := 46.0 if def["height"] == "tall" else 12.0
	var half := Vector2(Iso.footprint(def["size"], way)) * 0.5 - Vector2(0.12, 0.12)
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
		var good := OK if ok else NO
		for e in [[from, start_port], [to, end_port]]:
			if e[0] != NONE:
				var at: Vector2i = e[0] if e[1].is_empty() else e[1]["to"]
				_diamond(ci, Vector2(at), level, good, 0.45)
				outline(ci, view, Vector2(at), Vector2.ONE, level, good, 3.0)
		if from == NONE:
			outline(ci, view, Vector2(cell), Vector2.ONE, level, good, 3.0)
		_paint_ports(ci)
		return
	for p in preview:
		var lvl := int(p["level"])
		_diamond(ci, Vector2(p["cell"]), lvl, OK, 0.42)
	if is_cable():
		_paint_cable(ci)
		return
	_paint_ports(ci)
	outline(ci, view, Vector2(preview[0]["cell"]), Vector2.ONE, level, Sides.OUT, 3.0)
	if preview.size() > 1:
		outline(ci, view, Vector2(preview[-1]["cell"]), Vector2.ONE, level, Sides.IN, 3.0)
	var piped: bool = def.get("class", "") == "pipe"
	# Fluids find their own way; between two ports the way is known.
	var known := not piped or not start_port.is_empty() or not end_port.is_empty()
	for i in preview.size():
		var p: Dictionary = preview[i]
		var at := Vector2(p["cell"])
		var dir := Vector2(Iso.DIRS[int(p["facing"]) & 3])
		if piped:
			ci.draw_circle(view.cell_pos(at, int(p["level"])), 15.0, Color("2f5f86"))
			if not known:
				ci.draw_circle(view.cell_pos(at, int(p["level"])), 9.0, Sides.IN)
				continue
			dir = _way(i)
		# A wave of light runs along the line the way goods will go.
		var wave := 0.5 + 0.5 * cos(view.clock * 7.0 - i * 1.1)
		_arrow(ci, at, dir, Color(1, 1, 1).lerp(Color("ffd98a"), 1.0 - wave), 0.24 + 0.07 * wave, int(p["level"]))


## The cable as it will lie, from edge to edge of what it joins, with those outlined.
func _paint_cable(ci: CanvasItem) -> void:
	var line: Array = preview.map(func(p: Dictionary) -> Vector2: return Vector2(p["cell"]))
	var last: Dictionary = preview[-1]
	if thing_on(to) != null:
		line.append(line[-1] + Vector2(Iso.DIRS[int(last["facing"]) & 3]) * 0.6)
	if int(preview[0].get("tie", -1)) >= 0:
		line.push_front(line[0] + Vector2(Iso.DIRS[int(preview[0]["tie"])]) * 0.6)
	CablePainter.ghost(ci, view, line, view.clock)
	if split != NONE:
		_diamond(ci, Vector2(split), 0, OK, 0.42)
		CablePainter.box(ci, view.cell_pos(Vector2(split)), Defs.buildings[_box_id()], 1.0, true, true, Color(0.72, 1.0, 0.75, 0.9))
	for c in [from, to]:
		var b := thing_on(c)
		if b != null:
			outline(ci, view, Vector2(b.cell), Vector2(Iso.footprint(b.size(), b.facing)), b.level, OK, 3.0)


## The way through piece `i` of a line of pipes.
func _way(i: int) -> Vector2:
	if i + 1 < preview.size():
		return Vector2(preview[i + 1]["cell"] - preview[i]["cell"])
	var last: Dictionary = start_port if is_reversed() else end_port
	if not last.is_empty():
		return -Vector2(Iso.DIRS[last["dir"]])
	if i > 0:
		return Vector2(preview[i]["cell"] - preview[i - 1]["cell"])
	return Vector2(Iso.DIRS[(end_port if is_reversed() else start_port)["dir"]])


## The ports the line snaps to, pulsing.
func _paint_ports(ci: CanvasItem) -> void:
	for p in [start_port, end_port]:
		if not p.is_empty():
			outline(ci, view, Vector2(p["b"].cell), Vector2(Iso.footprint(p["b"].size(), p["b"].facing)), level, Sides.color(p["io"]), 3.0)
			if preview.is_empty():
				Sides.mark(ci, view, p, level, fposmod(view.clock * 0.9, 1.0))
			Sides.glow(ci, view, p, level)


## A flat chevron on the ground, `half` cells long each way.
func _arrow(ci: CanvasItem, at: Vector2, dir: Vector2, col: Color, half: float, lvl: int = -1) -> void:
	var l := float(level if lvl < 0 else lvl)
	var side := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array()
	for p in [Vector2(1.25, 0), Vector2(-0.15, 0.95), Vector2(-1.15, 0.95), Vector2(0.25, 0), Vector2(-1.15, -0.95), Vector2(-0.15, -0.95)]:
		pts.append(view.cell_pos(at + (dir * p.x + side * p.y) * half, l))
	for edge in Geometry2D.offset_polygon(pts, 2.5):
		ci.draw_colored_polygon(edge, Color(0, 0, 0, 0.55))
	ci.draw_colored_polygon(pts, col)
