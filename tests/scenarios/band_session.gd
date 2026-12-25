extends "res://tests/scenarios/band_common.gd"
## An evening at the music circle. --people=N owners play (0: the circle is empty), --night, --stage for the
## bandstand, --card opens the circle's card, --walk shows them on the way with instruments on their backs.


func setup(main: Node) -> void:
	var n := int(main.args.get("people", "4"))
	var b := music(main, maxi(4, roundi(n * 1.5)), n, main.args.has("stage"))
	Sim.time = Sim.DAY * (16.85 if main.args.has("night") else 16.15)
	if main.args.has("walk"):
		Sim.sys("band").sessions.start("called", b)
	elif n > 0:
		play(b)
	else:
		for a in Sim.sys("crew").astronauts:
			a.put_at(Nav.node(World.start_cell + Vector2i(-4, 6) + Vector2i(Sim.sys("crew").astronauts.find(a), 0)))
	if main.args.has("card"):
		main.hud.select_building(b)
