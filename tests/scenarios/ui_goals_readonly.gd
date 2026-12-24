extends "res://tests/scenarios/ui_common.gd"
## The goals sheet without the progress system.


func setup(main: Node) -> void:
	base(main)
	stand_in(main, "progress", Node.new())
	Sim._by_name.erase("progress")
	main.hud.open_sheet("goals")
