extends "res://tests/scenarios/coach_common.gd"
## Goals while a milestone is being collected. --show=none: nothing is started, --show=hub: the card of the hub,
## --at=ID: which milestone (1.4), --last=ID: the last one reached (1.1).


func setup(main: Node) -> void:
	main.hud.close_dialog()
	reach(main.args.get("last", "1.1"))
	read_all(Sim.sys("coach"))
	var progress := Sim.sys("progress")
	var at: String = main.args.get("at", "1.4")
	var cost: Dictionary = Defs.milestones[at]["cost"]
	for k in cost:
		preload("res://tests/play/depot.gd").give(k, int(cost[k]) / 2)
	var show: String = main.args.get("show", "")
	if show != "none":
		progress.collect(at)
		var i := 0
		for k in cost:
			World.insert(hub(), k, int(cost[k]) if i == 1 else int(cost[k]) / 3)
			i += 1
	await frames(main)
	main.hud.alerts.clear()
	if show == "hub":
		main.hud.select_building(hub())
	else:
		main.hud.open_sheet("goals")
