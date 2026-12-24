extends "res://tests/scenarios/sides_common.gd"
## Built machines with their pads; one belt line is connected, so its pads are gone.

var turn := 0


func setup(main: Node) -> void:
	plain(main, 0.8, turn)
	put("miner", -4, -3)
	for x in range(-3, 0):
		put("belt", x, -3)
	put("smelter", 0, -3).recipe = "iron_ingot"
	put("smelter", 3, -3, 1).recipe = "iron_ingot"
	put("assembler", -4, 1)
	put("refinery", 0, 1)
	put("manufacturer", 4, 1)
	put("crate", -3, 5)
	put("coal_generator", 0, 5)
	put("water_tank", 4, 5)
	put("splitter", 3, -6)
	put("constructor", 0, -6, 2)
