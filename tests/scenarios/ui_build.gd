extends "res://tests/scenarios/ui_common.gd"
## The build sheet.


func setup(main: Node) -> void:
	base(main)
	main.hud.open_sheet("build")
	await settle(main)
	main.hud.sheet.show_category(Defs.buildings[first_of(["machine"], true)]["category"])
