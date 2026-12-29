extends "res://tests/scenarios/fix_common.gd"
## The card of a store and how far the crew carries. --what=pallet, crate, in, through or shut; --filter; --what=reach
## shows a machine.


func setup(main: Node) -> void:
	var what: String = main.args.get("what", "crate")
	ground(main, 0.36 if what == "reach" else 1.0)
	var b: Building
	if what == "reach":
		b = put("constructor", 0, 0)
		Sim.sys("machines").set_recipe(b, "iron_plate")
		put("container", 8, 3)
		put("container", -9, 12)
	else:
		b = put("pallet" if what == "pallet" else "crate", 0, 0)
		World.insert(b, "iron_plate", 12)
	if what in ["in", "through"]:
		put("miner", -4, 0)
		for x in range(-3, 0):
			put("belt", x, 0)
	if what == "through":
		for x in range(1, 4):
			put("belt", x, 0)
		put("crate", 4, 0)
	if main.args.has("filter"):
		World.set_filter(b, ["iron_ore", "iron_plate"])
	if what == "shut":
		World.set_belts_only(b, true)
	Sim.step(150)
	Sim.set_speed(0)
	main.hud.select_building(b)
