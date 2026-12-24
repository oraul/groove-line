extends "res://tests/scenarios/story_common.gd"
## The journal after some walking. --tab=log for the log.


func setup(main: Node) -> void:
	var finds := Sim.sys("finds")
	parts()
	await frames(main)
	for e in [["lander", 0], ["probe", 0], ["lookout", 0], ["ruin", 0], ["cave", 1]]:
		visit(nth(e[0], e[1]))
	finds.decide(nth("probe")["id"], "repair")
	look_at(main, nth("rover"))
	look_at(main, nth("garden"))
	var events := Sim.sys("events")
	Sim.sys("progress").shipment_sent.emit(0)
	events.trigger("m_tune")
	events.choose(0)
	finds.fresh.clear()
	events.radio.clear()
	await frames(main)
	main.hud.get_meta("story").open_journal(main.args.get("tab", "finds"))
