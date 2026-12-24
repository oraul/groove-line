extends "res://tests/scenarios/ui_common.gd"
## The end of the game.


func setup(main: Node) -> void:
	base(main)
	main.hud.show_won()
