extends "res://tests/scenarios/ui_common.gd"
## How to play.


func setup(main: Node) -> void:
	base(main)
	main.hud.show_menu()
	main.hud.show_help()
