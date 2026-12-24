extends "res://tests/scenarios/people_common.gd"
## Two friends stand together and talk. --bicker for two who do not get on, --answer for the second bubble.


func setup(main: Node) -> void:
	var crew := village(main, 4)
	var o := World.start_cell
	var a: Array = crew.astronauts
	for i in a.size():
		a[i].put_at(Nav.node(o + [Vector2i(0, 5), Vector2i(1, 5), Vector2i(-4, 7), Vector2i(4, 0)][i]))
		a[i].wander_in = 100.0
	a[0].pose = "chat"; a[0].plan = {"with": a[1].name}; a[0].facing = 0
	a[1].pose = "chat"; a[1].plan = {"with": a[0].name}; a[1].facing = 2
	crew.bonds.all[crew.bonds.key(a[0], a[1])] = -0.6 if main.args.has("bicker") else 0.8
	main.hud.alerts.clear()
	main.view.set_focus(Vector2(o) + Vector2(0, 3))
	await main.get_tree().create_timer(0.5).timeout
	crew.talk.talk(a[0], a[1])
	crew.talk.gap = 100.0
	if main.args.has("answer"):
		crew.talk.current["left"] = 0.0
