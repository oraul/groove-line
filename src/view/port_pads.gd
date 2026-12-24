extends RefCounted
## Small coloured pads on the ground at the sides of finished buildings, the same shapes the outline tool
## draws (see ui/sides.gd): a blue arrow head where goods go in, an orange arrow where they come out, round
## for pipes. A pad goes away once its port has a finished belt or pipe, and all of them fade out when the
## map is seen from far away.
##
## Part of the view, because pads lie on the floor under everything else; only in the dark they are drawn above the
## map like signs. Those behind a tall building are
## drawn a second time, faintly, on top of it. Ports and shapes are worked out
## once per building; the pads in sight are put together into one list of triangles that is drawn again
## each frame and only made anew when the camera has moved on or something has changed.

const Sides := preload("res://src/ui/sides.gd")
const Pictures := preload("res://src/systems/fx/pictures.gd")

## Zoom at which pads are gone, and from which they show in full.
const GONE := 0.42
const FULL := 0.56
const STRENGTH := 0.92
## Map light below which the pads are drawn as signs.
const DARK_BELOW := 0.8
## Behind all floor pieces, before everything that stands: see WorldView._share_out.
const FLOOR_DEPTH := -1000.0
## Buildings whose connections are looked up per frame, and seconds until all are looked at again.
const CHECKS := 12
const AGAIN := 3.0
const BELT_CLASSES := ["splitter", "merger", "smart_splitter", "belt_bridge"]

## How strongly pads behind a tall building shine through it.
const THROUGH := 0.72
## Size of the marks compared with those of the outline tool, and the middle they shrink towards.
const SCALE := 0.8
const MIDDLE := Vector2(1.0, 0)
## The bar at the edge of the machine that an ingoing arrow points at.
const GATE := Rect2(0.55, -0.34, 0.09, 0.68)


class Entry extends RefCounted:
	var b: Building
	var ports: Array
	## Per port: 1 while its pad is wanted.
	var open: PackedByteArray
	var rot: int = -1
	## Per port, for `rot`: points and colours of its triangles.
	var points: Array = []
	var colors: Array = []


var view: WorldView
## The selected building shows larger marks of its own.
var skip: Building = null:
	set(b):
		if skip != b:
			skip = b
			_stale = true
var _entries: Dictionary = {}      # building id -> Entry
var _built: Dictionary = {}        # building id -> built, for buildings that can change what is connected
var _queue: Array = []             # entries whose connections are to be looked up
var _raised: Array = []
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _index := PackedInt32Array()
## [building, painter, cell of the pad, wanted] for each pad behind a tall building.
var _backs: Array = []
var _people_at: float = 0.0
var _stale: bool = true
var _recheck: bool = true
var _next_check: float = 0.0
var _rot: int = -1
var _focus := Vector2(-99, -99)
var _zoom: float = 1.0
## The map light the colours were made for: pads keep their full colour in the dark.
var _ambient: Color = Color.WHITE
var _count: int = -1


func _init(v: WorldView) -> void:
	view = v
	World.building_added.connect(_on_changed)
	World.building_changed.connect(_on_changed)
	World.building_removed.connect(_on_removed)
	World.building_moved.connect(_on_moved)
	World.world_reset.connect(clear)
	World.world_loaded.connect(clear)


func clear() -> void:
	_entries.clear()
	_built.clear()
	_queue.clear()
	_raised.clear()
	_stale = true
	_recheck = true


func _on_changed(b: Building) -> void:
	# Machines report every start and stop; only finishing one matters here.
	if b.built and not _built.has(b.id) and (not b.def["ports"].is_empty() or b.def["height"] == "low"):
		_built[b.id] = true
		_stale = true
		_recheck = true


func _on_removed(b: Building) -> void:
	_entries.erase(b.id)
	_built.erase(b.id)
	if b.built:
		_stale = true
		_recheck = true


func _on_moved(b: Building) -> void:
	_entries.erase(b.id)
	_stale = true
	_recheck = true


# ---------------------------------------------------------------- what is connected

