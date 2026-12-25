extends RefCounted
## The production numbers: what machines, miners, generators, the crew and the elevator really did in the last two
## minutes, and the page that shows it.

const Stats := preload("res://src/systems/stats.gd")
const O := Vector2i(150, 150)

var fails: int = 0
var stats: Object
var hud: Control
var tree: SceneTree


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func near(got: float, want: float, slack: float, what: String) -> void:
	check(absf(got - want) <= slack, "%s: got %.2f, expected %.2f" % [what, got, want])


func run(main: Node) -> bool:
	stats = Sim.sys("stats")
	hud = main.hud
	tree = main.get_tree()
	check(stats != null, "the system is there")
	Sim.running = false
	Sim.sys("crew").astronauts.clear()
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.deposits.clear()
	for id in World.buildings.keys():
		if World.buildings.has(id):
			World.remove(World.buildings[id], false)
	Defs.add_item("t_ore", {"name": "Test ore", "color": Color.RED, "shape": "ore"})
	Defs.add_item("t_bar", {"name": "Test bar", "color": Color.BLUE, "shape": "ingot"})
	Defs.add_recipe("t_melt", {"machine": "t_oven", "in": {"t_ore": 2}, "out": {"t_bar": 1}, "time": 2.0})
	World.unlocked_recipes["t_melt"] = true
	Defs.add_building("t_oven", {"class": "machine", "machine": "t_oven", "capacity": 10000})
	Defs.add_building("t_digger", {"class": "miner", "needs_deposit": ["t_ore"], "capacity": 100000, "params": {"rate": 1.0}})
	Defs.add_building("t_dynamo", {"class": "generator", "gen": 10.0, "power": 0.0, "params": {"fuel": {"t_bar": 1.0}}})
	_rates()
	_window()
	_crew_and_fuel()
	_elevator()
	await _page(main)
	_loading()
	return fails == 0


func _rates() -> void:
	stats._clear()
	World.deposits[O] = {"item": "t_ore", "quality": 1, "found": true, "quality_known": true}
	World.place("t_digger", O, 0, 0, true)
	var oven := World.place("t_oven", O + Vector2i(3, 0), 0, 0, true)
	oven.inbuf = {"t_ore": 5000}
	var bars := 0
	for i in 900:
		Sim.step(1)
		bars += int(oven.outbuf.get("t_bar", 0))
		oven.outbuf.clear()
	var r: Dictionary = stats.rates()
	near(r["t_ore"][0], 60.0, 1.0, "ore dug a minute")
	near(r["t_ore"][1], 60.0, 2.0, "ore used a minute")
	near(r["t_bar"][0], bars / 1.5, 0.5, "bars made a minute")
	check(r["t_bar"][1] == 0.0, "nobody uses the bars")
	Sim.step(3000)
	near(stats.rates()["t_ore"][0], 60.0, 1.0, "the rate stays level when the window slides")
	check(stats.makers("t_ore").size() == 1 and stats.makers("t_bar") == [oven] and stats.users("t_ore") == [oven] and stats.users("t_bar").is_empty(), "it knows who makes and uses what")
	check(Stats.verdict(10, 20) == -1 and Stats.verdict(20, 10) == 1 and Stats.verdict(100, 95) == 0 and Stats.verdict(0.5, 0.0) == 0, "the balance is judged with some slack")


func _window() -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	Sim.step(600)
	check(stats.rates().has("t_ore"), "a minute later it is still counted")
	Sim.step(601)
	check(stats.rates().is_empty() and stats._sum.is_empty() and stats._buckets.size() <= Stats.BUCKETS, "after two minutes it is forgotten: %s" % [stats.rates()])
	stats.note_made("t_bar", 5)
	near(stats.rates()["t_bar"][0], 2.5, 0.2, "five in two minutes")
	stats._clear()
	stats.note_made("t_bar", 5)
	near(stats.rates()["t_bar"][0], 10.0, 0.01, "the first pieces do not look like a flood")


