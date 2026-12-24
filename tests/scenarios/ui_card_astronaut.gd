extends "res://tests/scenarios/ui_common.gd"
## An astronaut card.


func setup(main: Node) -> void:
	base(main)
	stand_in(main, "crew", Crew.new())
	main.hud.select_cell(O + Vector2i(2, 4))
