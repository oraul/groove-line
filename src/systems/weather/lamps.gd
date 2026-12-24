extends Node2D
## Lights in the dark, added on top of the darkened map: lit buildings and the pools of light around them,
## guide lights along belts, blinking beacons, helmet lamps, glittering crystals and glowing craters.
##
## The steady lights are drawn once and kept; they are looked over again only when other land comes into
## view, the view turns, or every EVERY seconds. Their brightness follows the evening through `modulate`,
## which costs nothing. Only what moves or blinks is drawn each frame.

const Tower := preload("res://src/systems/progress/tower.gd")

const HouseSigns := preload("res://src/systems/crew/house_signs.gd")

const EVERY := 0.6
const WARM := Color(1.0, 0.72, 0.38)
const FIRE := Color(1.0, 0.48, 0.18)
const COOL := Color(0.62, 0.86, 1.0)
const GROW := Color(0.95, 0.45, 0.85)
const RED := Color(1.0, 0.22, 0.16)
## One guide light on every so many belt cells.
const GUIDE_EVERY := 4
const MOST_SPARKLES := 60
const CRYSTALS := 4

## By class: [colour, pool size in half tiles, light on the building itself, light at the door]
const KINDS := {
	"hub": [WARM, 4.6, 0.42, 0.95], "habitat": [WARM, 3.0, 0.42, 0.9], "canteen": [WARM, 2.8, 0.40, 0.7],
	"medbay": [COOL, 2.8, 0.34, 0.7], "machine": [WARM, 2.7, 0.30, 0.5], "miner": [WARM, 2.0, 0.24, 0.0],
	"generator": [FIRE, 3.2, 0.32, 0.5], "station": [COOL, 3.2, 0.26, 0.0], "rover_bay": [WARM, 3.4, 0.36, 0.8],
	"elevator": [COOL, 5.0, 0.10, 0.0], "landing_pad": [COOL, 3.4, 0.07, 0.0], "radar": [COOL, 2.4, 0.20, 0.0],
	"music_spot": [WARM, 5.6, 0.10, 0.0],
}
## Colours of machines that glow in their own way.
const OWN := {"smelter": FIRE, "foundry": FIRE, "alloy_furnace": FIRE, "bell_foundry": FIRE, "kitchen": FIRE,
	"crop_dome": GROW, "greenhouse": GROW, "circuit_printer": COOL, "electronics_studio": COOL, "tuning_station": COOL}

## How bright the lamps are, 0..1.
var power: float = 0.0
## Buildings lit at the last look, for tests and measuring.
var lit: int = 0

var _weather: Node
var _view: WorldView
var _soft: Texture2D
var _flat: GradientTexture2D
var _steady: Node2D
var _live: Node2D
var _since: float = 0.0
var _known_from: Array = []
## [position, colour, size, phase]
var _beacons: Array = []
var _guides: PackedVector2Array = PackedVector2Array()
## Chunk key -> PackedVector2Array of cells with crystals.
var _crystals: Dictionary = {}
var _sparkles: Array = []


func _init(weather: Node, view: WorldView, soft: Texture2D) -> void:
	_weather = weather
	_view = view
	_soft = soft
	_flat = soft.duplicate()
	_flat.gradient = Gradient.new()
	_flat.gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.6, 0.85, 1.0])
	_flat.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.68), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.0)])


static func adding() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


func _ready() -> void:
	_steady = _Layer.new()
	_steady.painter = paint_steady
	_steady.material = adding()
	add_child(_steady)
	_live = _Layer.new()
	_live.painter = paint_live
	_live.material = adding()
	_live.z_index = 1
	add_child(_live)
	World.world_reset.connect(_forget)
	World.world_loaded.connect(_forget)
	World.revealed.connect(func(_c: Array) -> void: _crystals.clear())


class _Layer extends Node2D:
	var painter: Callable
	func _draw() -> void:
		painter.call(self)


func _forget() -> void:
	_crystals.clear()
	_known_from = []


