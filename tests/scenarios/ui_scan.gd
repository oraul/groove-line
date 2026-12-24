extends "res://tests/scenarios/ui_common.gd"
## The scan sheet.


func setup(main: Node) -> void:
	base(main)
	stand_in(main, "crew", Crew.new())
	stand_in(main, "explore", Explore.new())
	main.hud.open_sheet("scan")
