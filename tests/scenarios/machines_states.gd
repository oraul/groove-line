extends RefCounted
## Machines in every state with their signs, a small power network, and machines without power.
## Rows from the top: working, starved, blocked, no recipe; then a miner and the powered row.

func setup(main: Node) -> void:
	Defs.add_item("t_ore", {"name": "Ore", "color": Color("8a5a4a"), "shape": "ore"})
	Defs.add_item("t_ingot", {"name": "Ingot", "color": Color("d98a4a"), "shape": "ingot"})
	Defs.add_item("t_plate", {"name": "Plate", "color": Color("a9b2bc"), "shape": "plate"})
	Defs.add_recipe("t_a", {"machine": "t_m", "in": {"t_ore": 1}, "out": {"t_ingot": 1}, "time": 20.0})
	Defs.add_recipe("t_b", {"machine": "t_m", "in": {"t_ingot": 1}, "out": {"t_plate": 1}, "time": 20.0})
	World.unlocked_recipes["t_a"] = true
	World.unlocked_recipes["t_b"] = true
	Defs.add_building("t_m", {"class": "machine", "machine": "t_m", "sprite": "machine_generator", "capacity": 10, "power": 5.0})
	Defs.add_building("t_dig", {"class": "miner", "sprite": "machine_barrel", "needs_deposit": ["t_ore"], "params": {"rate": 0.5}})
	Defs.add_building("t_radar", {"class": "radar", "sprite": "satelliteDish", "power": 5.0})
	Defs.add_building("t_sun", {"class": "generator", "gen": 40.0, "sprite": "machine_generatorLarge"})
	Defs.add_building("t_pole", {"class": "pole", "height": "low"})
	Defs.add_building("t_switch", {"class": "switch", "height": "low"})
	World.flags["power_grid"] = true
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	World.deposits.clear()
	World.decor.clear()
	World.terrain.fill(World.T.GROUND)
	var o := World.start_cell
	World.reveal(o, 14)
	World.deposits[o + Vector2i(-2, 3)] = {"item": "t_ore", "quality": 2, "found": true, "quality_known": true}
	main.view.things_changed()
	World.place("t_sun", o + Vector2i(-4, -2), 0, 0, true)
	World.place("t_pole", o + Vector2i(-2, -2), 0, 0, true)
	World.place("t_pole", o + Vector2i(2, -2), 0, 0, true)
	World.place("t_switch", o + Vector2i(2, 3), 0, 0, true)
	World.place("t_dig", o + Vector2i(-2, 3), 0, 0, true)
	var sys := Sim.sys("machines")
	var spots := {"work": Vector2i(-2, 0), "starved": Vector2i(0, 0), "blocked": Vector2i(2, 0), "none": Vector2i(4, 0),
		"slow": Vector2i(1, 7), "slow_starved": Vector2i(-2, 7)}
	for k in spots:
		var b := World.place("t_m", o + spots[k], 0, 0, true)
		if k == "none":
			continue
		sys.set_recipe(b, "t_a")
		if k == "blocked":
			b.outbuf["t_ingot"] = 3
		if k == "work" or k == "slow":
			World.insert(b, "t_ore", 5)
	World.place("t_radar", o + Vector2i(4, 7), 0, 0, true)
	for k in ["work", "blocked"]:
		var at: Vector2i = o + Vector2i(-2 if k == "work" else 2, -2)
		Sim.sys("power").lay(Sim.sys("belts").plan_route("cable", at, o + spots[k], 0), true)
	Sim.sys("power").lay(Sim.sys("belts").plan_route("cable", o + Vector2i(-4, -2), o + Vector2i(-2, -2), 0), true)
	Sim.sys("power").lay(Sim.sys("belts").plan_route("cable", o + Vector2i(-2, -2), o + Vector2i(2, -2), 0), true)
	Sim.step(20)
	for id in World.buildings:
		var b: Building = World.buildings[id]
		print(b.def_id, " ", b.cell - o, ": ", (sys.describe(b) + Sim.sys("power").describe(b)).replace("\n", " "))
	main.view.set_focus(Vector2(o) + Vector2(0.5, 2.5))
	main.view.set_zoom(float(main.args.get("zoom", "0.8")))
	main.view.turn(int(main.args.get("rot", "0")))
