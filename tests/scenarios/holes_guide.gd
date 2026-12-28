extends "res://tests/scenarios/coach_common.gd"
## The guide when waiting would not help. --show=shut (goods behind a closed store), pallets (the landing parts are used
## up), closed (no store the crew may use) or goals (parts kept for building sites).


func setup(main: Node) -> void:
	var show: String = main.args.get("show", "shut")
	var coach := Sim.sys("coach")
	var f: Object = coach._facts
	var put := func(def_id: String, at: Vector2i) -> Building:
		f.refresh()
		return World.place(def_id, f.free_spot(def_id, at), 0, 0, true)
	reach("0.1" if show == "pallets" else "0.6")
	coach._guide.did["scan"] = true
	Sim.running = false
	var home: Vector2i = World.start_cell
	if show == "pallets":
		for i in 39:
			put.call("pallet", home)
		f.refresh()
		World.place("dig_site", f.deposit_spot("dig_site", "iron_ore"), 0, 0, true)
		reach("0.2")
		hub().inv = {"ration": 24, "drinking_water": 20, "iron_plate": 1}
	else:
		put.call("habitat", home)
		hub().inv = {"ration": 40, "drinking_water": 60}
		var crate: Building = put.call("crate", home + Vector2i(2, 5))
		crate.data["take_only"] = true
		if show == "closed":
			var smelter: Building = put.call("smelter", crate.cell)
			Sim.sys("machines").set_recipe(smelter, "iron_ingot")
			smelter.outbuf["iron_ingot"] = 8
			Sim.sys("crew").work._homeless["iron_ingot"] = World.tick + 100000
		elif show == "goals":
			World.stock_add("iron_plate", 6)
			hub().inv["iron_plate"] = 6
			World.place("smelter", f.free_spot("smelter", home))
			World.place("miner", f.free_spot("smelter", home + Vector2i(5, 0)))
			World.place("water_pump", f.deposit_spot("water_pump", "water"))
			Sim.sys("progress").collect("1.1")
		else:
			crate.data["no_take"] = true
			crate.inv = {"iron_plate": 60}
			World.place("smelter", f.free_spot("smelter", home))
	await frames(main)
	read_all(coach)
	coach._soon()
	if show == "goals":
		Sim.sys("crew").work._rank()
		main.hud.open_sheet("goals")
