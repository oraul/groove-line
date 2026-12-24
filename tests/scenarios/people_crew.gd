extends "res://tests/scenarios/people_common.gd"
## The crew sheet with portraits. --low scrolls down to those who are remembered.


func setup(main: Node) -> void:
	var crew := village(main, 6)
	crew.health.afflict(crew.astronauts[3], "sprained_ankle", "", 0.5)
	grave(crew, "Tomas")
	Sim.step(20)
	main.hud.alerts.clear()
	main.hud.open_sheet("crew")
	if main.args.has("low"):
		await main.get_tree().create_timer(0.4).timeout
		main.hud.sheet._list.get_parent().get_parent().scroll_vertical = 5000
