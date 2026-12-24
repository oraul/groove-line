extends "res://tests/scenarios/fix_common.gd"
## A splitter about to go into a belt, or with --better a faster belt over the whole line.


func setup(main: Node) -> void:
	ground(main)
	line(false)
	Sim.step(300)
	Sim.set_speed(0)
	for item in ["iron_plate", "iron_rod", "steel_plate", "steel_beam", "copper_wire"]:
		World.stock_add(item, 50)
	put("hub", -4, 5)
	for item in Defs.items:
		if not World.is_fluid(item):
			World.stock_add(item, 20)
	if main.args.has("better"):
		main.hud.start_tool("belt_2")
		main.hud.tool_tap(O + Vector2i(1, 0))
		main.hud.tool_tap(O + Vector2i(4, 0))
	else:
		main.hud.start_tool("splitter")
		main.hud.tool_tap(O + Vector2i(3, 0))
	night(main)
