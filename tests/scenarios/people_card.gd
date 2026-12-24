extends "res://tests/scenarios/people_common.gd"
## An astronaut's card on its Story side. --now shows the other side, --low scrolls to the end.


func setup(main: Node) -> void:
	var crew := village(main)
	var a: Array = crew.astronauts
	var who: Object = a[2]
	past(crew, who, [[4, "landed", {}, 1], [5, "first_built", {"thing": "smelter"}, 3], [7, "friend", {"other": a[0].name}, 2],
		[9, "hurt", {"what": "a sprained ankle"}, 1], [11, "well", {"what": "a sprained ankle"}, 2], [12, "land", {"land": "canyons"}, 2],
		[12, "found_first", {"item": "coal"}, 4], [14, "last_part", {"item": "steel beam", "thing": "the tower frame"}, 6],
		[15, "rescuer", {"other": a[1].name}, 7], [16, "shipment", {"n": 2}, 3]])
	crew.bonds.all[crew.bonds.key(who, a[0])] = 0.8
	crew.bonds.all[crew.bonds.key(who, a[1])] = 0.6
	crew.bonds.all[crew.bonds.key(who, a[3])] = -0.6
	Sim.step(20)
	main.hud.alerts.clear()
	main.hud.select_astronaut(who)
	if not main.args.has("now"):
		main.hud.card._person.show_side("story")
	if main.args.has("low"):
		await main.get_tree().create_timer(0.4).timeout
		main.hud.card._scroll.scroll_vertical = 5000
