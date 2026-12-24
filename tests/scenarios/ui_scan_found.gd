extends "res://tests/scenarios/ui_common.gd"
## Arrows towards finds that are off screen.


func setup(main: Node) -> void:
	base(main)
	stand_in(main, "crew", Crew.new())
	stand_in(main, "explore", Explore.new())
	main.hud.scan_for("copper_ore")
