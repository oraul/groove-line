extends RefCounted
## Life around the buildings on the screen: smoke, sparks, glow and dust while they work, a small bob, the pop
## of a finished building and the shimmer of a blueprint.
##
## The buildings in view are sorted into short lists a few times a second; each frame only those lists are
## touched. The pictures of the buildings themselves are put into the frame's list by the view before any
## system is asked, so the bob replaces that entry by one that draws the same picture a little squashed.

const Pictures := preload("res://src/systems/fx/pictures.gd")
const Marks := preload("res://src/systems/production/marks.gd")
const Tower := preload("res://src/systems/progress/tower.gd")

const EVERY := 0.3
const STEP := 0.1
const POP := 0.38
## Below this zoom nothing here is drawn.
const NEAR := 0.45
const MOST := 40

## What a working building gives off, by recipe group or class: kinds joined by spaces.
const LOOK := {
	"smelter": "smoke glow", "foundry": "smoke glow", "generator": "smoke glow", "refinery": "smoke",
	"kitchen": "steam", "purifier": "steam", "crop_dome": "", "greenhouse": "",
	"constructor": "sparks", "assembler": "sparks", "manufacturer": "sparks steam", "workbench": "sparks", "sawmill": "chips",
	"wire_drawer": "sparks", "tube_bender": "sparks", "circuit_printer": "sparks",
	"bell_foundry": "notes glow", "drum_workshop": "notes", "luthier_bench": "notes", "brass_workshop": "notes", "electronics_studio": "notes",
	"packing_station": "", "miner": "dig", "machine": "steam",
}
const FAMILY_OF := {"bell_foundry": 0, "drum_workshop": 1, "luthier_bench": 2, "brass_workshop": 3, "electronics_studio": 4}
const FIRE := Color(1.0, 0.52, 0.16)
const SMOKE := Color(0.32, 0.28, 0.3, 0.5)
const STEAM := Color(0.95, 0.96, 1.0, 0.42)
const WISP := Color(0.9, 0.89, 0.86, 0.5)
const SPARK := Color(1.0, 0.85, 0.45)

var fx: Node
## Working buildings in view: [building, look, height of the top, place of its picture in the frame list].
var busy: Array = []
## Blueprints in view: [building, place of its picture in the frame list].
var plans: Array = []
## Fast belts in view that carry something.
var quick: Array = []
## Building id -> seconds since it was finished.
var pops: Dictionary = {}
var _since: float = EVERY
var _step: float = 0.0
var _count: int = -1
var _rot: int = -1


func _init(owner: Node) -> void:
	fx = owner


func clear() -> void:
	busy = []
	plans = []
	quick = []
	pops.clear()
	_since = EVERY


func look_of(b: Building) -> String:
	var c := b.cls()
	if c == "storage":
		return "chips sparks" if World.crushes(b) else ""
	var look: String = LOOK.get(b.def.get("machine", c), LOOK.get(c, "")) if c == "machine" else LOOK.get(c, "")
	# A picture with working frames shows its own fire; only a light smoke rises from its top.
	if Art.frames(b.def.get("sprite", "")) > 0:
		return "wisp" if look.contains("smoke") else ""
	return look


static func is_working(b: Building) -> bool:
	match b.cls():
		"machine", "miner":
			return b.data.get("working", false)
		"generator":
			return b.data.get("running", false) and not b.def["params"].get("fuel", {}).is_empty()
		"storage":
			# A crusher grinds for a moment after each item.
			return b.data.has("crush_at") and World.tick - int(b.data["crush_at"]) < 12 and World.crushes(b)
	return false


## Sorts the buildings in view and notes where the view put their pictures.
func survey(view: WorldView, out: Array) -> void:
	_since = 0.0
	_count = view.visible_buildings.size()
	_rot = view.rot
	busy = []
	plans = []
	quick = []
	var at := 0
	for b: Building in view.visible_buildings:
		var place := -1
		if b.def["sprite"] != "":
			place = at
			at += 1
		if not b.built:
			if b.progress > 0.0 or not b.delivered.is_empty():
				at += 1
			if place >= 0 and plans.size() < MOST and view.is_cell_visible(b.centre()):
				plans.append([b, place])
			continue
		if b.def["class"] == "belt":
			if quick.size() < MOST and float(b.def["params"].get("speed", 1.0)) > 1.5 and not b.data.get("items", []).is_empty():
				quick.append(b)
		elif (pops.has(b.id) or is_working(b)) and busy.size() < MOST and view.is_cell_visible(b.centre()):
			busy.append([b, look_of(b) if is_working(b) else "", Marks.top_of(b, view.rot), place])


