extends "res://tests/scenarios/coach_common.gd"
## A one-time explanation.


func setup(main: Node) -> void:
	reach("0.1")
	await frames(main)
	World.place("dig_site", Sim.sys("coach").current()["target_cell"])
	Sim.sys("coach")._explain_wait = 0.0
	World.say("good", "Milestone reached: Hub.")
