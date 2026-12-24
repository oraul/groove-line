extends "res://tests/scenarios/coach_common.gd"
## The card that explains the sides once the first smelter is planned.


func setup(main: Node) -> void:
	Sim.running = false
	reach("0.2")
	var coach := Sim.sys("coach")
	read_all(coach)
	coach.seen.erase("sides")
	World.place("smelter", coach._facts.free_spot("smelter", coach._facts.home()))
	coach._explain_wait = 0.0
	await frames(main, 8)
