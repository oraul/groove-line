extends RefCounted
## Lifting the shadow, scanning, dishes and radars.

class FakeAstronaut extends RefCounted:
	var name := "Test"
	var pos := Vector2.ZERO
	var alive := true
	var state := "fine"
	var level := 0

class FakeCrew extends RefCounted:
	var astronauts: Array = []

var fails: int = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func _ore(c: Vector2i, item: String, quality: int = 2) -> void:
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(1, 1)]:
		World.deposits[c + d] = {"item": item, "quality": quality, "found": false, "quality_known": false}


func _found(c: Vector2i, key: String = "found") -> bool:
	return World.deposits[c][key] and World.deposits[c + Vector2i(1, 1)][key]


func run(_main: Node) -> bool:
	var ex := Sim.sys("explore")
	if ex == null:
		printerr("  FAIL: explore is not loaded")
		return false
	World.reset(5)
	for y in World.H:
		for x in 100:
			World.biome[y * World.W + x] = 3
	var old_crew: Object = Sim.sys("crew")
	var crew := FakeCrew.new()
	Sim.register("crew", crew, 50)

	# Walking lifts the shadow.
	var a := FakeAstronaut.new()
	a.pos = Vector2(150, 150)
	var dead := FakeAstronaut.new()
	dead.pos = Vector2(250, 250)
	dead.alive = false
	crew.astronauts = [a, dead]
	check(not World.is_seen(Vector2i(150, 150)), "starts in shadow")
	Sim.step(3)
	check(World.is_seen(Vector2i(158, 150)) and not World.is_seen(Vector2i(160, 150)), "clears 8 cells around an astronaut")
	check(not World.is_seen(Vector2i(250, 250)), "the dead clear nothing")
	a.pos = Vector2(155.2, 150)
	Sim.step(3)
	check(World.is_seen(Vector2i(163, 150)), "clears more after walking")

	# What can be scanned.
	var iron := Vector2i(160, 150)
	var far_iron := Vector2i(190, 150)
	_ore(iron, "iron_ore")
	_ore(far_iron, "iron_ore")
	_ore(Vector2i(150, 158), "water")
	_ore(Vector2i(80, 150), "tin_ore")
	check(ex.scannable().is_empty() and ex.scan(a, "iron_ore") == 0, "nothing without a scanner")
	World.flags["scanner"] = true
	check(ex.scannable().is_empty(), "each raw item waits for its own milestone")
	World.milestones_done[Defs.items["iron_ore"]["scan"]] = true
	check(ex.scannable() == ["iron_ore"], "iron first: %s" % [ex.scannable()])
	for i in ["copper_ore", "water"]:
		World.milestones_done[Defs.items[i]["scan"]] = true
	check(ex.scannable() == ["iron_ore", "water"], "only the red plains at first: %s" % [ex.scannable()])
	World.flags["map_frost"] = true
	check(not ex.scannable().has("tin_ore"), "an open biome is not enough")
	World.milestones_done[Defs.items["tin_ore"]["scan"]] = true
	check(ex.scannable().has("tin_ore"), "an open biome adds its items")

	# Scanning.
	check(ex.scan(a, "iron_ore") == 3 and _found(iron) and not _found(far_iron), "a scan finds what is within 15 cells")
	check(not _found(iron, "quality_known"), "a scan does not show quality")
	check(ex.pings.size() == 1 and ex.pings[0]["item"] == "iron_ore" and World.deposits.has(ex.pings[0]["cell"]), "one ping per deposit")
	check(ex.scan(a, "iron_ore") == 0 and ex.pings.size() == 1, "nothing new the second time")
	check(ex.scan_at(far_iron + Vector2i(10, 0), "iron_ore") == 3 and ex.pings.size() == 2, "scan_at works without an astronaut")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(ex.save_state()))
	var before: Array = ex.pings.duplicate(true)
	ex.load_state(saved)
	check(ex.pings.size() == 2 and ex.pings[0]["cell"] == before[0]["cell"], "pings survive a save")
	a.pos = Vector2(iron)
	Sim.step(3)
	check(_found(iron, "quality_known"), "standing on a deposit shows its quality")
	check(not _found(far_iron, "quality_known"), "but not that of others")
	Sim.step(310)
	check(ex.pings.is_empty(), "pings fade")

	# Dish.
	Defs.add_building("t_dish", {"class": "dish", "params": {"radius": 20}})
	World.reveal(Vector2i(40, 250), 2)
	var dish := World.place("t_dish", Vector2i(40, 250))
	check(not World.is_seen(Vector2i(55, 250)), "a blueprint dish clears nothing")
	World.finish(dish)
	check(World.is_seen(Vector2i(60, 250)) and not World.is_seen(Vector2i(62, 250)), "a finished dish clears its radius")

	# Radar.
	Defs.add_building("t_radar", {"class": "radar", "params": {"radius": 30}})
	Defs.add_building("t_deep", {"class": "radar", "params": {"deep": true}})
	var near := Vector2i(150, 230)
	var edge := Vector2i(170, 240)
	var well := Vector2i(155, 235)
	_ore(near, "iron_ore")
	_ore(edge, "copper_ore")
	_ore(well, "water")
	World.reveal(Vector2i(150, 240), 3)
	var radar := World.place("t_radar", Vector2i(150, 240), 0, 0, true)
	radar.powered = false
	Sim.step(150)
	check(not _found(near), "no sweep without power")
	radar.powered = true
	Sim.step(150)
	check(_found(near) and not _found(edge), "the sweep moves outward")
	Sim.step(60)
	World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict())))
	radar = World.object_at(Vector2i(150, 240))
	Sim.step(120)
	check(_found(edge) and radar.data["done"], "the sweep carries on after loading and ends")
	check(not _found(well), "a plain radar does not find water")
	check(ex.describe(radar) != "" and ex.actions(radar).size() == 3, "radar card: %s" % [ex.actions(radar)])
	World.deposits[near]["found"] = false
	World.deposits[edge]["found"] = false
	ex.do_action(radar, "item:copper_ore")
	Sim.step(320)
	check(World.deposits[near]["found"] and not World.deposits[edge]["found"], "only what it is set to")
	ex.do_action(radar, "all")
	Sim.step(320)
	check(World.deposits[edge]["found"], "searching everything again")
	World.reveal(Vector2i(200, 100), 3)
	World.place("t_deep", Vector2i(200, 100), 0, 0, true)
	Sim.step(700)
	check(_found(well) and _found(well, "quality_known") and _found(edge, "quality_known"), "deep radar shows fluids and quality in its biome")
	check(not _found(Vector2i(80, 150)), "but not in the next biome")
	if old_crew != null:
		Sim._by_name["crew"] = old_crew
	return fails == 0
