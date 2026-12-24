extends "res://tests/scenarios/story_common.gd"
## Events: when they come, that every choice of every event works, requests, radio, the log and saving.

const Checks := preload("res://src/systems/events/checks.gd")
const Depot := preload("res://tests/play/depot.gd")
var fails: int = 0
var events: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	events = Sim.sys("events")
	if events == null:
		printerr("  FAIL: events is not loaded")
		return false
	_texts()
	_pace(main)
	_every_choice(main)
	_troubles(main)
	_drops(main)
	_requests(main)
	_radio(main)
	_log()
	_save(main)
	await _screen(main)
	return fails == 0


func _texts() -> void:
	var ids: Array = events.ids()
	check(ids.size() >= 30, "%d events" % ids.size())
	var seen := {}
	for id in ids:
		var e: Dictionary = events.definition(id)
		check(not seen.has(id), "%s is there once" % id)
		seen[id] = true
		check(e["choices"].size() >= 1 and e["choices"].size() <= 3, "%s has one to three choices" % id)
		check(not e["choices"].all(func(c: Dictionary) -> bool: return c.has("cost") or c.has("needs")), "%s has a choice that is always possible" % id)
		var easy: Dictionary = e["choices"][0]
		check(not easy.has("cost") and not easy.has("needs"), "%s starts with a choice that costs nothing" % id)
		for effect in easy.get("do", []):
			check(not str(effect).contains("-"), "%s: letting it pass spoils nothing: %s" % [id, effect])
		check(e["text"].length() < 190, "%s is short, %d letters" % [id, e["text"].length()])
		for c in e["choices"]:
			check(c["label"] != "" and c["note"] != "", "%s says what a choice does" % id)
			for item in c.get("cost", {}):
				check(Defs.items.has(item), "%s costs a real item" % id)
	var all := FileAccess.get_file_as_string("res://src/data/stories.gd")
	for line in all.split("\n"):
		check(line.begins_with("##") or not line.contains("!"), "no exclamation marks: %s" % line)


## Runs a colony and notes [time, id] of every event.
func _run_for(main: Node, seed: int, seconds: float) -> Array:
	main.new_game(seed)
	var got: Array = []
	var hear := func(e: Dictionary) -> void: got.append([snappedf(Sim.time, 0.1), e["id"], e["names"]["a"]])
	events.event_started.connect(hear)
	Depot.put()
	World.stock_add("ration", 90)
	World.stock_add("drinking_water", 90)
	Sim.step(int(seconds / Sim.TICK))
	events.event_started.disconnect(hear)
	return got


func _pace(main: Node) -> void:
	var one := _run_for(main, 1, 2400.0)
	check(one.size() >= 4, "%d events in forty minutes: %s" % [one.size(), one])
	check(one.is_empty() or one[0][0] >= 480.0, "none in the first eight minutes")
	for i in range(1, one.size()):
		check(one[i][0] - one[i - 1][0] >= 239.9, "at least four minutes apart: %s" % [one])
	check(events.radio.size() > 0, "the station chats")
	check(events.current.is_empty() or Sim.time - events.current["born"] <= 151.0, "nobody answering is an answer")
	check(_run_for(main, 1, 2400.0) == one, "the same seed tells the same story")
	check(_run_for(main, 2, 2400.0) != one, "another seed another one")


func _every_choice(main: Node) -> void:
	main.new_game(1)
	Defs.add_building("t_beds", {"class": "habitat", "params": {"beds": 12}})
	Defs.add_building("t_works", {"class": "machine", "machine": "t_works"})
	Defs.add_recipe("t_make", {"machine": "t_works", "in": {}, "out": {"iron_rod": 1}, "time": 5.0})
	Defs.add_recipe("t_still", {"machine": "t_works", "in": {}, "out": {"drinking_water": 1}, "time": 5.0})
	var n := 0
	for id in events.ids():
		for i in events.definition(id)["choices"].size():
			main.new_game(1 + n % 3)
			n += 1
			var at := World.start_cell
			World.reveal(at, 14.0)
			_place_near("t_beds")
			Depot.put()
			for r in ["t_make", "t_still"]:
				var m := _place_near("t_works")
				m.recipe = r
			for item in Defs.items:
				if not World.is_fluid(item):
					World.stock_add(item, 60)
			Sim.step(20)
			check(events.trigger(id), "%s starts" % id)
			var shown: Dictionary = events.card()
			check(not (str(shown).contains("{a}") or str(shown).contains("{m}") or str(shown).contains("{d}")), "%s has its names filled in" % id)
			check(events.can_choose(i)["ok"], "%s choice %d is possible with everything at hand" % [id, i])
			check(events.choose(i) and events.current.is_empty(), "%s choice %d is taken" % [id, i])
			Sim.step(150)
			check(Checks.living().size() >= 2, "%s choice %d harms nobody" % [id, i])
	print("  %d choices of %d events" % [n, events.ids().size()])


func _place_near(def_id: String) -> Building:
	for r in range(4, 12):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var b := World.place(def_id, World.start_cell + Vector2i(x, y), 0, 0, true)
				if b != null:
					return b
	return null


