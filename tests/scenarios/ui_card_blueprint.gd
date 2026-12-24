extends "res://tests/scenarios/ui_common.gd"
## The card of a blueprint.


func setup(main: Node) -> void:
	base(main)
	stand_in(main, "crew", Crew.new())
	main.hud.select_building(World.object_at(O + Vector2i(4, 3)))
