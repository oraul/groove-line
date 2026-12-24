extends RefCounted
## What moves on the map leaves traces: footprints and dust behind astronauts, a puff where they land, light
## in front of trains and dust when one stops. Only looks at what the crew and the trains show to everybody.

const Pictures := preload("res://src/systems/fx/pictures.gd")
const STRIDE := 0.34
const SUIT := Color("eef1f6")
const GLOVE := Color("3b3f4a")

var fx: Node
## Astronaut -> [last footprint, which foot, lift, seconds of landing left].
var _steps: Dictionary = {}
## Train id -> state seen last.
var _trains: Dictionary = {}
## Seconds the crew near the tower still cheers, and where the tower stands.
var cheer_left: float = 0.0
var cheer_at := Vector2.ZERO


func _init(owner: Node) -> void:
	fx = owner


func clear() -> void:
	_steps.clear()
	_trains.clear()
	cheer_left = 0.0


func _crew() -> Array:
	var crew := Sim.sys("crew")
	var list: Variant = crew.get("astronauts") if crew != null else null
	return list if list is Array else []


func cheer(at: Vector2, seconds: float) -> void:
	cheer_at = at
	cheer_left = seconds


func advance(view: WorldView, dt: float) -> void:
	cheer_left = maxf(0.0, cheer_left - dt)
	var area := view.visible_cells
	var near := view.zoom > 0.45
	for a in _crew():
		if not a.alive or _num(a, "inside") > 0.0 or not area.has_point(Vector2i(a.pos)):
			_steps.erase(a)
			continue
		var lift := _num(a, "lift")
		var landing := _num(a, "landing")
		var was: Array = _steps.get(a, [])
		if was.is_empty():
			_steps[a] = [a.pos, false, lift, landing]
			continue
		if was[3] > 0.0 and landing <= 0.0:
			fx.burst(Vector2i(a.pos.round()), "landing")
		elif near and was[2] > 8.0 and lift <= 8.0 and lift < was[2]:
			_puff(view, a.pos, a.level, 5)
			was[2] = 0.0
		if lift > was[2] or lift <= 0.0:
			was[2] = lift
		was[3] = landing
		var moved: Vector2 = a.pos - was[0]
		if moved.length() > 2.0:
			was[0] = a.pos
		elif moved.length() >= STRIDE:
			was[0] = a.pos
			was[1] = not was[1]
			if near and lift < 1.0 and a.level == 0:
				_step(view, a.pos, moved.normalized().orthogonal() * (0.075 if was[1] else -0.075), was[1])
	_watch_trains(view, near)


func _step(view: WorldView, pos: Vector2, side: Vector2, left: bool) -> void:
	var c := Vector2i(pos.round())
	if World.object_at(c) != null or World.floor_at(c) != null:
		return
	fx.ground.add_print(pos + side)
	if left and not fx.reduce_motion:
		var tone: Color = Defs.biomes[World.biome_at(c)]["ground"]
		fx.pool.add(Pictures.CLOUD, view.cell_pos(pos) + Vector2(0, 2), Vector2(randf_range(-10, 10), -10), 0.55, Vector2(8, 22), Color(tone.lightened(0.35), 0.42), Vector2(0, 1.0))


func _puff(view: WorldView, pos: Vector2, level: int, n: int) -> void:
	var tone: Color = Defs.biomes[World.biome_at(Vector2i(pos.round()))]["ground"].lightened(0.35)
	var at := view.cell_pos(pos, float(level))
	for i in n:
		var a := TAU * i / n + randf() * 0.6
		fx.pool.add(Pictures.CLOUD, at, Vector2(cos(a) * 46.0, sin(a) * 20.0 - 8.0), randf_range(0.4, 0.6), Vector2(10, 26), Color(tone, 0.55), Vector2(0, 1.8))


static func _num(o: Object, key: String) -> float:
	var v: Variant = o.get(key)
	return float(v) if v != null else 0.0


func _watch_trains(view: WorldView, near: bool) -> void:
	var trains := Sim.sys("trains")
	var list: Variant = trains.get("trains") if trains != null else null
	if not list is Array:
		return
	for t in list:
		var state: String = t.state
		if near and state == "stop" and _trains.get(t.id, "stop") != "stop":
			var at: Array = t.place(0.0)
			if view.is_cell_visible(at[0]):
				_puff(view, at[0], 0, 7)
		_trains[t.id] = state


func collect(view: WorldView, out: Array) -> void:
	var near := view.zoom > 0.4
	if cheer_left > 0.0 and near:
		for a in _crew():
			if a.alive and _num(a, "inside") == 0.0 and a.state != "collapsed" and a.pos.distance_to(cheer_at) < 14.0 and view.is_cell_visible(a.pos):
				var f := Sim.tick_fraction()
				var was: Variant = a.get("prev_pos")
				var pos: Vector2 = was.lerp(a.pos, f) if was is Vector2 else a.pos
				view.add_custom(out, pos, float(a.level), _arms.bind(view, pos, a), 0.36)
	var trains := Sim.sys("trains")
	var list: Variant = trains.get("trains") if trains != null else null
	if list is Array and near:
		for t in list:
			var at: Array = t.place(_num(t, "step") * (1.0 - Sim.tick_fraction()))
			if view.is_cell_visible(at[0]):
				var level := int(t.lead()) / (World.W * World.H)
				view.add_custom(out, at[0], float(level), _lamp.bind(view, at[0], at[1], float(level)), 1.1)


## Arms in the air, waving, and now and then a note above the head.
func _arms(ci: CanvasItem, view: WorldView, pos: Vector2, a: Object) -> void:
	var beat: float = view.clock * 7.0 + a.name.length() * 1.3
	var foot := view.cell_pos(pos, _num(a, "height")) - Vector2(0, _num(a, "lift") + 3.0)
	for side in [-1.0, 1.0]:
		var shoulder := foot + Vector2(side * 15.0, -37.0)
		var hand := shoulder + Vector2(side * (7.0 + 4.0 * sin(beat + side)), -20.0 - 3.0 * sin(beat * 2.0))
		ci.draw_line(shoulder, hand, GLOVE, 10.0)
		ci.draw_line(shoulder, hand, SUIT, 7.0)
		ci.draw_circle(hand, 4.6, GLOVE)


## The beam of the lamp on the leading engine.
func _lamp(ci: CanvasItem, view: WorldView, pos: Vector2, dir: int, level: float) -> void:
	var d := Vector2(Iso.DIRS[dir])
	var nose := view.cell_pos(pos + d * 0.42, level) - Vector2(0, 26)
	var along := (view.cell_pos(pos + d * 2.2, level) - Vector2(0, 4)) - nose
	var side := along.orthogonal().normalized()
	var col := Pictures.lit(Color(1.0, 0.95, 0.75), view.ambient)
	ci.draw_polygon(PackedVector2Array([nose - side * 4.0, nose + along - side * 34.0, nose + along + side * 34.0, nose + side * 4.0]),
		PackedColorArray([Color(col, 0.4), Color(col, 0.0), Color(col, 0.0), Color(col, 0.4)]))
	Pictures.draw(ci, Pictures.SOFT, nose, Vector2(44, 44), Color(col, 0.85))
	Pictures.draw(ci, Pictures.DISC, nose, Vector2(9, 9), Color(1, 1, 1))
