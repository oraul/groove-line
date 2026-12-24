extends "res://tests/scenarios/ui_common.gd"
## A small base in which every place of the crew's day is close together: hub, pump, pipes, still, canteen, habitat,
## bunks and medical bay.

const NAMES := ["Ines", "Tomas", "Mei", "Kofi", "Lena", "Omar", "Ana", "Bo"]


## Lays pipes or belts from one building to another, ready to use.
static func lay(def_id: String, from: Building, to: Building) -> Array:
	var out: Array = []
	for p in Sim.sys("belts").plan_route(def_id, from.cell, to.cell, 0):
		out.append(World.place(p["def_id"], p["cell"], int(p["facing"]), int(p["level"]), true))
	return out


## `n` astronauts and the buildings named in `with`: "pump", "pipe", "still", "canteen", "habitat", "bunks", "medbay".
## Returns name -> Building.
static func colony(main: Node, n: int, with: Array) -> Dictionary:
	clear_ground()
	World.reveal(O, 30)
	for id in Defs.buildings:
		World.unlocked_buildings[id] = true
	for id in Defs.recipes:
		World.unlocked_recipes[id] = true
	var all := {"hub": World.place("hub", O, 0, 0, true)}
	all["hub"].inv = {"ration": 14, "drinking_water": 18, "iron_plate": 30, "meal": 5}
	for x in 2:
		for y in 2:
			World.deposits[O + Vector2i(-6 + x, 4 + y)] = {"item": "water", "quality": 1, "found": true, "quality_known": true}
	if with.has("pump"):
		all["pump"] = World.place("water_pump", O + Vector2i(-6, 4), 0, 0, true)
	if with.has("still"):
		all["still"] = World.place("still", O + Vector2i(-1, 5), 0, 0, true)
		Sim.sys("machines").set_recipe(all["still"], "drinking_water")
	if with.has("pump") and with.has("still") and with.has("pipe"):
		all["pipe"] = lay("pipe", all["pump"], all["still"])
	if with.has("canteen"):
		all["canteen"] = World.place("canteen", O + Vector2i(4, 4), 0, 0, true)
		all["canteen"].inv = {"ration": 4, "meal": 8, "drinking_water": 12}
	if with.has("habitat"):
		all["habitat"] = World.place("habitat", O + Vector2i(5, -2), 1, 0, true)
	if with.has("bunks"):
		all["bunks"] = World.place("bunk_module", O + Vector2i(-1, -6), 0, 0, true)
	if with.has("medbay"):
		all["medbay"] = World.place("medbay", O + Vector2i(-6, -1), 0, 0, true)
	main.view.reload()
	var crew := Sim.sys("crew")
	crew._clear()
	crew.bubbles = false
	for i in n:
		var a: Object = crew.spawn(O + Vector2i(2 + i % 3, 2 + i / 3), NAMES[i])
		a.awake = 0.0
		a.trim = i % 5
		a.look = "astronautA" if i % 2 == 0 else "astronautB"
	main.hud.close_dialog()
	Sim.sys("coach").fold(true)
	Sim.step(1)
	quiet(main)
	main.view.set_focus(Vector2(O) + Vector2(1.0, 1.5))
	return all


static func quiet(main: Node) -> void:
	main.hud.alerts.clear()
	if Sim.sys("events") != null:
		Sim.sys("events").current = {}


## Puts someone inside for as long as the picture takes. `how` is a step of a job without its building.
static func inside(b: Building, a: Object, kind: String, how: Dictionary) -> void:
	var crew := Sim.sys("crew")
	how["b"] = b
	how["paused"] = true
	how["taken"] = true
	a.job = {"kind": kind, "steps": [how]}
	a.busy = 100.0
	crew.indoors.put_in(a, b, crew.Nav.node(b.door()["to"]))
	how["at"] = a.node
