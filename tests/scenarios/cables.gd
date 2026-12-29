extends "res://tests/scenarios/ui_common.gd"
## Two generators, junction boxes, buried cables, five machines and one that no cable reaches. --show= opens something:
## machine, dark, generator, box, belt (close by, where cables run under belts), ghost (a cable being laid),
## swap (a box over a cable), build, connect (the way for the dark machine), connected (after one more tap), more (two more
## dark machines, one of them on its card), all (the way for all three), onto (a cable that ends on another one), move (a
## machine with a cable being moved). --poor leaves the parts out. --night is after dark, --bare lays nothing (then --show=ghost starts at a generator).

const Cards := {"machine": Vector2i(4, -5), "dark": Vector2i(8, 6), "generator": Vector2i(-6, -5), "box": Vector2i(0, -3)}


func setup(main: Node) -> void:
	base(main)
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	World.deposits.clear()
	main.view.things_changed()
	World.flags["power_grid"] = true
	World.place(first_of(["hub"]), O + Vector2i(-7, 5), 0, 0, true)
	World.place("canteen", O + Vector2i(-9, 10), 0, 0, true).inv = {"ration": 60, "drinking_water": 60}
	World.place("warehouse", O + Vector2i(5, -9), 0, 0, true)
	for item in ["copper_ingot", "iron_rod", "copper_plate"]:
		World.stock_add(item, 60)
	for c in [Vector2i(-6, -5), Vector2i(-6, 0)]:
		World.place("coal_generator", O + c, 0, 0, true).inv["coal"] = 8
	for c in [Vector2i(4, -5), Vector2i(8, -5), Vector2i(4, 0), Vector2i(8, 0), Vector2i(2, 5), Vector2i(8, 6)]:
		var b := World.place("smelter", O + c, 0, 0, true)
		Sim.sys("machines").set_recipe(b, "iron_ingot")
		b.inbuf["iron_ore"] = 60
	for c in [Vector2i(0, -3), Vector2i(0, 2)]:
		World.place("power_pole", O + c, 0, 0, true)
	if not main.args.has("bare"):
		for ends in [[Vector2i(-6, -5), Vector2i(0, -3)], [Vector2i(-6, 0), Vector2i(0, 2)], [Vector2i(0, -3), Vector2i(0, 2)],
				[Vector2i(0, -3), Vector2i(4, -5)], [Vector2i(0, 2), Vector2i(4, 0)], [Vector2i(0, 2), Vector2i(2, 5)]]:
			_lay(O + ends[0], O + ends[1])
		for c in [Vector2i(8, -5), Vector2i(8, 0)]:
			_reach(World.object_at(O + c))
	# A line of belts across everything, with goods on it.
	for y in range(-7, 9):
		var b := World.place("belt", O + Vector2i(-2, y), 1, 0, true)
		if b != null:
			b.data["items"] = [["iron_plate" if y & 1 else "copper_ingot", 0.5, 0, 0.0]]
	main.view.set_focus(Vector2(O) + Vector2(-1.5, -1.5))
	main.view.set_zoom(float(main.args.get("zoom", "0.62")))
	Sim.step(25)
	if main.args.has("night"):
		preload("res://tests/scenarios/weather_base.gd").set_part(0.85)
	# The first word of the coach is not what this is about.
	preload("res://tests/scenarios/coach_common.gd").read_all(Sim.sys("coach"))
	var hud: Control = main.hud
	var show: String = main.args.get("show", "")
	if Cards.has(show):
		hud.select_building(World.object_at(O + Cards[show]))
	elif show == "belt":
		main.view.set_focus(Vector2(O) + Vector2(-2, -2))
		main.view.set_zoom(1.3)
	elif show == "ghost":
		hud.start_tool("cable")
		hud.tool_tap(O + Vector2i(-6, -5))
		hud.tool_tap(O + (Vector2i(4, -5) if main.args.has("bare") else Vector2i(8, 6)))
	elif show == "swap":
		var way: Dictionary = Sim.sys("power").way_to(World.object_at(O + Vector2i(8, 6)))
		hud.start_tool("power_pole")
		hud.tool_tap(way["box"] if way["box"].x >= 0 else World.of_class("cable")[4].cell)
	elif show in ["connect", "connected", "more", "all"]:
		if main.args.has("poor"):
			for b in World.of_class("storage"):
				b.inv.clear()
		if show in ["more", "all"]:
			for c in [Vector2i(-3, 9), Vector2i(12, 2)]:
				Sim.sys("machines").set_recipe(World.place("smelter", O + c, 0, 0, true), "iron_ingot")
			Sim.step(11)
		var dark := World.object_at(O + Cards["dark"])
		hud.select_building(dark)
		if show != "more":
			Sim.sys("power").do_action(dark, "connect_all" if show == "all" else "connect")
		if show == "connected":
			hud.tool_confirm()
	elif show == "onto":
		hud.start_tool("cable")
		hud.tool_tap(O + Cards["dark"])
		var on: Array = World.of_class("cable").filter(func(b: Building) -> bool: return not Sim.sys("power").is_end(b) and World.object_at(b.cell) == null and b.cell.y >= O.y + 1)
		hud.tool_tap(on[-1].cell)
	elif show == "move":
		hud.start_move(World.object_at(O + Vector2i(8, 0)))
		hud.tool_move(Vector2(O) + Vector2(12, 4))
	elif show == "build":
		hud.show_piece("cable")


func _lay(from: Vector2i, to: Vector2i) -> void:
	var line: Array = Sim.sys("belts").plan_route("cable", from, to, 0)
	Sim.sys("power").lay(line, true)


## As the coach would have it: a box where a cable has to split, then the cable.
func _reach(b: Building) -> void:
	var way: Dictionary = Sim.sys("power").way_to(b)
	if way.is_empty():
		return
	if way["box"].x >= 0:
		World.remove(World.buried_at(way["box"]), false)
		World.place("power_pole", way["box"], 0, 0, true)
	if not way["path"].is_empty():
		_lay(way["from"], b.cell)
