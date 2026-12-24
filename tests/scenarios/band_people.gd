extends "res://tests/scenarios/band_common.gd"
## The card of someone who owns a violin, or with --wish of someone who longs for one (--stock: storage has the
## last two), with --story its other side; with --choice the two candidates and what they play.


func setup(main: Node) -> void:
	music(main, 5, 3)
	var crew := Sim.sys("crew")
	if main.args.has("choice"):
		offer(crew)
		wish(crew.candidates[0], "violin")
		wish(crew.candidates[1], "electric_guitar")
		return
	var a: Object = crew.astronauts[4 if main.args.has("wish") else 0]
	if main.args.has("wish"):
		wish(a, "violin")
		if main.args.has("stock"):
			World.stock_add("violin", 2)
	else:
		a.sessions = 12
		past(crew, a, [[4, "landed", {}, 1]])
		crew.remember(a, "Took home a violin of their own.", 4)
	Sim.step(20)
	main.hud.select_astronaut(a)
	if main.args.has("story"):
		main.hud.card._person.show_side("story")
