extends "res://tests/scenarios/coach_common.gd"
## The first minutes: --stage=ask (the coach asks for a pallet), fill (ore on the pallet), belt (the coach asks for a
## crate and a belt), belted (a crate fed by a belt).


func setup(main: Node) -> void:
	var coach := Sim.sys("coach")
	var stage: String = main.args.get("stage", "fill")
	reach("0.3" if stage.begins_with("belt") else "0.1")
	read_all(coach)
	await frames(main)
	main.hud.close_dialog()
	var f: Object = coach._facts
	f.refresh()
	var ore: Vector2i = f.deposit_spot("dig_site", "iron_ore")
	main.view.set_focus(Vector2(ore))
	main.view.set_zoom(1.0)
	if stage == "ask":
		return
	var pallet := World.place("pallet", f.free_spot("pallet", ore, 1), 0, 0, true)
	World.insert(pallet, "iron_ore", 13)
	if stage == "fill":
		World.place("dig_site", f.deposit_spot("dig_site", "iron_ore"), 0, 0, true).outbuf = {"iron_ore": 6}
		Sim.step(60)
		if main.args.has("card"):
			main.hud.select_building(pallet)
		return
	World.insert(pallet, "copper_ore", 6)
	var miner := World.place("miner", f.deposit_spot("miner", "iron_ore"), 0, 0, true)
	var smelter := World.place("smelter", f.free_spot("smelter", miner.cell), 0, 0, true)
	Sim.sys("machines").set_recipe(smelter, "iron_ingot")
	if stage == "belt":
		return
	smelter.outbuf = {"iron_ingot": 8}
	smelter.inbuf = {"iron_ore": 8}
	var crate := World.place("crate", f.free_spot("crate", smelter.cell + Vector2i(0, 4)), 0, 0, true)
	for p in Sim.sys("belts").plan_route("belt", smelter.cell, crate.cell, 0):
		World.place(p["def_id"], p["cell"], p["facing"], p["level"], true)
	Sim.step(250)
	main.view.set_focus(crate.centre())
	if main.args.has("card"):
		main.hud.select_building(crate)
