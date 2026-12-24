extends "res://tests/scenarios/ui_common.gd"
## The main screen with messages.


func setup(main: Node) -> void:
	base(main)
	stand_in(main, "crew", Crew.new())
	World.flags["power_grid"] = true
	stand_in(main, "power", Power.new())
	World.say("crew", "Bo is thirsty and there is no drinking water left in the canteen.", O)
	World.say("line", "The smelter line is blocked.", O)
	World.say("good", "Milestone complete: First machines.")
