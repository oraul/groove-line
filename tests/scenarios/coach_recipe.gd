extends "res://tests/scenarios/coach_common.gd"
## A smelter without a recipe; Show me opened its card.


func setup(main: Node) -> void:
	reach("0.2")
	read_all(Sim.sys("coach"))
	await frames(main)
	var coach := Sim.sys("coach")
	coach._guide.did["scan"] = true
	World.place("miner", coach.current()["target_cell"], 0, 0, true)
	Sim.step(1)
	World.place("smelter", coach.current()["target_cell"], 0, 0, true)
	coach.current()
	coach.show_me()