func _process(delta: float) -> void:
	var dark: float = 1.0 - _weather.daylight()
	power = maxf(smoothstep(0.15, 0.7, dark), 0.6 * _weather.storm_strength())
	visible = power > 0.01
	if not visible:
		_known_from = []
		return
	_steady.modulate = Color(power, power, power)
	_live.modulate = _steady.modulate
	_since += delta
	var from := [_view.visible_cells.position / WorldView.CHUNK, (_view.visible_cells.end - Vector2i.ONE) / WorldView.CHUNK,
		_view.rot, _view.visible_buildings.size()]
	if _since > EVERY or from != _known_from:
		_since = 0.0
		if from != _known_from:
			_find_crystals()
		_known_from = from
		_steady.queue_redraw()
	_live.queue_redraw()


# ---------------------------------------------------------------- steady lights

static func shines(b: Building) -> bool:
	if not b.built or b.remove_marked:
		return false
	match b.cls():
		"machine", "miner":
			return b.powered and b.data.get("working", false)
		"generator":
			return b.data.get("running", false) and not b.def["params"].get("fuel", {}).is_empty()
		"deco":
			return b.def_id.contains("lamp")
	return b.powered and KINDS.has(b.cls())


func paint_steady(ci: CanvasItem) -> void:
	_beacons.clear()
	_guides.clear()
	lit = 0
	_inside.clear()
	var crew := Sim.sys("crew")
	if crew != null and crew.get("astronauts") is Array:
		for a in crew.astronauts:
			if a.get("inside"):
				_inside[a.inside] = true
	var bodies: Array = []
	for b in _view.visible_buildings:
		var cls: String = b.def["class"]
		if cls == "belt":
			if b.built and posmod(b.cell.x + b.cell.y, GUIDE_EVERY) == 0:
				_guide(ci, b)
			continue
		if cls == "pole" and b.built and b.def_id == "power_tower":
			_beacons.append([_view.cell_pos(b.centre(), b.level) + Vector2(0, -158.0 * float(b.def.get("sprite_scale", 1.0))), RED, 16.0, b.id * 0.37])
		if not (KINDS.has(cls) or cls == "deco") or not shines(b):
			continue
		lit += 1
		if cls == "deco":
			_lamp(ci, b)
			continue
		var kind: Array = KINDS[cls]
		var col: Color = OWN.get(b.def_id, kind[0])
		var mid := _view.cell_pos(b.centre(), b.level)
		var r: float = kind[1] * Iso.HALF_W * (0.55 + 0.28 * maxi(b.size().x, b.size().y)) * 0.75
		_pool(ci, mid + Vector2(0, 10), r * 1.6, Color(col, 0.55 if kind[2] > 0.15 else 0.3))
		if kind[3] > 0.0:
			_door(ci, b, col, kind[3], mid)
		if b.def["sprite"] != "":
			bodies.append([b, mid, Color(col.lerp(Color.WHITE, 0.25), kind[2] * (1.35 if _inside.has(b.id) else 1.0))])
		match cls:
			"music_spot":
				_glow(ci, mid + Vector2(0, -43.0 - 14.0 * b.size().x), 46.0, 46.0, Color(WARM, 0.8))
			"radar":
				_beacons.append([mid + Vector2(0, -60.0 * float(b.def.get("sprite_scale", 1.0))), RED, 15.0, b.id * 0.37])
			"landing_pad", "elevator":
				_corners(b, mid, RED if cls == "elevator" else COOL)
	# All of one picture after all of the other, so the graphics card gets two batches.
	for e in bodies:
		var b: Building = e[0]
		Art.draw_sprite(ci, b.def["sprite"], b.facing + int(b.def.get("sprite_turn", 0)), _view.rot, e[1], e[2], float(b.def.get("sprite_scale", 1.0)))


