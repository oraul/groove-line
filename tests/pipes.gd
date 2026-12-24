extends RefCounted
## Fluids: networks, valves, tanks, bridges and saving.

var fails: int = 0
var o := Vector2i(100, 100)


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func clear() -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)


func put(id: String, x: int, y: int, facing: int = 0) -> Building:
	var b := World.place(id, o + Vector2i(x, y), facing, 0, true)
	check(b != null, "%s fits at %d,%d" % [id, x, y])
	return b


func still(x: int, y: int) -> Building:
	var b := put("t_still", x, y)
	b.recipe = "t_boil"
	return b


func run(_main: Node) -> bool:
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	Defs.add_item("t_wet", {"shape": "drop", "fluid": true, "color": Color.BLUE})
	Defs.add_item("t_oil", {"shape": "drop", "fluid": true, "color": Color.BLACK})
	Defs.add_item("t_salt", {"shape": "ore"})
	Defs.add_recipe("t_boil", {"machine": "t_still", "in": {"t_wet": 2}, "out": {"t_salt": 1}, "time": 1.0})
	Defs.add_building("t_well", {"class": "t_none", "ports": [{"io": "out", "kind": "pipe", "cell": Vector2i.ZERO, "dir": 0}]})
	Defs.add_building("t_still", {"class": "t_none", "capacity": 1000, "ports": [{"io": "in", "kind": "pipe", "cell": Vector2i.ZERO, "dir": 2}]})
	Defs.add_building("t_pipe", {"class": "pipe", "height": "low"})
	Defs.add_building("t_valve", {"class": "valve", "height": "low"})
	Defs.add_building("t_tank", {"class": "tank", "capacity": 20})
	Defs.add_building("t_bridge", {"class": "belt_bridge", "height": "low"})
	var pipes := Sim.sys("pipes")

	# Source, corner, machine.
	clear()
	var well := put("t_well", 0, 0)
	for x in range(1, 4):
		put("t_pipe", x, 0)
	for y in range(1, 4):
		put("t_pipe", 3, y)
	var a := still(4, 3)
	well.outbuf = {"t_wet": 100, "t_salt": 5}
	Sim.step(50)
	var n := int(a.inbuf.get("t_wet", 0))
	check(n >= 28 and n <= 31, "about 6 units a second arrive (%d in 5 s)" % n)
	check(int(well.outbuf["t_wet"]) == 100 - n and int(well.outbuf["t_salt"]) == 5, "exactly what left the source, and no solids")
	check(pipes.port_connected(well, 0) and pipes.port_connected(a, 0), "ports connected")
	check(Sim.sys("belts") == null or Sim.sys("belts").port_connected(a, 0), "the belts system passes the question on")

	# A second user shares.
	var b := still(4, 1)
	a.inbuf.clear()
	Sim.step(50)
	check(absi(int(a.inbuf["t_wet"]) - int(b.inbuf["t_wet"])) <= 1, "two machines share fairly")

	# A gap, then a blueprint, then a valve in its place.
	World.remove(World.object_at(o + Vector2i(2, 0)), false)
	n = int(well.outbuf["t_wet"])
	Sim.step(20)
	check(int(well.outbuf["t_wet"]) == n, "a gap stops the flow")
	var valve := World.place("t_valve", o + Vector2i(2, 0))
	Sim.step(1)
	World.finish(valve)
	Sim.step(20)
	check(int(well.outbuf["t_wet"]) < n, "an open valve lets it through")
	check(pipes.actions(valve)[0]["label"] == "Close valve", "offers to close")
	pipes.do_action(valve, "toggle")
	n = int(well.outbuf["t_wet"])
	Sim.step(20)
	check(int(well.outbuf["t_wet"]) == n, "a closed valve stops it")
	pipes.do_action(valve, "toggle")
	Sim.step(20)
	check(int(well.outbuf["t_wet"]) < n, "and open again")

	# Tank.
	clear()
	well = put("t_well", 0, 0)
	put("t_pipe", 1, 0)
	put("t_pipe", 2, 0)
	var tank := put("t_tank", 2, 1)
	well.outbuf = {"t_wet": 30}
	Sim.step(100)
	check(int(tank.inv.get("t_wet", 0)) == 20 and int(well.outbuf["t_wet"]) == 10, "a tank fills to the brim and no further")
	well.outbuf = {"t_oil": 5}
	tank.inv = {"t_wet": 10}
	Sim.step(20)
	check(not tank.inv.has("t_oil"), "a tank holds one fluid")
	well.outbuf = {}
	a = still(3, 0)
	Sim.step(60)
	check(tank.inv.is_empty() and int(a.inbuf["t_wet"]) == 10, "a tank empties into a machine")
	var second := put("t_tank", 1, 1)
	a.inbuf["t_wet"] = 1000
	tank.inv = {"t_wet": 7}
	Sim.step(50)
	check(int(tank.inv["t_wet"]) == 7 and second.inv.is_empty(), "tanks do not pour into each other")

	# Under a belt bridge, and after loading.
	clear()
	well = put("t_well", 0, 0)
	put("t_pipe", 1, 0)
	put("t_bridge", 2, 0, 1)
	put("t_pipe", 3, 0)
	a = still(4, 0)
	well.outbuf = {"t_wet": 20}
	Sim.step(20)
	check(int(a.inbuf.get("t_wet", 0)) > 8, "a pipe runs on below a belt bridge")
	n = int(a.inbuf["t_wet"]) + int(well.outbuf["t_wet"])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	check(World.load_dict(saved), "loads")
	Sim.step(40)
	a = World.object_at(o + Vector2i(4, 0))
	check(int(a.inbuf["t_wet"]) == 20 and n == 20, "all of it arrives after loading")

	# Routes join ports.
	clear()
	well = put("t_well", 0, 0)
	a = still(6, 4)
	var r: Array = pipes.plan_route("t_pipe", well.cell, a.cell, 0)
	check(not r.is_empty() and r[0]["cell"] == o + Vector2i(1, 0) and r[-1]["cell"] == o + Vector2i(5, 4), "a route from output to input")
	for p in r:
		World.place(p["def_id"], p["cell"], p["facing"], p["level"], true)
	well.outbuf = {"t_wet": 6}
	Sim.step(30)
	check(int(a.inbuf.get("t_wet", 0)) == 6, "and it flows")
	clear()
	return fails == 0
