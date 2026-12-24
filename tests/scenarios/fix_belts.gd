extends "res://tests/scenarios/fix_common.gd"
## The pieces of the Belts tab in Build, each with a picture of its own.


func setup(main: Node) -> void:
	ground(main)
	main.hud.open_sheet("build")
	await settle(main)
	main.hud.sheet.show_category(Defs.buildings["splitter"]["category"])