## Whether a port still waits for its belt or pipe.
static func is_open(b: Building, ports: Array, i: int) -> bool:
	var p: Dictionary = ports[i]
	var system := Sim.sys("pipes" if p["kind"] == "pipe" else "belts")
	if system != null and system.has_method("port_connected") and system.port_connected(b, i):
		return false
	var there := World.object_at(p["to"], b.level)
	if there == null or not there.built:
		return true
	if p["kind"] == "belt" and system != null and system.has_method("outlets"):
		# Attached, even if nothing runs on it yet or the line ends in the open.
		if p["io"] == "out" and system.takes_from(there, b.level, p["dir"]):
			return false
		if p["io"] == "in" and system.outlets(there).any(func(o: Array) -> bool: return o[0] == (int(p["dir"]) + 2) & 3 and o[1] == b.level):
			return false
	# Belt pieces also hand goods straight to what stands beside them.
	if BELT_CLASSES.has(b.cls()):
		for q in there.ports():
			if q["cell"] == p["to"] and q["to"] == p["cell"] and q["io"] != p["io"] and q["kind"] == p["kind"]:
				return false
	return there.def["height"] != "tall"


## Whether the pad of a port is shown now. Looks it up afresh.
func shows(b: Building, i: int) -> bool:
	return b.built and is_open(b, b.ports(), i)


func _look_up() -> void:
	if _recheck or view.clock >= _next_check:
		_recheck = false
		_next_check = view.clock + AGAIN
		_queue = _entries.values()
	for n in mini(CHECKS, _queue.size()):
		var e: Entry = _queue.pop_back()
		for i in e.ports.size():
			var now := 1 if is_open(e.b, e.ports, i) else 0
			if e.open[i] != now:
				e.open[i] = now
				_stale = true


# ---------------------------------------------------------------- drawing

## Called by the view for each frame, with the list of drawables.
func collect(out: Array) -> void:
	var alpha := smoothstep(GONE, FULL, view.zoom) * STRENGTH
	if alpha <= 0.0:
		return
	if _stale or _rot != view.rot or _count != view.visible_buildings.size() or view.focus.distance_squared_to(_focus) > 4.0 \
			or view.zoom != _zoom and minf(view.zoom, _zoom) < FULL \
			or absf(view.ambient.r - _ambient.r) + absf(view.ambient.g - _ambient.g) + absf(view.ambient.b - _ambient.b) > 0.03:
		_gather(alpha)
	_look_up()
	if _dark():
		# Above the map and in full light, like the warning signs.
		if not _index.is_empty():
			view.add_sign(_paint)
		for e: Entry in _raised:
			for i in e.ports.size():
				if e.open[i] == 1:
					view.add_sign(_paint_one.bind(e, i, alpha))
		return
	if not _index.is_empty():
		out.append([FLOOR_DEPTH, 1, _paint])
	if absf(view.clock - _people_at) > 0.2:
		_mind_people()
	for back: Array in _backs:
		if back[3]:
			view.add_custom(out, back[0].centre(), 0.0, back[1], 0.05)
	for e: Entry in _raised:
		for i in e.ports.size():
			if e.open[i] == 1:
				view.add_custom(out, Vector2(e.ports[i]["to"]), 1.0, _paint_one.bind(e, i, alpha), -0.55)


## Too little light to tell blue from orange on the ground.
func _dark() -> bool:
	return view.ambient.get_luminance() < DARK_BELOW


## A pad's colour, raised by what the map light takes away. The signs lie above that light.
func _shade(c: Color, alpha: float) -> Color:
	c.a *= alpha
	return c if _dark() else Pictures.lit(c, view.ambient)


func _paint(ci: CanvasItem) -> void:
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _index, _points, _colors)


## Nothing shines through a building onto an astronaut who stands on the pad behind it.
func _mind_people() -> void:
	_people_at = view.clock
	var crew := Sim.sys("crew")
	var people: Array = crew.astronauts if crew != null and crew.get("astronauts") != null else []
	for back: Array in _backs:
		back[3] = not people.any(func(a: Object) -> bool: return not a.get("inside") and a.pos.distance_squared_to(Vector2(back[2])) < 1.2)


