extends "res://tests/scenarios/story_common.gd"
## Discoveries: where they are put, how they are spotted, what they give and that all of it survives a save.

const SEEDS := [1, 2, 3, 7, 42, 987654321]
const Depot := preload("res://tests/play/depot.gd")
var fails: int = 0
var finds: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	finds = Sim.sys("finds")
	if finds == null:
		printerr("  FAIL: finds is not loaded")
		return false
	var before := ""
	for s in SEEDS:
		main.new_game(s)
		if s == 1:
			before = _where()
		_placement(s)
	main.new_game(1)
	check(_where() == before, "the same seed hides the same things")
	_spotting()
	_rewards()
	_machines(main)
	_chain(main)
	_vista_and_cave(main)
	_beacon(main)
	_walk(main)
	_save(main)
	await _screen(main)
	return fails == 0


func _where() -> String:
	return str(finds.sites.map(func(s: Dictionary) -> Array: return [s["type"], s["variant"], s["cell"]]))


func _placement(seed: int) -> void:
	var sites: Array = finds.sites
	check(sites.size() >= 25 and sites.size() <= 35, "seed %d: %d sites" % [seed, sites.size()])
	var reach := {World.start_cell: true}
	var queue: Array[Vector2i] = [World.start_cell]
	# From beside the hub, over what can really be walked.
	var from := Vector2i(Sim.sys("crew").astronauts[0].pos.round())
	reach = {from: true}
	queue = [from]
	var i := 0
	while i < queue.size():
		for d in Iso.DIRS:
			var to := queue[i] + d
			if not reach.has(to) and World.walk(to) != World.Walk.BLOCKED:
				reach[to] = true
				queue.append(to)
		i += 1
	var biomes := [0, 0, 0, 0, 0]
	var near := 0.0
	var far := 0.0
	for s in sites:
		var r := Vector2(s["cell"] - World.start_cell).length()
		check(reach.has(s["cell"]) and reach.has(s["stand"]), "seed %d: %s at %s can be reached" % [seed, s["type"], s["cell"]])
		check(r >= 20.0 and not World.is_seen(s["cell"]) and s["state"] == "hidden", "seed %d: %s is hidden, away from the start" % [seed, s["type"]])
		var b := World.biome_at(s["cell"])
		biomes[b] += 1
		if b == 0:
			near = maxf(near, r)
		else:
			far += r
		for o in sites:
			if o != s and Vector2(o["cell"] - s["cell"]).length() < 12.0:
				check(false, "seed %d: %s and %s are too close" % [seed, s["type"], o["type"]])
	for b in 5:
		check(biomes[b] >= 4, "seed %d: %d sites in biome %d" % [seed, biomes[b], b])
	check(far / maxf(1.0, sites.size() - biomes[0]) > 60.0, "seed %d: the outer lands lie farther out" % seed)


func _spotting() -> void:
	var got: Array = []
	var hear := func(s: Dictionary) -> void: got.append(s["id"])
	finds.site_spotted.connect(hear)
	var s := nth("lander")
	check(finds.site_at(s["cell"]).is_empty(), "nobody knows about it yet")
	World.reveal(s["cell"], 3.0)
	check(got == [s["id"]] and s["state"] == "spotted", "lifting the shadow spots it")
	check(finds.site_at(s["cell"] + Vector2i(1, 1)) == s and finds.journal().has(s), "then it can be found and listed")
	World.reveal(s["cell"], 8.0)
	check(got.size() == 1, "only once")
	check(finds.direction(Vector2i(50, 50), Vector2i(40, 60)) == "west", "down-left on the map is west")
	finds.site_spotted.disconnect(hear)


func _rewards() -> void:
	var s := nth("lander")
	var item: String = finds.Stories.LANDERS[0]["items"].keys()[0]
	var had := World.stock(item)
	visit(s)
	var gain := int(finds.Stories.LANDERS[0]["items"][item])
	check(s["state"] == "done" and World.stock(item) >= had + gain - 3, "a visit brings its supplies home")
	check(not finds.investigate(s["id"], Sim.sys("crew").astronauts[0]), "a site gives only once")
	var now := World.stock(item)
	visit(s)
	check(World.stock(item) <= now, "really only once")


func _machines(main: Node) -> void:
	main.new_game(1)
	var p := nth("probe")
	visit(p)
	check(p["state"] == "choice" and finds.options(p).size() == 2, "a probe asks for a decision")
	World.of_class("hub")[0].inv.clear()
	Depot.put()
	check(not finds.decide(p["id"], "repair"), "repairs need parts")
	parts()
	var dark := World.seen.count(0)
	var plates := World.stock("iron_plate")
	check(finds.decide(p["id"], "repair") and World.seen.count(0) < dark - 2000, "a repaired probe shows a large area")
	check(World.stock("iron_plate") < plates and p["state"] == "done", "for its cost")
	check(not finds.decide(p["id"], "salvage"), "and cannot be taken apart as well")
	var r := nth("rover")
	visit(r)
	var rods := World.stock("iron_rod")
	check(finds.decide(r["id"], "salvage") and World.stock("iron_rod") > rods, "a rover can be taken apart")


func _chain(main: Node) -> void:
	main.new_game(3)
	var texts: Array = []
	# Any order tells the story from the start.
	for i in [3, 0, 4, 1, 2]:
		var s := nth("ruin", i)
		visit(s)
		texts.append(String(s["text"]).get_slice("\n", 0))
		check(s["page"] == texts.size(), "page %d" % texts.size())
		check((finds.harp.x >= 0) == (texts.size() == 5), "the harp comes with the last page")
	check(texts == finds.Stories.PAGES, "the pages come in order")
	check(finds.mood_for("anyone") > 0.04, "the harp cheers everyone up")
	var at: Vector2i = finds.harp
	Defs.add_building("t_hut", {"class": "deco"})
	World.place("t_hut", at, 0, 0, true)
	check(finds.harp != at and finds.harp.x >= 0, "the harp makes room for a building")


