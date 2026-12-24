extends "res://tests/scenarios/ui_common.gd"
## The elevator part of the goals sheet.


func setup(main: Node) -> void:
	base(main)
	stand_in(main, "progress", Progress.new())
	main.hud.open_sheet("goals")
	main.hud.sheet.show_elevator(true)
