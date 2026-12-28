extends "res://tests/scenarios/coach_common.gd"
## The lessons about water and shelter: --at=pump|still|pipe|canteen|house, or --explain=inside|canteen|low_water.


func setup(main: Node) -> void:
	main.hud.close_dialog()
	var coach := Sim.sys("coach")
	reach("0.3")
	var progress := Sim.sys("progress")
	var at: String = main.args.get("at", "")
	reach("0.5" if at == "house" else "0.4")
	for item in ["iron_ingot", "copper_ingot"]:
		preload("res://tests/play/depot.gd").give(item, 80)
	read_all(coach)
	coach._guide.did["scan"] = true
	await frames(main)
	var want: String = {"pump": "miner", "still": "machine", "pipe": "pipe", "canteen": "canteen", "house": "habitat"}.get(at, "")
	for i in 40:
		var s: Dictionary = coach.current()
		var cls: String = Defs.buildings.get(s["def_id"], {}).get("class", "")
		print("%s | %s | %s | %s" % [s["id"], s["title"], s["text"], s["hint"]])
		if want != "" and cls == want and (cls != "miner" or Defs.buildings[s["def_id"]]["needs_deposit"].has("water")):
			if s["target_cell"].x >= 0:
				main.view.set_focus(Vector2(s["target_cell"]))
			break
		if s["id"].begins_with("start:"):
			if not progress.buy(s["id"].trim_prefix("start:")):
				break
		elif not s["ends"].is_empty():
			for r in Sim.sys("belts").plan_route(s["def_id"], s["ends"][0], s["ends"][1], 0):
				World.place(r["def_id"], r["cell"], r["facing"], r["level"])
		elif s["id"].begins_with("recipe:"):
			Sim.sys("machines").set_recipe(World.buildings[s["building"]], coach._facts.recipe_for(s["item"]))
		elif s["def_id"] != "" and s["target_cell"].x >= 0:
			World.place(s["def_id"], s["target_cell"])
		else:
			break
		finish_all()
		main.hud.alerts.clear()
		coach.seen["sides"] = true
	if main.args.has("explain"):
		var id: String = main.args["explain"]
		var a: Object = Sim.sys("crew").astronauts[0]
		if id == "low_water":
			for b in World.of_class("hub"):
				b.inv["drinking_water"] = 2
		elif id == "inside":
			a.water = 0.3
			for i in 200:
				Sim.step(1)
				if a.inside != 0:
					break
		coach.seen.erase(id)
		coach._explain_wait = 0.0
	main.hud.alerts.clear()
	if main.args.has("press"):
		coach.show_me()
