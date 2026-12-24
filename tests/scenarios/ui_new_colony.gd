extends "res://tests/scenarios/ui_common.gd"
## The second question before starting over.


func setup(main: Node) -> void:
	base(main)
	main.hud.show_menu()
	main.hud.dialog._ask_new(2)