func _paint_one(ci: CanvasItem, e: Entry, i: int, alpha: float) -> void:
	var cols := PackedColorArray()
	for c: Color in e.colors[i]:
		cols.append(_shade(c, alpha))
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), PackedInt32Array(range(e.points[i].size())), e.points[i], cols)


func _paint_back(ci: CanvasItem, index: PackedInt32Array, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), index, pts, cols)


## The pad that shines through a building: without the dark edges, or the part in plain sight would turn dull.
func _back(e: Entry, i: int, alpha: float) -> Array:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for k in e.points[i].size():
		var c: Color = e.colors[i][k]
		if c != Sides.DARK:
			pts.append(e.points[i][k])
			cols.append(_shade(c, alpha))
	return [e.b, _paint_back.bind(PackedInt32Array(range(pts.size())), pts, cols), e.ports[i]["to"], false]


func _gather(alpha: float) -> void:
	_stale = false
	_rot = view.rot
	_focus = view.focus
	_zoom = view.zoom
	_ambient = view.ambient
	_count = view.visible_buildings.size()
	_raised.clear()
	_points.clear()
	_colors.clear()
	_backs.clear()
	for b: Building in view.visible_buildings:
		if not b.built or b == skip or b.def["ports"].is_empty():
			continue
		var e: Entry = _entries.get(b.id)
		if e == null:
			e = Entry.new()
			e.b = b
			e.ports = b.ports()
			e.open.resize(e.ports.size())
			_entries[b.id] = e
			_queue.append(e)
		if e.rot != _rot:
			_shape(e)
		if b.level > 0:
			_raised.append(e)
			continue
		for i in e.ports.size():
			if e.open[i] == 1:
				_points.append_array(e.points[i])
				_colors.append_array(e.colors[i])
				# The two upper sides of the screen lie behind the building.
				if b.def["height"] == "tall" and ((int(e.ports[i]["dir"]) + _rot) & 3) >= 2:
					_backs.append(_back(e, i, alpha * THROUGH))
	for i in _colors.size():
		_colors[i] = _shade(_colors[i], alpha)
	_index = PackedInt32Array(range(_points.size()))
	_mind_people()


func _shape(e: Entry) -> void:
	e.rot = _rot
	e.points.clear()
	e.colors.clear()
	for p in e.ports:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var col := Sides.color(p["io"])
		var arrow: Array = Sides.HEAD_IN if p["io"] == "in" else Sides.ARROW_OUT
		var size := SCALE
		if p["kind"] == "pipe":
			_add(pts, cols, e.b, p, Sides.circle(Sides.ROUND_AT, 0.4), Sides.DARK)
			var outer := Sides.place(view, p, e.b.level, Sides.circle(Sides.ROUND_AT, 0.36))
			var inner := Sides.place(view, p, e.b.level, Sides.circle(Sides.ROUND_AT, 0.28))
			for k in outer.size():
				var n := (k + 1) % outer.size()
				for q: Vector2 in [outer[k], outer[n], inner[k], outer[n], inner[n], inner[k]]:
					pts.append(q)
					cols.append(col)
			size = 0.6
		arrow = arrow.map(func(q: Vector2) -> Vector2: return MIDDLE + (q - MIDDLE) * size)
		if p["kind"] != "pipe":
			if p["io"] == "in":
				_add(pts, cols, e.b, p, _box(GATE.grow(0.035)), Sides.DARK)
				_add(pts, cols, e.b, p, _box(GATE), col)
			for edge in Geometry2D.offset_polygon(PackedVector2Array(arrow), 0.045):
				_add(pts, cols, e.b, p, Array(edge), Sides.DARK)
		_add(pts, cols, e.b, p, arrow, col)
		e.points.append(pts)
		e.colors.append(cols)


static func _box(r: Rect2) -> Array:
	return [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]


func _add(pts: PackedVector2Array, cols: PackedColorArray, b: Building, port: Dictionary, shape: Array, col: Color) -> void:
	var px := Sides.place(view, port, b.level, shape)
	for i in Geometry2D.triangulate_polygon(px):
		pts.append(px[i])
		cols.append(col)
