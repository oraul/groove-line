extends "res://tests/scenarios/fix_common.gd"
## The card of something at work with Help, Move and Copy. --what=smelter, miner, box or plan; --taps=N taps on Help first.


func setup(main: Node) -> void:
	ground(main)
	var what: String = main.args.get("what", "smelter")
	var s := line(what == "full")
	if what == "full":
		s = World.object_at(O + Vector2i(5, 0))
	Sim.step(300)
	Sim.set_speed(int(main.args.get("speed", "1")))
	match what:
		"miner": s = World.object_at(O + Vector2i(-5, 0))
		"box": s = World.object_at(O + Vector2i(5, 0))
		"plan": s = World.place("smelter", O + Vector2i(0, 4))
	main.hud.alerts.clear()
	main.hud.select_building(s)
	await main.get_tree().create_timer(0.6).timeout
	for i in int(main.args.get("taps", "0")):
		await main.get_tree().create_timer(0.25).timeout
		main.hud.card._help.tap()
