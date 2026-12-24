extends "res://tests/scenarios/coach_common.gd"
## The elevator page of Goals. --at=N: which section or shipment.


func setup(main: Node) -> void:
	reach("0.6")
	var progress := Sim.sys("progress")
	progress.section = int(main.args.get("at", "1"))
	progress.stage = "build" if progress.section < 5 else "ship"
	await frames(main)
	main.hud.open_sheet("goals")
	main.hud.sheet.show_elevator(true)
