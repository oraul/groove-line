extends "res://tests/scenarios/ui_common.gd"
## A deposit card.


func setup(main: Node) -> void:
	base(main)
	main.hud.select_cell(O + Vector2i(-3, 3))
