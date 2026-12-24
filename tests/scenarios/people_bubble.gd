extends "res://tests/scenarios/people_common.gd"
## Somebody says something. --say=TEXT (or --say=tune), --zoom=N, --edge puts them at the edge of the screen, --live
## leaves it to chance.


func setup(main: Node) -> void:
	var crew := village(main)
	var o := World.start_cell
	var a: Array = crew.astronauts
	for i in a.size():
		a[i].put_at(Nav.node(o + [Vector2i(-1, 4), Vector2i(3, 3), Vector2i(-3, 2), Vector2i(1, 6), Vector2i(5, 1)][i]))
		a[i].wander_in = 100.0
	a[1].carry = {"iron_plate": 3}
	main.hud.alerts.clear()
	main.view.set_zoom(float(main.args.get("zoom", "0.8")))
	main.view.set_focus(Vector2(o) + (Vector2(1.9, 1.1) if main.args.has("edge") else Vector2(1, 3)))
	# The panels find their places first.
	await main.get_tree().create_timer(0.5).timeout
	if not main.args.has("live"):
		var text: String = main.args.get("say", "Where do you want it?")
		say(crew, a[0 if main.args.has("edge") else 1], crew.Chatter.TUNE if text == "tune" else text)
	else:
		crew.talk.gap = 0.0
