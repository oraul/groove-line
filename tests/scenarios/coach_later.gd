extends "res://tests/scenarios/coach_common.gd"
## A step of the first elevator order in the workshop tier.


func setup(main: Node) -> void:
	reach("1.6")
	read_all(Sim.sys("coach"))
	await frames(main)
	World.place("elevator", World.start_cell + Vector2i(-7, 3), 0, 0, true)
	preload("res://tests/play/depot.gd").give("iron_plate", 60)
	preload("res://tests/play/depot.gd").give("iron_rod", 40)
	World.say("good", "Milestone reached: Stockroom.")
	World.say("stock", "Storage is almost full.")