## Light on the ground: even in the middle, so it does not make a hot spot on the roof above it.
func _pool(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(_flat, Rect2(p - Vector2(r, r * 0.5), Vector2(r * 2.0, r)), false, col)


func _glow(ci: CanvasItem, p: Vector2, rx: float, ry: float, col: Color) -> void:
	ci.draw_texture_rect(_soft, Rect2(p - Vector2(rx, ry), Vector2(rx, ry) * 2.0), false, col)


## Light falling out of the front, when the front can be seen.
func _door(ci: CanvasItem, b: Building, col: Color, bright: float, mid: Vector2) -> void:
	var way_in := b.door()
	if not way_in.is_empty():
		_doorway(ci, b, way_in, col, bright)
		return
	var turned := (b.facing + int(b.def.get("sprite_turn", 0)) + _view.rot) & 3
	if turned > 1:
		return
	var side := 1.0 if turned == 0 else -1.0
	var half := b.size().x * 0.5
	var out := Vector2(Iso.HALF_W * side, Iso.HALF_H) * half
	_glow(ci, mid + out * 0.62 + Vector2(0, -16), 30.0 + 10.0 * half, 30.0 + 8.0 * half, Color(col.lerp(Color(1, 0.95, 0.8), 0.3), bright))
	_glow(ci, mid + out * 1.35, 62.0 + 26.0 * half, 31.0 + 13.0 * half, Color(col, bright * 0.7))


## The same at a door people use.
func _doorway(ci: CanvasItem, b: Building, d: Dictionary, col: Color, bright: float) -> void:
	if ((int(d["dir"]) + _view.rot) & 3) > 1:
		return
	var at := HouseSigns.door_at(b, d)
	var u := Vector2(Iso.DIRS[d["dir"]])
	var foot := _view.cell_pos(at + u * 0.5, b.level)
	var busy: bool = _inside.has(b.id)
	_glow(ci, foot + Vector2(0, -24), 34.0, 38.0, Color(col.lerp(Color(1, 0.95, 0.8), 0.3), minf(1.0, bright * (1.0 if busy else 0.7))))
	_glow(ci, _view.cell_pos(at + u * 1.05, b.level), 82.0, 41.0, Color(col, bright * (0.8 if busy else 0.5)))


func _lamp(ci: CanvasItem, b: Building) -> void:
	var foot := _view.cell_pos(b.centre(), b.level)
	var top := foot + Vector2(0, -158.0 * float(b.def.get("sprite_scale", 1.0)))
	_pool(ci, foot, 230.0, Color(WARM, 0.58))
	_glow(ci, top, 46.0, 46.0, Color(WARM, 0.8))
	_glow(ci, top, 16.0, 16.0, Color(1.0, 0.96, 0.85))


func _guide(ci: CanvasItem, b: Building) -> void:
	# At the edge of the belt, on the side nearer the viewer.
	var p := _view.cell_pos(b.centre(), b.level) + Vector2(0, 20)
	_guides.append(p)
	_glow(ci, p, 60.0, 30.0, Color(WARM, 0.30))
	_glow(ci, p, 9.0, 7.0, Color(1.0, 0.85, 0.55, 0.95))


## Buildings with somebody inside: they shine brighter.
var _inside: Dictionary = {}
var _tower: RefCounted = null


func _corners(b: Building, mid: Vector2, col: Color) -> void:
	var half := Vector2(b.size()) * 0.5 - Vector2(0.15, 0.15)
	var i := 0
	for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_beacons.append([_view.cell_pos(b.centre() + half * d, b.level) + Vector2(0, -8), col, 13.0, i * 0.5])
		i += 1
	if b.cls() != "elevator":
		return
	var progress := Sim.sys("progress")
	var done := 0
	if progress != null and progress.has_method("elevator_status"):
		done = clampi(int(progress.elevator_status().get("section", 0)), 0, Tower.STAGES.size())
	if _tower == null:
		_tower = Tower.new()
	var top: float = _tower.height(done) if done > 0 else 0.0
	if top > 0.0:
		_beacons.append([mid + Vector2(0, -top - 6.0), RED, 24.0, 0.0])


# ---------------------------------------------------------------- lights that move

func paint_live(ci: CanvasItem) -> void:
	var clock := _view.clock
	for b in _beacons:
		var on := pow(0.5 + 0.5 * sin(clock * 2.6 + b[3] * TAU), 4.0)
		if on > 0.03:
			_glow(ci, b[0], b[2] * 1.9, b[2] * 1.9, Color(b[1], on * 0.7))
			_glow(ci, b[0], b[2] * 0.6, b[2] * 0.6, Color(b[1].lightened(0.5), on))
	_paint_helmets(ci)
	for m in _weather.impacts:
		var age: float = (Sim.time - m["at"]) / _weather.EMBER_TIME
		if age < 1.0 and _view.is_cell_visible(Vector2(m["cell"])):
			var p := _view.cell_pos(Vector2(m["cell"]))
			var heat := (1.0 - age) * (0.85 + 0.15 * sin(clock * 5.0 + m["at"]))
			_glow(ci, p, 190.0, 95.0, Color(FIRE, 0.6 * heat))
			_glow(ci, p, 44.0, 22.0, Color(1.0, 0.7, 0.35, heat))
	for s in _sparkles:
		var on := sin(clock * s[2] + s[1])
		if on > 0.55:
			on = (on - 0.55) / 0.45
			_glow(ci, s[0], 3.0 + 4.0 * on, 3.0 + 4.0 * on, Color(0.85, 0.95, 1.0, on))
			_glow(ci, s[0], 22.0 * on, 2.5, Color(0.7, 0.88, 1.0, on * 0.8))
			_glow(ci, s[0], 2.5, 16.0 * on, Color(0.7, 0.88, 1.0, on * 0.8))


## Whether a tall piece stands right in front of a cell; a large one also hides the cell behind that.
func _hidden(c: Vector2i, nearer: Vector2i, level: int) -> bool:
	for n in [1, 2]:
		var b := World.object_at(c + nearer * n, level)
		if b != null and b.built and b.def["height"] == "tall" and (n == 1 or b.size().x > 1):
			return true
	return false


func _paint_helmets(ci: CanvasItem) -> void:
	var crew := Sim.sys("crew")
	var people: Variant = crew.get("astronauts") if crew != null else null
	if not people is Array:
		return
	var f := Sim.tick_fraction()
	var nearer := Vector2i(Iso.to_cell(Vector2(0, Iso.HALF_H * 2.0), _view.rot).round())
	for a in people:
		if not a.alive or a.get("inside") or not _view.visible_cells.has_point(Vector2i(a.pos)):
			continue
		var pos: Vector2 = a.pos
		var height: Variant = a.get("height")
		var before: Variant = a.get("prev_pos")
		if before is Vector2:
			pos = before.lerp(pos, f)
		if _hidden(Vector2i(pos.round()), nearer, a.level):
			continue
		var foot := _view.cell_pos(pos, height if height is float else float(a.level))
		var head := foot + Vector2(0, -44.0 - (float(a.lift) if a.get("lift") is float else 0.0))
		var facing: Variant = a.get("facing")
		var ahead := Iso.to_screen(Vector2(Iso.DIRS[int(facing) & 3]), _view.rot) if facing is int else Vector2.ZERO
		_glow(ci, foot + ahead * 0.75, 72.0, 36.0, Color(0.85, 0.93, 1.0, 0.42))
		_glow(ci, head, 26.0, 26.0, Color(0.85, 0.93, 1.0, 0.5))
		_glow(ci, head + ahead * 0.08, 8.0, 8.0, Color(1, 1, 1, 0.9))


# ---------------------------------------------------------------- crystals

func _find_crystals() -> void:
	_sparkles.clear()
	var c0 := _view.visible_cells.position / WorldView.CHUNK
	var c1 := (_view.visible_cells.end - Vector2i.ONE) / WorldView.CHUNK
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var mid := _view.cell_pos(Vector2(cx + 0.5, cy + 0.5) * WorldView.CHUNK)
			if not _view._view_px.grow(WorldView.CHUNK * Iso.HALF_W).has_point(mid):
				continue
			for p in _crystals_in(cx, cy):
				if _sparkles.size() >= MOST_SPARKLES * 4:
					return
				var h := hash(Vector2i(p))
				_sparkles.append([_view.cell_pos(p) + Vector2(h % 50 - 25, -12 - (h >> 6) % 26), float(h % 628) * 0.01, 0.8 + (h >> 9) % 100 * 0.012])


func _crystals_in(cx: int, cy: int) -> PackedVector2Array:
	var key := cy * 1000 + cx
	if _crystals.has(key):
		return _crystals[key]
	var out := PackedVector2Array()
	var from := Vector2i(cx, cy) * WorldView.CHUNK
	var near := false
	for d in [Vector2i.ZERO, Vector2i(19, 0), Vector2i(0, 19), Vector2i(19, 19), Vector2i(10, 10)]:
		near = near or World.biome_at(from + d) == CRYSTALS
	if near:
		for y in WorldView.CHUNK:
			for x in WorldView.CHUNK:
				var c := from + Vector2i(x, y)
				if World.is_seen(c) and String(World.decor.get(c, {}).get("sprite", "")).contains("crystal"):
					out.append(Vector2(c))
	_crystals[key] = out
	return out
