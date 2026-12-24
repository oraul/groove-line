extends "res://tests/scenarios/roles_common.gd"
## The explanation when gear can be made for the first time.


func setup(main: Node) -> void:
	roles(main, 4, false)
	var coach: Node = Sim.sys("coach")
	coach.seen.erase("gear")
	coach._explain_wait = 0.0
	coach.collapsed = false
	Sim.sys("events").process_mode = Node.PROCESS_MODE_DISABLED
	Sim.running = false
	main.hud.alerts.clear()