func _crew_and_fuel() -> void:
	stats._clear()
	var g := World.place("t_dynamo", O, 0, 0, true)
	g.inv = {"t_bar": 50}
	check(Sim.sys("power")._light(g) and stats._sum == {"t_bar": [0, 1]}, "fuel counts as used")
	var crew := Sim.sys("crew")
	World.place("hub", O + Vector2i(-6, 0), 0, 0, true).inv = {"drinking_water": 20, "ration": 20}
	var a: Object = crew.spawn(O + Vector2i(-7, 3))
	a.water = 0.1
	stats._clear()
	Sim.step(300)
	check(stats._sum.get("drinking_water", [0, 0])[1] >= 1, "so does what the crew drinks: %s" % [stats._sum])
	crew.astronauts.clear()


func _elevator() -> void:
	stats._clear()
	var progress := Sim.sys("progress")
	var e := World.place("elevator", O + Vector2i(6, 6), 0, 0, true)
	for t in range(0, 9):
		for id in Defs.milestones:
			World.milestones_done[id] = true
	Sim.step(5)
	var order: Dictionary = progress.left_now()
	check(not order.is_empty(), "the elevator asks for something")
	var total := {}
	# Through a finished section and into the next order, a few pieces every tick.
	for i in 4000:
		var item := ""
		for k in e.wants:
			item = k
		if item != "":
			var n := World.insert(e, item, 1 + i % 3)
			total[item] = int(total.get(item, 0)) + n
		Sim.step(1)
		if progress.section > 0 or progress.cabin > 0 or i > 1000:
			break
	check(progress.stage == "ship" or progress.section > 0, "a section was finished on the way")
	var got := {}
	for k in stats._sum:
		got[k] = stats._sum[k][1]
	check(got == total and not total.is_empty(), "every delivery is counted once: %s and %s" % [got, total])
	check(stats._sum.values().all(func(s: Array) -> bool: return s[0] == 0), "and nothing as made")


func _page(main: Node) -> void:
	stats._clear()
	var oven := World.place("t_oven", O + Vector2i(-3, 8), 0, 0, true)
	Sim.step(1)
	for e in [["t_ore", 10, 40], ["t_bar", 40, 10], ["water", 30, 30], ["bell", 3, 0]]:
		stats.note_made(e[0], e[1])
		stats.note_used(e[0], e[2])
	hud.open_sheet("stock")
	await tree.process_frame
	var way: Array = hud.sheet.head.get_children().filter(func(c: Node) -> bool: return c is Button and c.text == "Production")
	check(way.size() == 1, "the Stock panel leads there")
	way[0].pressed.emit()
	for i in 4:
		await tree.process_frame
	check(hud.sheet_name == "production", "and it opens")
	var sheet: Control = hud.sheet
	check(sheet._rows.size() == 4, "a row for everything seen")
	var kit: GDScript = sheet.Kit
	var tone := func(item: String) -> Color: return sheet._rows[item][2].get_theme_color("font_color")
	check(tone.call("t_ore") == kit.BAD and tone.call("t_bar") == kit.GOOD and tone.call("water") == kit.TEXT, "the balance has its colour")
	check(sheet._rows["t_ore"][2].text == "-60" and sheet._rows["t_bar"][2].text == "+60" and sheet._rows["water"][2].text == "0", "and its sign")
	for c in sheet._list.get_children():
		check(not c is Button or c.size.y >= 88.0, "rows are large enough")
	sheet.show_item("t_ore")
	await tree.process_frame
	check(sheet._states.keys() == [oven.id], "the detail lists who uses it")
	sheet.visit(oven)
	check(hud.sheet == null and hud.card.building == oven, "and leads there")
	hud.clear_selection()
	hud.open_sheet("production")
	hud.sheet.show_item("bell")
	hud.sheet.show_item("")
	check(hud.sheet._rows.size() == 4, "back in the table")
	hud.close_sheet()


func _loading() -> void:
	stats.note_made("t_bar", 5)
	var e: Building = World.of_class("elevator")[0]
	e.inv["t_bar"] = 7
	check(World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict()))), "it loads")
	check(stats.rates().is_empty(), "after loading the count starts again")
	Sim.step(1)
	check(not stats.rates().has("t_bar"), "what the elevator held before does not count")
	e = World.of_class("elevator")[0]
	e.inv["t_bar"] = 9
	Sim.step(1)
	check(stats._sum.get("t_bar", []) == [0, 2], "what comes now does")