func advance(view: WorldView, dt: float) -> void:
	_since += dt
	for id in pops.keys():
		pops[id] += dt
		if pops[id] > POP:
			pops.erase(id)
	_step += dt
	if _step < STEP:
		return
	_step = minf(_step - STEP, STEP)
	if view.zoom < NEAR or Sim.speed == 0:
		return
	# Further away there is more to see at once, and each puff counts for less.
	var share := clampf((view.zoom - 0.25) / 0.45, 0.0, 1.0)
	for e in busy:
		if World.buildings.has(e[0].id) and randf() < share:
			_give_off(view, e[0], e[1], e[2])
	if not quick.is_empty() and randf() < 0.45:
		_glint(view, quick[randi() % quick.size()])


func finished(b: Building) -> void:
	if pops.size() < MOST:
		pops[b.id] = 0.0
		_since = EVERY


func collect(view: WorldView, out: Array) -> void:
	if view.zoom < NEAR:
		return
	if _since >= EVERY or _count != view.visible_buildings.size() or _rot != view.rot:
		survey(view, out)
	var amb := view.ambient
	for e in busy:
		var b: Building = e[0]
		if not World.buildings.has(b.id):
			continue
		_squash(view, out, b, e[3])
		if e[1].contains("glow"):
			view.add_custom(out, b.centre(), float(b.level), _glow.bind(view, b, amb), 0.25)
	for e in plans:
		var i: int = e[1]
		if i < out.size() and out[i][1] == 0 and out[i][2] == e[0].def["sprite"]:
			var wave := pow(0.5 + 0.5 * sin(view.clock * 2.6 - out[i][0] * 0.55), 4.0)
			out[i][5] = Color(out[i][5]).lerp(Color(0.85, 0.96, 1.0, 0.8), 0.6 * wave)


func _squash(view: WorldView, out: Array, b: Building, i: int) -> void:
	if i < 0 or i >= out.size() or out[i][1] != 0 or out[i][2] != b.def["sprite"]:
		return
	var s := 0.0
	if pops.has(b.id):
		var k: float = pops[b.id] / POP
		s = -0.22 * cos(k * 9.0) * (1.0 - k) * (1.0 - k)
	elif fx.reduce_motion:
		return
	else:
		s = sin(view.clock * (7.0 if b.cls() == "miner" else 4.6) + b.id * 1.7) * 0.014
	var d: Array = out[i]
	out[i] = [d[0], 1, _paint_squashed.bind(view.rot, d, Vector2(1.0 - s * 0.7, 1.0 + s))]


func _paint_squashed(ci: CanvasItem, rot: int, d: Array, by: Vector2) -> void:
	ci.draw_set_transform(d[4], 0.0, by)
	Art.draw_sprite(ci, d[2], d[3], rot, Vector2.ZERO, d[5], d[6])
	ci.draw_set_transform(Vector2.ZERO)


func _glow(ci: CanvasItem, view: WorldView, b: Building, amb: Color) -> void:
	var wide := 34.0 + 30.0 * b.size().x
	var at := view.cell_pos(b.centre(), float(b.level))
	var flicker := 0.75 + 0.15 * sin(view.clock * 11.0 + b.id) + 0.1 * sin(view.clock * 23.0 + b.id * 2.0)
	var col := Pictures.lit(FIRE, amb)
	Pictures.draw(ci, Pictures.SOFT, at + Vector2(0, -6), Vector2(wide * 2.4, wide * 1.3), Color(col, 0.6 * flicker))
	Pictures.draw(ci, Pictures.SOFT, at + Vector2(0, -16), Vector2(wide, wide * 0.8), Color(col.lightened(0.35), 0.65 * flicker))


