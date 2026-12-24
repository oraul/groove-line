extends "res://tests/scenarios/crewx_common.gd"
## The card of an astronaut with three traits, an injury and an illness. --plain shows a healthy one.


func setup(main: Node) -> void:
	var crew := colony(main)
	var a: Object = crew.astronauts[2]
	a.traits = ["pathfinder", "music_lover", "two_left_hands"]
	a.skills = {"building": 2.4, "hauling": 6.1, "scouting": 8.0, "medicine": 0.5}
	a.changed()
	a.ate = "meal"
	a.slept = true
	crew.cheer_left = Sim.DAY
	if not main.args.has("plain"):
		crew.health.afflict(a, "sprained_ankle", "", 0.5)
		crew.health.afflict(a, "stomach_bug", "", 0.65)
		World.place("still", World.start_cell + Vector2i(6, -4), 0, 0, true)
	Sim.step(10)
	main.hud.select_astronaut(a)
	main.hud.card._person.explain("pathfinder")
