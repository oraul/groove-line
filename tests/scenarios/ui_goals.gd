extends "res://tests/scenarios/ui_common.gd"
## The goals sheet.


func setup(main: Node) -> void:
	base(main)
	World.milestones_done["0.1"] = true
	stand_in(main, "progress", Progress.new())
	main.hud.open_sheet("goals")
