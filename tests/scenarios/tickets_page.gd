extends "res://tests/scenarios/coach_common.gd"
## The page of tickets, with a crusher and a few tickets earned.


func setup(main: Node) -> void:
	reach("1.6")
	await frames(main)
	read_all(Sim.sys("coach"))
	World.place("crusher", Sim.sys("coach")._facts.free_spot("crusher", World.start_cell), 0, 0, true)
	var tickets := Sim.sys("tickets")
	tickets.add(int(main.args.get("tickets", 3)))
	tickets.points = 40.0
	main.hud.open_sheet("tickets")