func _vista_and_cave(main: Node) -> void:
	main.new_game(2)
	for t in finds.Stories.VISTAS:
		var s := nth(t)
		finds.mood_boosts.clear()
		visit(s)
		check(s["state"] == "done" and s["region"] != "" and finds.mood_for("anyone") > 0.05, "%s names its land and cheers everyone up" % t)
		check(World.is_seen(s["cell"] + Vector2i(20, 0)) or not World.in_bounds(s["cell"] + Vector2i(20, 0)), "%s shows the land around it" % t)
	Sim.step(int(Sim.DAY / Sim.TICK) + 60)
	check(finds.mood_for("anyone") == 0.0, "good moods pass after a day")
	for i in 5:
		var s := nth("cave", i)
		visit(s)
		var rich := 0
		for y in range(-6, 7):
			for x in range(-6, 7):
				var d: Dictionary = World.deposits.get(s["cell"] + Vector2i(x, y), {})
				if d.get("found", false) and d["quality"] == 2 and d["item"] == finds.Stories.CAVES[World.biome_at(s["cell"])]["item"]:
					rich += 1
		check(rich >= 3, "cave %d opens a rich deposit, %d cells" % [i, rich])


func _beacon(main: Node) -> void:
	main.new_game(1)
	var crew := Sim.sys("crew")
	check(finds.add_beacon(), "a beacon can be heard")
	var s := nth("beacon")
	check(s["state"] == "spotted" and not World.is_seen(s["cell"]), "it is known although the land is dark")
	visit(s)
	check(s["state"] == "waiting" and crew.living() == 2, "without a bed they wait")
	Defs.add_building("t_beds", {"class": "habitat", "params": {"beds": 2}})
	World.reveal(World.start_cell, 14.0)
	for i in 20:
		if World.place("t_beds", World.start_cell + Vector2i(-6 + i, 5), 0, 0, true) != null:
			break
	Sim.step(60)
	check(s["state"] == "done" and crew.living() == 3 and crew.astronauts[-1].name == s["name"], "with a bed they join")


## The whole way on foot, and an astronaut who is called away.
func _walk(main: Node) -> void:
	main.new_game(1)
	var crew := Sim.sys("crew")
	var s := nth("lander")
	World.reveal(s["cell"], 2.0)
	var a: Object = finds.best_for(s)
	check(a != null and finds.investigate(s["id"], a) and finds.visitor(s["id"]) == a.name, "someone is sent")
	check(finds.best_for(s) != a, "and is spoken for")
	Sim.step(900)
	check(s["state"] == "done", "they walk there and look, %s at %s for %s" % [a.job_text, a.pos, s["cell"]])
	var far := nth("probe", 0)
	World.reveal(far["cell"], 2.0)
	finds.investigate(far["id"], a)
	Sim.step(10)
	crew.send_to(a, World.start_cell + Vector2i(0, 6))
	Sim.step(80)
	check(finds.visitor(far["id"]) == "" and far["state"] == "spotted", "another order calls them off")
	# So does one that is carried out before anybody looks.
	finds.investigate(far["id"], a)
	crew.send_to(a, a.cell() + Vector2i(1, 0))
	Sim.step(80)
	check(finds.visitor(far["id"]) == "", "also a short one")


func _save(main: Node) -> void:
	main.new_game(1)
	visit(nth("ruin", 0))
	visit(nth("lookout"))
	visit(nth("probe"))
	finds.add_beacon()
	World.reveal(nth("rover")["cell"], 3.0)
	finds.investigate(nth("rover")["id"], Sim.sys("crew").astronauts[1])
	var text := JSON.stringify(finds.save_state())
	var all := JSON.stringify(World.save_dict())
	main.new_game(5)
	check(World.load_dict(JSON.parse_string(all)), "loads")
	check(JSON.stringify(finds.save_state()) == text, "every site, page and mood is back")
	check(finds.visitor(nth("rover")["id"]) != "", "whoever was on the way still is")
	Sim.step(5)
	var old: Dictionary = JSON.parse_string(all)
	old["systems"].erase("finds")
	World.load_dict(old)
	check(finds.sites.size() >= 20 and finds.sites.all(func(s: Dictionary) -> bool: return not World.is_seen(s["cell"])), "an older colony gets discoveries in what is still dark")


func _screen(main: Node) -> void:
	main.new_game(1)
	var hud: Control = main.hud
	Sim.running = false
	await frames(main)
	var layer: Control = hud.get_meta("story")
	var s := nth("lander")
	look_at(main, s)
	await frames(main)
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = hud.get_viewport().get_screen_transform() * hud.view.cell_to_screen(Vector2(s["cell"]))
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await frames(main)
	check(layer.page == "site" and layer.site_id == s["id"] and layer.card.visible, "a tap on a site opens its card")
	hud.select_astronaut(Sim.sys("crew").astronauts[0])
	await frames(main)
	check(not layer.card.visible and hud.card.visible, "the card of an astronaut takes its place")
	hud.clear_selection()
	visit(s)
	await frames(main, 40)
	check(layer.page == "site" and layer.card.visible, "the result shows by itself")
	layer.open_journal()
	await frames(main)
	check(hud.sheet_name == "journal" and not layer.card.visible, "the journal opens")
	hud.sheet.show_tab("log")
	await frames(main)
	hud.close_sheet()
	main.new_game(2)
	await frames(main)
	check(layer.page == "", "a new colony clears the cards")
	Sim.running = true
