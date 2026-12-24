extends "res://tests/scenarios/story_common.gd"
## Someone found at a beacon while every bed is taken. --view=harp shows the last page of the old log instead.


func setup(main: Node) -> void:
	await frames(main)
	if main.args.get("view", "") == "harp":
		for i in 5:
			visit(nth("ruin", i))
			Sim.sys("finds").fresh.resize(1)
		main.hud.get_meta("story").go_to_site(nth("ruin", 4)["id"])
		return
	Sim.sys("finds").add_beacon()
	look_at(main, nth("beacon"))
	visit(nth("beacon"))