func _troubles(main: Node) -> void:
	main.new_game(1)
	var m := _place_near("t_works")
	m.recipe = "t_make"
	Sim.step(30)
	check(events.trigger("x_jam") and events.current["building"] == m.id, "a working machine jams")
	Sim.step(100)
	var made := int(m.outbuf.get("iron_rod", 0))
	check(made == 0 and events.describe(m) != "", "a jammed machine makes nothing")
	events.choose(0)
	Sim.step(400)
	check(events.troubles.list.is_empty() and events.describe(m) == "", "someone comes and clears it")
	m.outbuf.clear()
	Sim.step(55)
	check(int(m.outbuf.get("iron_rod", 0)) + World.stock("iron_rod") >= 1, "it works again")
	events.troubles.start(m.id, 0.0, 420.0)
	Sim.step(4210)
	check(events.troubles.list.is_empty(), "a jam nobody clears works itself loose")
	events.choose(-1)
	events.work_boosts = [{"factor": 0.5, "until": Sim.time + 5.0}]
	check(is_equal_approx(events.work_factor(), 0.6), "work slows down")
	Sim.step(70)
	check(events.work_factor() == 1.0, "for a while")


func _drops(main: Node) -> void:
	main.new_game(1)
	var had := World.stock("iron_plate")
	events.drops.send({"iron_plate": 25})
	Sim.step(20)
	check(World.stock("iron_plate") == had, "nothing before it has landed")
	Sim.step(700)
	check(World.stock("iron_plate") == had + 25, "the capsule is unpacked once")
	Sim.step(500)
	check(events.drops.list.is_empty(), "and cleared away")


func _requests(main: Node) -> void:
	main.new_game(1)
	Defs.add_item("t_gong", {"name": "Gong"})
	events.open_request("t_gong", 3, 60.0, [["drop", {"iron_rod": 9}]])
	check(not events.can_send_request() and not events.send_request(), "nothing to send yet")
	Depot.put()
	World.stock_add("t_gong", 4)
	Sim.step(10)
	check(events.can_send_request() and events.send_request(), "then it is sent")
	check(World.stock("t_gong") == 1 and events.request.is_empty() and events.drops.list.size() == 1, "for the reward")
	check(events.radio.size() > 0, "and a thank you")
	var had := World.stock("t_gong")
	events.open_request("t_gong", 3, 60.0, [["drop", {"iron_rod": 9}]])
	Sim.step(620)
	check(events.request.is_empty() and World.stock("t_gong") == had, "time runs out without harm")


func _radio(main: Node) -> void:
	main.new_game(1)
	var progress := Sim.sys("progress")
	for i in 5:
		events.radio.clear()
		progress.section_built.emit(i)
		check(events.radio.size() == 1, "section %d is answered" % i)
	for i in 7:
		events.radio.clear()
		progress.shipment_sent.emit(i)
		check(events.radio.size() >= 1, "shipment %d is answered" % i)
	for c in events.Stories.CHATTER:
		Checks.ok(c["when"])


func _log() -> void:
	events.lines.clear()
	for i in 230:
		events.log("Line %d" % i, "info")
	check(events.lines.size() == 200 and events.lines[-1]["text"] == "Line 229", "the log keeps the last 200 lines")


func _save(main: Node) -> void:
	main.new_game(1)
	Depot.put()
	World.stock_add("ration", 60)
	World.stock_add("drinking_water", 60)
	Sim.step(6000)
	if events.current.is_empty():
		events.trigger("m_tune")
	events.open_request("bell", 6, 600.0, [["drop", {"iron_rod": 9}]])
	events.drops.send({"iron_plate": 5})
	events.work_boosts.append({"factor": 0.9, "until": Sim.time + 100.0})
	var m := _place_near("t_works")
	events.troubles.start(m.id, 0.5, 100.0)
	var state := JSON.stringify(events.save_state())
	var text := JSON.stringify(World.save_dict())
	Sim.step(3000)
	main.new_game(4)
	check(World.load_dict(JSON.parse_string(text)), "loads")
	check(str(JSON.parse_string(JSON.stringify(events.save_state()))) == str(JSON.parse_string(state)), "everything is back as it was")
	check(events.current["building"] is int and events.request["n"] is int, "with whole numbers")
	Sim.step(3000)
	check(events.history.size() > 0 and events.lines.size() > 1, "and the story goes on")


func _screen(main: Node) -> void:
	main.new_game(1)
	Sim.running = false
	var hud: Control = main.hud
	await frames(main)
	var layer: Control = hud.get_meta("story")
	events.trigger("m_birthday")
	await frames(main, 60)
	check(layer.page == "event" and layer.card.visible, "an event opens its card")
	for b in layer.card.find_children("*", "Button", true, false):
		check(b.size.y >= 87.9, "a button of the card is %d high" % b.size.y)
	layer.close()
	await frames(main, 60)
	check(not layer.card.visible and layer._event.visible, "put aside, it waits as a badge")
	hud.open_sheet("build")
	await frames(main)
	layer._unfold()
	await frames(main)
	check(hud.sheet == null and layer.card.visible, "the badge brings it back")
	hud.start_tool("smelter")
	await frames(main)
	check(not layer.card.visible, "a tool needs the room")
	hud.end_tool()
	hud.clear_selection()
	events.choose(0)
	await frames(main, 40)
	check(layer.page == "" and not layer._event.visible, "answered, it is gone")
	Sim.running = true
