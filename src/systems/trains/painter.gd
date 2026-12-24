extends RefCounted
## Draws track, station plates, trains and rovers.

const Network := preload("res://src/systems/trains/network.gd")
const Train := preload("res://src/systems/trains/train.gd")
const Rovers := preload("res://src/systems/trains/rovers.gd")
const Palette := preload("res://src/view/palette.gd")

## Heights of the top and underside of the beam, in pixels.
const TOP := 15.0
const UNDER := 6.0
const BEAM := 0.105
const POST := 0.075
const CAR_SCALE := 1.0
const CAR_LIFT := 6.0
const ROVER_SCALE := 1.9
static var BEAM_TOP: Color = Palette.of("track_top")
static var BEAM_LIGHT: Color = Palette.of("track_light")
static var BEAM_DARK: Color = Palette.of("track_dark")
static var GROOVE: Color = Palette.of("track_groove")
static var POST_LIGHT: Color = Palette.of("track_post_light")
static var POST_DARK: Color = Palette.of("track_post_dark")
const SHADE := Color(0, 0, 0, 0.22)
static var LOAD_COLOR: Color = Palette.of("track_load")
static var UNLOAD_COLOR: Color = Palette.of("track_unload")
const TANK := Color(0.72, 0.88, 1.0)

var _meshes: Dictionary = {}
## Building id -> joined directions as bits.
var _masks: Dictionary = {}


func clear() -> void:
	_masks.clear()


## A piece of track came or went: its neighbours join differently now.
func touched(b: Building) -> void:
	_masks.erase(b.id)
	for d in Iso.DIRS:
		var o := World.object_at(b.cell + d, b.level)
		if o != null:
			_masks.erase(o.id)


func _mask(b: Building) -> int:
	if not _masks.has(b.id):
		var m := 0
		for i in 4:
			var o := World.object_at(b.cell + Iso.DIRS[i], b.level)
			if o != null and o.cls() == "track":
				m |= 1 << i
		# A piece on its own shows which way it was laid.
		_masks[b.id] = m if m != 0 else 16 + (b.facing & 1)
	return _masks[b.id]


func collect(view: WorldView, out: Array, trains: Array, net: Network, bays: Dictionary) -> void:
	for b in view.visible_buildings:
		match b.cls():
			"track":
				if view.is_cell_visible(Vector2(b.cell)):
					view.add_custom(out, Vector2(b.cell), b.level, _track.bind(view, b), -0.6)
			"station":
				if b.built:
					for k in net.stop_keys(b):
						view.add_custom(out, Vector2(Network.cell_of(k)), b.level, _plate.bind(view, b, Network.cell_of(k)), -0.65)
	# Ticks are a tenth of a second apart; draw between the last two positions.
	var f := clampf(float(Sim.get("_acc")) / Sim.TICK, 0.0, 1.0)
	for t in trains:
		if not view.is_cell_visible(Vector2(Network.cell_of(t.lead()))) and not view.is_cell_visible(Vector2(Network.cell_of(t.trail[0]))):
			continue
		var level := Network.level_of(t.lead())
		# In front of the beam of the cell ahead, which the train's nose reaches over.
		for i in Train.LENGTH:
			var at: Array = t.place(i * Train.SPACING + t.step * (1.0 - f))
			view.add_custom(out, at[0], level, _car.bind(view, t, i, at[0], at[1], level), 0.5)
	for id in bays:
		var b: Building = bays[id]
		var r: Dictionary = b.data["rover"]
		if r["rest"] > 0.0:
			continue
		var dir: int = r["dir"]
		var lag := Rovers.SPEED * Sim.TICK * (1.0 - f)
		var pos := Rovers.cell_at(b, dir, maxf(0.0, r["at"] - (lag if r["out"] else -lag)))
		if view.is_cell_visible(pos):
			view.add_custom(out, pos, b.level, _rover.bind(view, pos, dir if r["out"] else (dir + 2) & 3, b.level), 0.3)


