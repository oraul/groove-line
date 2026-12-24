extends "res://tests/scenarios/people_common.gd"
## What the crew does without work: sitting (seen from every side), stretching, looking at the tower, talking.


func setup(main: Node) -> void:
	var crew := village(main, 8)
	var o := World.start_cell
	World.place("elevator", o + Vector2i(5, -6), 0, 0, true)
	Sim.sys("progress").section = 2
	var a: Array = crew.astronauts
	var spots := [Vector2i(-1, 3), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(-2, 5), Vector2i(-1, 5), Vector2i(1, 5), Vector2i(3, 0)]
	for i in a.size():
		a[i].put_at(Nav.node(o + spots[i]))
		a[i].wander_in = 100.0
		a[i].facing = i & 3
		a[i].pose = "sit"
	a[4].pose = "chat"; a[4].facing = 0; a[4].plan = {"with": a[5].name}
	a[5].pose = "chat"; a[5].facing = 2; a[5].plan = {"with": a[4].name}
	a[6].pose = "stretch"
	a[7].pose = "look"; a[7].facing = 3
	main.hud.alerts.clear()
	main.view.set_zoom(1.0)
	main.view.set_focus(Vector2(o) + Vector2(1, 3))
	crew.talk.gap = 100.0
