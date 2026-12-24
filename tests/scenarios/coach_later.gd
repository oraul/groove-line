extends "res://tests/scenarios/coach_common.gd"
## A step of the first elevator order in the workshop tier.


func setup(main: Node) -> void:
	reach("1.6")
	read_all(Sim.sys("coach"))
	await frames(main)
	World.place("elevator", World.start_cell + Vector2i(-7, 3), 0, 0, true)
	World.stock_add("iron_plate", 60)
	World.stock_add("iron_rod", 40)
	World.say("good", "Milestone reached: Stockroom.")
	World.say("stock", "Storage is almost full.")
