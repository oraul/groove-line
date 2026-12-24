extends "res://tests/scenarios/ui_common.gd"
## The crew sheet.


func setup(main: Node) -> void:
	base(main)
	stand_in(main, "crew", Crew.new())
	main.hud.open_sheet("crew")
