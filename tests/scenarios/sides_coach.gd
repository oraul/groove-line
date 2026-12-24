extends "res://tests/scenarios/coach_common.gd"
## The coach explains the colours: over the card of a new smelter, or with its outline in hand.


func setup(main: Node) -> void:
	Sim.running = false
	reach("0.2")
	var coach := Sim.sys("coach")
	read_all(coach)
	coach._guide.did["scan"] = true
	main.hud.start_tool("smelter")
	await frames(main, 8)
	coach._step = coach._with_tool(coach.Planner.make("place:smelter", "Build a smelter", "", {"def_id": "smelter"}))
	coach._refresh_card()
	coach._since = -1000.0
