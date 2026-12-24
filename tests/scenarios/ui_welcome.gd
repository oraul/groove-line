extends "res://tests/scenarios/ui_common.gd"
## The first thing a new player sees.


func setup(main: Node) -> void:
	base(main)
	main.hud.show_welcome()
