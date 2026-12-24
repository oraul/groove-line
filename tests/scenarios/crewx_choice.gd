extends "res://tests/scenarios/crewx_common.gd"
## The choice between two candidates. --blocked: there is no bed any more.


func setup(main: Node) -> void:
	var crew := colony(main)
	if main.args.has("blocked"):
		for i in 2:
			crew.spawn(World.start_cell + Vector2i(i, 5))
	offer(crew)
	if main.args.has("long"):
		crew.candidates[0].traits = ["pathfinder", "two_left_hands", "gloomy"]
		crew.candidates[1].traits = ["music_lover", "medic", "homesick"]
