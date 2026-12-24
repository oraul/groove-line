extends "res://tests/scenarios/ui_common.gd"
## A machine with more recipes than fit on its card.


func setup(main: Node) -> void:
	base(main)
	Defs.add_building("t_works", {"name": "Instrument workshop", "class": "machine", "machine": "t_works", "size": Vector2i(3, 3), "desc": "Builds finished instruments from their parts, one recipe at a time."})
	for i in 7:
		Defs.add_recipe("t_%d" % i, {"name": "Instrument %d" % (i + 1), "machine": "t_works", "in": {"iron_plate": 2, "iron_rod": 4, "copper_ingot": 12, "water": 10}, "out": {"iron_ingot": 1}, "time": 7.5})
		World.unlock_recipe("t_%d" % i)
	main.hud.select_building(World.place("t_works", O + Vector2i(1, 4), 0, 0, true))
