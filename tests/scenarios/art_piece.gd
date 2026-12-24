extends RefCounted
## One piece in all four facings on open ground, with belts, a machine and an astronaut beside it, to judge a new
## picture in the game: --piece=ID (smelter), --turn=N, --zoom=Z, --floor=1 for foundations that show the
## footprint, --part=0..1 for the time of day, --work=1 to show the pieces at work.

func setup(main: Node) -> void:
	var id: String = main.args.get("piece", "smelter")
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.decor.clear()
	World.deposits.clear()
	for k in World.buildings.keys():
		World.remove(World.buildings[k], false)
	main.view.reload()
	main.view.turn(int(main.args.get("turn", "0")))
	var def: Dictionary = Defs.buildings[id]
	var mid := World.start_cell
	var gap := maxi(def["size"].x, def["size"].y) + 2
	for f in 4:
		var c := mid + Vector2i(f % 2, f / 2) * gap - Vector2i(gap, gap) / 2
		if def.has("needs_deposit"):
			for cell in Iso.cells(c, def["size"], f):
				World.deposits[cell] = {"item": def["needs_deposit"][0], "quality": 1, "found": true, "quality_known": true}
		if main.args.has("floor") and def["height"] != "floor":
			for cell in Iso.cells(c, def["size"], f):
				World.place("foundation", cell, 0, 0, true)
		World.place(id, c, f, int(def["params"].get("level", 0)), true)
	for i in 7:
		World.place("belt", mid + Vector2i(i - 3, gap + 1), 0, 0, true)
	World.place("constructor", mid + Vector2i(gap + 1, 0), 0, 0, true)
	World.place("habitat", mid + Vector2i(-gap - 2, 0), 0, 0, true)
	if main.args.has("part"):
		Sim.time = (3.0 + float(main.args["part"])) * Sim.DAY
	else:
		Sim.time = 0.3 * Sim.DAY
	if main.args.has("work"):
		# Machines get their first recipe and enough to work on for the whole picture.
		var machines: Node = Sim.sys("machines")
		for k in World.buildings:
			var b: Building = World.buildings[k]
			if b.def_id != id or machines == null:
				continue
			var can: Array = Defs.recipes_for(b.def.get("machine", ""))
			if can.is_empty():
				continue
			World.unlocked_recipes[can[0]] = true
			machines.set_recipe(b, can[0])
			for item in Defs.recipes[can[0]]["in"]:
				World.insert(b, item, 20)
	main.view.set_focus(Vector2(mid))
	main.view.set_zoom(float(main.args.get("zoom", "1.0")))
	if main.hud != null:
		main.hud.visible = false
