extends "res://tests/scenarios/crewx_common.gd"
## The crew sheet with a waiting arrival, someone injured and someone sick.


func setup(main: Node) -> void:
	var crew := colony(main, 5)
	crew.health.afflict(crew.astronauts[3], "sprained_ankle", "", 0.5)
	crew.health.afflict(crew.astronauts[1], "stomach_bug", "", 0.5)
	crew.astronauts[4].mood = 0.2
	offer(crew)
	main.hud.open_sheet("crew")
