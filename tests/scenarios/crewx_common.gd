extends RefCounted
## Shared pieces for the scenarios about traits, health, mood and arrivals: a small colony on clear ground.

const Nav := preload("res://src/systems/crew/nav.gd")
const Common := preload("res://tests/scenarios/coach_common.gd")


static func colony(main: Node, crew_size: int = 4) -> Node:
	var crew := Sim.sys("crew")
	main.hud.close_dialog()
	Common.reach("0.6")
	Common.read_all(Sim.sys("coach"))
	var o := World.start_cell
	for y in range(-12, 13):
		for x in range(-12, 13):
			var c := o + Vector2i(x, y)
			if World.object_at(c) == null:
				World.terrain[World.idx(c)] = World.T.GROUND
				World.decor.erase(c)
	World.reveal(o, 14)
	main.view.reload()
	World.place("habitat", o + Vector2i(-6, 1), 0, 0, true)
	World.place("habitat", o + Vector2i(-6, 4), 0, 0, true)
	World.place("canteen", o + Vector2i(-2, 5), 0, 0, true)
	World.place("landing_pad", o + Vector2i(4, 4), 0, 0, true)
	for item in ["ration", "drinking_water"]:
		preload("res://tests/play/depot.gd").give(item, 60)
	while crew.astronauts.size() < crew_size:
		var a: Object = crew.spawn(o + Vector2i(crew.astronauts.size() - 3, 4))
		crew.recruits.shape(a)
	main.view.set_focus(Vector2(o) + Vector2(0, 2))
	return crew


static func offer(crew: Node) -> void:
	crew.candidates = crew.recruits.pair()
	crew.candidates_ready.emit(crew.candidates)