## One step of a tenth of a second for one building.
func _give_off(view: WorldView, b: Building, look: String, top: float) -> void:
	var foot := view.cell_pos(b.centre(), float(b.level))
	var wide := 16.0 + 14.0 * b.size().x
	var pool: RefCounted = fx.pool
	for kind in look.split(" ", false):
		match kind:
			"smoke":
				if randf() < 0.32:
					var dark := SMOKE if b.cls() != "generator" else Color(0.2, 0.18, 0.2, 0.55)
					pool.add(Pictures.CLOUD, foot + Vector2(randf_range(-8, 8), top + 14.0), Vector2(randf_range(8, 22), randf_range(-52, -34)),
						randf_range(1.6, 2.4), Vector2(20, 68), dark, Vector2(0, 0.35))
			"wisp":
				if randf() < 0.3:
					pool.add(Pictures.CLOUD, foot + Vector2(randf_range(-3, 3), top + 16.0), Vector2(randf_range(4, 14), randf_range(-46, -32)),
						randf_range(1.6, 2.3), Vector2(11, 46), WISP, Vector2(0, 0.35))
			"steam":
				if randf() < 0.22:
					pool.add(Pictures.CLOUD, foot + Vector2(randf_range(-wide, wide) * 0.6, top + 16.0), Vector2(randf_range(4, 14), randf_range(-42, -28)),
						randf_range(1.0, 1.6), Vector2(12, 40), STEAM, Vector2(0, 0.4))
			"sparks":
				if randf() < 0.16:
					var at := foot + Vector2(randf_range(-wide, wide), top * randf_range(0.25, 0.7))
					pool.add(Pictures.SOFT, at, Vector2.ZERO, 0.16, Vector2(46, 30), Color(SPARK, 0.8), Vector2.ZERO, true)
					for i in 5:
						pool.add(Pictures.SPARK, at, Vector2.from_angle(randf_range(-PI, 0.3)) * randf_range(70, 170), randf_range(0.25, 0.5),
							Vector2(9, 5), SPARK, Vector2(420, 0.5), true)
			"chips":
				if randf() < 0.3:
					pool.add(Pictures.CHIP, foot + Vector2(randf_range(-wide, wide), -34.0), Vector2(randf_range(-60, 60), randf_range(-90, -40)),
						0.6, Vector2(9, 7), Color("d9a860"), Vector2(320, 0.2))
			"notes":
				if randf() < 0.05:
					note(foot + Vector2(randf_range(-wide, wide), top + 6.0), Tower.FAMILY[FAMILY_OF.get(b.def.get("machine", ""), 0)], 26.0)
			"dig":
				_dig(view, b, foot)


func note(at: Vector2, col: Color, size: float) -> void:
	var kind := Pictures.NOTE if randf() < 0.6 else Pictures.PAIR
	fx.pool.add(kind, at, Vector2(randf_range(-10, 10), randf_range(-62, -46)), randf_range(1.9, 2.5), Vector2(size * 0.75, size), col, Vector2(0, 0.15), true)


## Dust and bits of what is being dug fly up in front of a miner; a pump throws drops.
func _dig(view: WorldView, b: Building, foot: Vector2) -> void:
	var item: String = b.data.get("item", "")
	var def: Dictionary = Defs.items.get(item, {})
	var col: Color = def.get("color", Color.GRAY)
	var pool: RefCounted = fx.pool
	var at := foot + Vector2(randf_range(-26, 26), randf_range(6, 16))
	if def.get("fluid", false):
		if randf() < 0.25:
			pool.add(Pictures.DISC, foot + Vector2(randf_range(-14, 14), -8.0), Vector2(randf_range(-40, 40), randf_range(-95, -60)), 0.5, Vector2(6, 4), Color(col, 0.9), Vector2(420, 0.0))
		return
	if randf() < 0.3:
		var ground: Color = Defs.biomes[World.biome_at(b.cell)]["ground"]
		pool.add(Pictures.CLOUD, at, Vector2(randf_range(-22, 22), randf_range(-26, -12)), randf_range(0.7, 1.2), Vector2(16, 48), Color(ground.lightened(0.42), 0.7), Vector2(0, 0.8))
	if randf() < 0.42:
		pool.add(Pictures.CHIP, at, Vector2(randf_range(-75, 75), randf_range(-150, -80)), randf_range(0.45, 0.65), Vector2(17, 12), col.lightened(0.15), Vector2(480, 0.2))


## A soft light that rides along a fast belt.
func _glint(view: WorldView, b: Building) -> void:
	if not World.buildings.has(b.id):
		return
	var dir := Vector2(Iso.DIRS[b.facing])
	var at := view.cell_pos(Vector2(b.cell) - dir * 0.5, float(b.level)) - Vector2(0, 14)
	var along := view.cell_pos(dir) - view.cell_pos(Vector2.ZERO)
	var speed := float(b.def["params"].get("speed", 1.0))
	fx.pool.add(Pictures.SOFT, at, along * speed, 1.0 / speed, Vector2(34, 22), Color(0.8, 0.93, 1.0, 0.65), Vector2.ZERO, true)
