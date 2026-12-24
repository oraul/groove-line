extends "res://tests/scenarios/coach_common.gd"
## An astronaut has collapsed; Show me was tapped.


func setup(main: Node) -> void:
	reach("0.2")
	await frames(main)
	var a: Object = Sim.sys("crew").astronauts[0]
	a.food = 0.4
	a.water = 0.0
	Sim.step(1)
	hub().inv.erase("drinking_water")
	Sim.sys("coach").current()
	Sim.sys("coach").show_me()
