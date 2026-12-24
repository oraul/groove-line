extends RefCounted
## The interface on top of the real systems: every sheet, tab and card of a played colony opens and says
## something, scans ping at once, and a finger hits the cell it points at however the map is turned.

const Game := preload("res://tests/play/game.gd")
var fails: int = 0
var hud: Control
var view: WorldView
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("  FAIL: ", what)


func frames(n: int = 2) -> void:
	for i in n:
		await tree.process_frame


func tap(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = hud.get_viewport().get_screen_transform() * pos
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()


func words(n: Node) -> String:
	var s := ""
	if n is Label or n is Button or n is RichTextLabel:
		s += n.text + " "
	for c in n.get_children():
		s += words(c)
	return s


func run(main: Node) -> bool:
	hud = main.hud
	view = main.view
	tree = main.get_tree()
	hud.close_dialog()
	var g := Game.new(main)
	g.quiet = true
	if not g.play(Game.STEPS[0], "instruments"):
		return false
	Sim.running = false
	await frames()
	await _sheets(g)
	await _cards(g)
	await _people(g)
	await _scan(g)
	await _aim()
	hud.set_muted(true)
	hud.set_muted(false)
	hud.show_menu()
	await frames()
	hud.close_dialog()
	return fails == 0


func _sheets(g: Object) -> void:
	hud.open_sheet("build")
	await frames()
	var cats := {}
	for id in World.unlocked_buildings:
		cats[Defs.buildings[id]["category"]] = true
	for cat in cats:
		hud.sheet.show_category(cat)
		await frames()
	check(words(hud.sheet).length() > 20, "the build sheet lists buildings")
	hud.open_sheet("goals")
	await frames()
	for t in 3:
		hud.sheet.show_tier(t)
		await frames()
		check(words(hud.sheet).length() > 30, "tier %d has goals" % t)
	hud.sheet.show_elevator(true)
	await frames()
	check(words(hud.sheet).contains("0/100"), "the elevator tab says what is needed: " + words(hud.sheet))
	hud.open_sheet("crew")
	await frames()
	for a in g.crew.astronauts:
		check(words(hud.sheet).contains(a.name), "%s is on the crew sheet" % a.name)
	hud.open_sheet("scan")
	await frames()
	check(words(hud.sheet).contains("Iron ore"), "the scan sheet lists iron ore")
	hud.close_sheet()


## Traits, conditions and mood on an astronaut's card, and choosing who comes next.
func _people(g: Object) -> void:
	var crew: Object = g.crew
	var a: Object = crew.astronauts[0]
	var Traits: Object = crew.Traits
	crew.health.afflict(a, "sprained_ankle", "", 0.5)
	crew.mood.look(a)
	hud.select_astronaut(a)
	await frames()
	var said := words(hud.card)
	for id in a.traits:
		check(said.contains(Traits.ALL[id]["name"]), "the card names the trait %s" % id)
	check(said.contains("Sprained ankle") and said.contains("Limps") and said.contains(a.mood_why[0][0]), "and what is wrong: " + said)
	hud.card._person.explain(a.traits[0])
	await frames()
	check(words(hud.card).contains(Traits.ALL[a.traits[0]]["desc"]), "a tap on a tag explains it")
	for b in hud.card._person._tags.get_children():
		check(b.size.x >= 88.0 and b.size.y >= 88.0, "tags are large enough to tap: %s" % b.size)
	hud.open_sheet("crew")
	await frames()
	check(words(hud.sheet).contains("Hurt") and not hud.sheet._waiting.visible, "the crew sheet marks the hurt")
	hud.close_sheet()
	a.conditions.clear()
	a.changed()

	crew.auto_choose = false
	crew.candidates = crew.recruits.pair()
	# An event or a discovery on the screen would rightly go first.
	Sim.sys("events").current = {}
	Sim.sys("finds").fresh.clear()
	hud.get_meta("story").close()
	await frames(4)
	check(hud.sheet_name == "arrival", "the choice comes up by itself")
	for c in crew.candidates:
		check(words(hud.sheet).contains(c.name), "%s can be chosen" % c.name)
	hud.close_sheet()
	await frames(4)
	check(hud.sheet == null, "and stays away once closed")
	hud.open_sheet("crew")
	await frames()
	check(hud.sheet._waiting.visible and words(hud.sheet).contains("New arrival waiting"), "the crew sheet keeps it at hand")
	hud.open_sheet("arrival")
	await frames()
	check(hud.sheet._buttons.get_child(0).disabled == (crew.arrival_block() != ""), "nobody can be chosen without a bed")
	World.place("habitat", Sim.sys("coach")._facts.free_spot("habitat", World.start_cell), 0, 0, true)
	World.stock_add("drinking_water", 60)
	World.stock_add("ration", 60)
	Sim.step(1)
	hud.refresh()
	var second: Object = crew.candidates[1]
	check(not hud.sheet._buttons.get_child(1).disabled, "with a bed and supplies they can: " + crew.arrival_block())
	hud.sheet.choose(1)
	await frames(4)
	check(crew.astronauts[-1] == second and hud.sheet == null, "choosing lands them and closes the sheet")
	crew.auto_choose = true


func _cards(g: Object) -> void:
	var seen := {}
	for b in World.buildings.values():
		var key: String = b.def_id + str(b.built)
		if seen.has(key):
			continue
		seen[key] = true
		hud.select_building(b)
		await frames()
		check(hud.card.visible and words(hud.card).contains(b.def["name"]), "card of %s" % b.def_id)
	# A blueprint says what it waits for.
	hud.clear_selection()
	var site: Building = g.build("constructor", g.near_hub(12, 12))
	hud.select_building(site)
	await frames()
	check(words(hud.card).contains(g.crew.site_status(site)), "a blueprint's card shows its state: " + words(hud.card))
	hud.clear_selection()
	World.remove(site)
	var a: Object = g.crew.astronauts[0]
	hud.select_astronaut(a)
	await frames()
	check(g.crew.selected == a and words(hud.card).contains(a.name), "an astronaut's card")
	hud.clear_selection()
	check(g.crew.selected == null, "nobody stays selected")
	# Choosing a recipe on the card reaches the machine.
	for b in World.of_class("machine"):
		if b.recipe == "iron_rod":
			hud.select_building(b)
			hud.card.choose_recipe("iron_plate")
			check(b.recipe == "iron_plate", "a recipe can be chosen")
			hud.card.choose_recipe("iron_rod")
			break
	hud.clear_selection()


func _scan(g: Object) -> void:
	g.explore.pings.clear()
	hud.scan_for("iron_ore")
	check(not g.explore.pings.is_empty(), "a scan adds pings at once")
	await frames()


## A finger on the middle of a cell, and near its edges, hits that cell at every turn and zoom.
func _aim() -> void:
	hud.close_dialog()
	# Messages that lead somewhere can be tapped and would be in the way.
	hud.alerts.clear()
	await frames(3)
	var o := Vector2i(120, 120)
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.decor.clear()
	view.reload()
	for rot in 4:
		for zoom in [view.ZOOM_MIN, 0.5, 0.8, view.ZOOM_MAX]:
			view.rot = rot
			view.set_zoom(zoom)
			view.set_focus(Vector2(o) + Vector2(0.3, 0.2))
			hud.start_tool("smelter")
			await frames(2)
			for off in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, -1)]:
				for edge in [Vector2.ZERO, Vector2(0.35, 0.35), Vector2(-0.4, 0.1)]:
					var at: Vector2 = hud.get_viewport_rect().size * 0.5 + (Iso.to_screen(Vector2(o + off) + edge, rot) - Iso.to_screen(view.focus, rot)) * zoom
					# Only the aim matters here, not that a second tap on the outline confirms.
					hud.tool.touched = false
					tap(at)
					check(hud.tool.cell == o + off, "turn %d zoom %.2f: a tap at %s gives %s, not %s" % [rot, zoom, at, hud.tool.cell, o + off])
			hud.end_tool()
			await frames(1)
	view.rot = 0
	view.set_zoom(0.8)
	var b := World.place("smelter", o, 0, 0, true)
	await frames()
	tap(view.cell_to_screen(Vector2(o)))
	check(hud.card.building == b, "a tap selects what was placed")
	hud.clear_selection()
