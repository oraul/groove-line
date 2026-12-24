extends "res://tests/scenarios/coach_common.gd"
## The belt in hand with the start of the line marked.


func setup(main: Node) -> void:
	reach("0.3")
	read_all(Sim.sys("coach"))
	await frames(main)
	var coach := Sim.sys("coach")
	World.place("miner", coach._facts.deposit_spot("miner", "iron_ore"), 0, 0, true)
	Sim.step(1)
	var s := World.place("smelter", coach._facts.free_spot("smelter", World.of_class("miner")[0].cell), 0, 0, true)
	Sim.sys("machines").set_recipe(s, "iron_ingot")
	preload("res://tests/play/depot.gd").give("iron_ingot", 20)
	coach.current()
	main.hud.start_tool("belt")