func _track(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var tint := Color.WHITE
	if not b.built:
		tint = WorldView.BLUEPRINT
	elif b.remove_marked:
		tint = WorldView.REMOVING
	ci.draw_mesh(_mesh(_mask(b), view.rot), null, Transform2D(0.0, view.cell_pos(Vector2(b.cell), b.level)), tint)


## A coloured plate on the ground that joins the station to the track: yellow to load, blue to unload.
func _plate(ci: CanvasItem, view: WorldView, b: Building, c: Vector2i) -> void:
	var col := LOAD_COLOR if b.data.get("mode", "load") == "load" else UNLOAD_COLOR
	if not b.data.get("stop", true):
		col = Color(0.5, 0.5, 0.5)
	for d in Iso.DIRS:
		if World.object_at(c + d, b.level) != b:
			continue
		var side := Vector2(d.y, d.x) * 0.5
		var a := Vector2(c) - Vector2(d) * 0.12
		var e := Vector2(c) + Vector2(d) * 0.6
		var pts := PackedVector2Array()
		for p in [a - side, a + side, e + side, e - side]:
			pts.append(view.cell_pos(p, b.level))
		ci.draw_colored_polygon(pts, col.darkened(0.15))


func _car(ci: CanvasItem, view: WorldView, t: Train, i: int, pos: Vector2, dir: int, level: int) -> void:
	var p := view.cell_pos(pos, level) - Vector2(0, CAR_LIFT)
	if i == 0 or i == Train.LENGTH - 1:
		Art.draw_sprite(ci, "monorail_trainFront", dir if i == 0 else (dir + 2) & 3, view.rot, p, Color.WHITE, CAR_SCALE)
		return
	var car: Dictionary = t.cars[i - 1]
	if t.cargo == "fluid":
		Art.draw_sprite(ci, "monorail_trainBox", dir, view.rot, p, TANK, CAR_SCALE)
	else:
		Art.draw_sprite(ci, "monorail_trainCargo", dir, view.rot, p, Color.WHITE, CAR_SCALE)
	if car["n"] > 0:
		var top := p - Vector2(0, 88 if t.cargo == "fluid" else 72)
		if t.cargo != "fluid":
			# The heap in the open car.
			Art.draw_item(ci, car["item"], p - Vector2(12, 48), 22.0)
			Art.draw_item(ci, car["item"], p - Vector2(-12, 48), 22.0)
			Art.draw_item(ci, car["item"], p - Vector2(0, 46), 24.0)
		ci.draw_circle(top, 18.0, Color(0.93, 0.94, 0.97, 0.85))
		Art.draw_item(ci, car["item"], top, 24.0)


func _rover(ci: CanvasItem, view: WorldView, pos: Vector2, dir: int, level: int) -> void:
	var p := view.cell_pos(pos, level)
	ci.draw_colored_polygon(Art._ellipse(p, 30.0, 14.0), Color(0, 0, 0, 0.25))
	p.y -= absf(sin(view.clock * 17.0)) * 1.5
	Art.draw_sprite(ci, "rover", dir, view.rot, p, Color.WHITE, ROVER_SCALE)


# ---------------------------------------------------------------- the beam

## Track for one set of joined directions seen with one turn of the view.
func _mesh(mask: int, rot: int) -> ArrayMesh:
	var key := mask * 4 + rot
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := _lines(mask)
	for line in lines:
		_ribbon(st, rot, line, BEAM * 1.3, 0.0, SHADE)
	# Under the middle of the beam, which cuts the corner on a curve.
	_box(st, rot, lines[0][3] if lines[0].size() > 2 else Vector2.ZERO, POST, UNDER + 1.0)
	for line in lines:
		_sides(st, rot, line)
	for line in lines:
		_ribbon(st, rot, line, BEAM, TOP, BEAM_TOP)
	for line in lines:
		_ribbon(st, rot, line, BEAM * 0.25, TOP, GROOVE)
	_meshes[key] = st.commit()
	return _meshes[key]


## Middle lines of the beam within one cell, as offsets from its centre.
func _lines(mask: int) -> Array:
	if mask >= 16:
		var d := Vector2(Iso.DIRS[mask - 16])
		return [[d * -0.4, d * 0.4]]
	var dirs: Array = []
	for i in 4:
		if mask & (1 << i):
			dirs.append(Vector2(Iso.DIRS[i]))
	if dirs.size() == 1:
		return [[dirs[0] * -0.25, dirs[0] * 0.5]]
	if dirs.size() == 2:
		if dirs[0] == -dirs[1]:
			return [[dirs[0] * 0.5, dirs[1] * 0.5]]
		var curve: Array = []
		for i in 7:
			var t := i / 6.0
			curve.append((dirs[0] as Vector2) * 0.5 * (1 - t) * (1 - t) + (dirs[1] as Vector2) * 0.5 * t * t)
		return [curve]
	return dirs.map(func(d: Vector2) -> Array: return [d * -BEAM, d * 0.5])


## Unit normals of a line at each of its points.
func _normals(line: Array) -> Array:
	var out: Array = []
	for i in line.size():
		var along: Vector2 = line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		# The ends of a curve meet straight track, which runs along an axis.
		if line.size() > 2 and (i == 0 or i == line.size() - 1):
			along = line[i]
			if i == 0: along = -along
		out.append(along.normalized().orthogonal())
	return out


func _quad(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	for p in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(Vector3(p.x, p.y, 0.0))


func _at(p: Vector2, rot: int, z: float) -> Vector2:
	return Iso.to_screen(p, rot) - Vector2(0, z)


func _ribbon(st: SurfaceTool, rot: int, line: Array, half: float, z: float, col: Color) -> void:
	var n := _normals(line)
	for i in line.size() - 1:
		_quad(st, _at(line[i] + n[i] * half, rot, z), _at(line[i + 1] + n[i + 1] * half, rot, z),
			_at(line[i + 1] - n[i + 1] * half, rot, z), _at(line[i] - n[i] * half, rot, z), col)


func _wall(st: SurfaceTool, rot: int, a: Vector2, b: Vector2, normal: Vector2, low: float, high: float, light: Color, dark: Color) -> void:
	var s := Iso.to_screen(normal, rot)
	if s.y > 0.5:
		_quad(st, _at(a, rot, low), _at(b, rot, low), _at(b, rot, high), _at(a, rot, high),
			dark.lerp(light, clampf(s.x / s.length() * 0.5 + 0.5, 0.0, 1.0)))


func _sides(st: SurfaceTool, rot: int, line: Array) -> void:
	var n := _normals(line)
	for side in [1.0, -1.0]:
		for i in line.size() - 1:
			_wall(st, rot, line[i] + n[i] * BEAM * side, line[i + 1] + n[i + 1] * BEAM * side, (n[i] + n[i + 1]) * side,
				UNDER, TOP, BEAM_LIGHT, BEAM_DARK)
	# Loose ends are closed; ends at the cell's edge meet the next piece.
	for e in [[0, 1], [line.size() - 1, line.size() - 2]]:
		var p: Vector2 = line[e[0]]
		if p.length() < 0.49:
			_wall(st, rot, p + n[e[0]] * BEAM, p - n[e[0]] * BEAM, p - line[e[1]], UNDER, TOP, BEAM_LIGHT, BEAM_DARK)


func _box(st: SurfaceTool, rot: int, at: Vector2, half: float, high: float) -> void:
	for d in Iso.DIRS:
		var out := Vector2(d) * half
		var along := out.orthogonal()
		_wall(st, rot, at + out + along, at + out - along, out, 0.0, high, POST_LIGHT, POST_DARK)
