extends "res://tests/scenarios/story_common.gd"
## A capsule near the hub, the harp, and a machine in trouble.


func setup(main: Node) -> void:
	await frames(main)
	var events := Sim.sys("events")
	events.drops.send({"iron_plate": 25, "iron_rod": 15})
	var finds := Sim.sys("finds")
	finds.harp = finds._harp_spot()
	var m := World.place("smelter", World.start_cell + Vector2i(-6, 1), 0, 0, true)
	if m != null:
		events.troubles.start(m.id, 0.0, 400.0)
	main.view.set_zoom(0.85)
	main.view.set_focus(Vector2(World.start_cell))
	Sim.step(int(main.args.get("ticks", "10")))
