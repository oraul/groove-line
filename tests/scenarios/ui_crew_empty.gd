extends "res://tests/scenarios/ui_common.gd"
## The crew sheet without anyone.


func setup(main: Node) -> void:
	base(main)
	stand_in(main, "crew", Node.new())
	main.hud.open_sheet("crew")
