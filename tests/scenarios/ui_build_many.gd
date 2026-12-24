extends "res://tests/scenarios/ui_common.gd"
## The build sheet with a full category.


func setup(main: Node) -> void:
	base(main)
	for i in 14:
		Defs.add_building("t_%d" % i, {"name": ["Cable machine", "Underground belt entrance", "Pump"][i % 3], "category": "belts", "class": ["machine", "belt", "pipe", "foundation"][i % 4],
			"height": ["tall", "low", "low", "floor"][i % 4], "cost": {"iron_plate": 4 + i * 4, "iron_ore": 12, "limestone": 3, "copper_ingot": 1}})
		World.unlock_building("t_%d" % i)
	main.hud.open_sheet("build")
	await settle(main)
	main.hud.sheet.show_category("belts")
