extends "res://tests/scenarios/ui_common.gd"
## The first piano is finished. --page=1 shows the page of instruments instead.


func setup(main: Node) -> void:
	base(main)
	for i in Sim.sys("crew").astronauts.size():
		Sim.sys("crew").astronauts[i].put_at(World.idx(O + Vector2i(9 + i * 2, 13)))
	var progress := Sim.sys("progress")
	var firsts := Sim.sys("firsts")
	Sim.time = 11.4 * Sim.DAY
	# Nobody has anything to say meanwhile.
	var events := Sim.sys("events")
	events._next = 1e9
	events._next_chat = 1e9
	await settle(main)
	if main.args.has("page"):
		var ids: Array = firsts.items()
		for i in ids.size():
			if i % 3 != 2:
				firsts._made[ids[i]] = {"day": 2 + i, "n": 3 + i * 7}
		progress.shipment_sent.emit(0)
		main.hud.get_meta("story").open_journal("instruments")
		return
	var b := World.place("luthier_bench", O + Vector2i(10, 10), 0, 0, true)
	Sim.step(1)
	var machines := Sim.sys("machines")
	machines.set_recipe(b, "piano")
	b.inbuf = Defs.recipes["piano"]["in"].duplicate()
	Sim.step(1)
	b.data["prog"] = float(Defs.recipes["piano"]["time"]) - 0.5
