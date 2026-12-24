extends RefCounted
## The interface: tools change the world as confirmed, selection and sheets work without any other
## system, and touches move the camera or the outline as designed.

const Common := preload("res://tests/scenarios/ui_common.gd")
const O := Vector2i(150, 150)
var fails: int = 0
var hud: Control
var view: WorldView
var tree: SceneTree


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func frames(n: int = 2) -> void:
	for i in n:
		await tree.process_frame


## Sends touches the way the device does, so they pass through the whole interface.
func touch(index: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = hud.get_viewport().get_screen_transform() * pos
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func slide(index: int, from: Vector2, to: Vector2, steps: int = 5) -> void:
	for i in steps:
		var e := InputEventScreenDrag.new()
		e.index = index
		e.position = hud.get_viewport().get_screen_transform() * from.lerp(to, float(i + 1) / steps)
		e.relative = (to - from) / steps
		Input.parse_input_event(e)
		Input.flush_buffered_events()


func run(main: Node) -> bool:
	hud = main.hud
	view = main.view
	tree = main.get_tree()
	check(hud != null, "the main scene has a HUD")
	if hud == null:
		return false
	# Start without any system, so only what the interface does itself is tested.
	Sim.running = false
	Sim.systems.clear()
	Sim._by_name.clear()
	Common.clear_ground()
	World.seen.fill(1)
	World.unlocked_buildings.clear()
	World.unlocked_recipes.clear()
	view.reload()
	view.set_focus(Vector2(O))
	view.set_zoom(0.8)
	Defs.add_item("t_part", {"color": Color.WHITE, "shape": "box"})
	Defs.add_building("t_store", {"class": "storage", "category": "storage", "height": "tall", "capacity": 100, "size": Vector2i(2, 1)})
	Defs.add_building("t_works", {"class": "machine", "category": "production", "machine": "t_works", "cost": {"t_part": 2}, "size": Vector2i(3, 2),
		"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 0), "dir": 2}]})
	Defs.add_building("t_belt", {"class": "belt", "category": "belts", "height": "low", "cost": {"t_part": 1}})
	Defs.add_building("t_floor", {"class": "foundation", "category": "structures", "height": "floor", "build_time": 1.0})
	Defs.add_building("t_deck", {"class": "platform", "category": "structures", "height": "floor", "build_time": 1.0, "params": {"level": 1}})
	Defs.add_building("t_secret", {"class": "deco", "category": "crew"})
	Defs.add_building("t_hub", {"class": "hub", "category": "base"})
	Defs.add_recipe("t_make", {"machine": "t_works", "in": {"t_part": 1}, "out": {"t_part": 2}, "time": 1.0})
	Defs.add_recipe("t_later", {"machine": "t_works", "in": {"t_part": 1}, "out": {"t_part": 3}, "time": 1.0})
	for id in ["t_store", "t_works", "t_belt", "t_floor", "t_deck"]:
		World.unlock_building(id)
	World.unlock_recipe("t_make")
	await frames()
	await _tools()
	await _selection(main)
	await _sheets(main)
	await _touch()
	_new_game_state(main)
	return fails == 0


func _tools() -> void:
	# One piece.
	hud.open_sheet("build")
	hud.start_tool("t_works")
	check(hud.sheet == null and hud.tool != null, "picking a piece closes the sheet and starts the tool")
	hud.tool_move(Vector2(O))
	check(hud.tool.cell == O + Vector2i(-1, -1) or hud.tool.cell == O + Vector2i(-1, 0), "the outline is centred on the finger")
	var at: Vector2i = hud.tool.cell
	check(hud.tool_confirm() == 1, "confirm places a piece")
	var b := World.object_at(at)
	check(b != null and b.def_id == "t_works" and not b.built, "it is a blueprint")
	check(hud.tool != null and hud.tool_confirm() == 0, "the tool stays active and does not place twice in one spot")
	hud.tool_move(Vector2(O) + Vector2(1, 0))
	check(not hud.tool.ok and hud.tool.reason != "", "an occupied spot is refused with a reason")
	hud.tool_undo()
	check(World.object_at(at) == null and hud.tool.ok, "undo takes the blueprint back")
	hud.tool_rotate()
	hud.tool_move(Vector2(O))
	hud.tool_confirm()
	b = World.object_at(O)
	check(b != null and b.facing == 1 and World.object_at(O + Vector2i(1, 0)) != World.object_at(O + Vector2i(2, 0)), "a turned piece covers the turned footprint")
	World.finish(b)
	hud.tool_undo()
	check(World.object_at(O) == b, "undo leaves finished buildings alone")
	# A belt with the simple path.
	hud.start_tool("t_belt")
	var a := O + Vector2i(5, 5)
	hud.tool_tap(a)
	check(hud.tool_confirm() == 0, "a route needs an end")
	hud.tool_tap(a + Vector2i(3, 2))
	check(hud.tool.preview.size() == 6, "the simple path has one corner")
	check(hud.tool_confirm() == 6, "confirm places the whole route")
	check(World.object_at(a).facing == 0 and World.object_at(a + Vector2i(3, 0)).facing == 1 and World.object_at(a + Vector2i(3, 2)).facing == 1, "belts follow the path")
	hud.tool_tap(a + Vector2i(1, -1))
	hud.tool_tap(a + Vector2i(1, 3))
	check(hud.tool.preview.is_empty() and hud.tool.status()[0] == "No route there.", "a blocked route says so")
	hud.tool_cancel()
	check(hud.tool != null and hud.tool.from == Vector2i(-1, -1), "cancel first clears the points")
	hud.tool_undo()
	check(World.object_at(a) == null and World.object_at(a + Vector2i(3, 2)) == null, "undo takes back the whole route")
	hud.tool_cancel()
	check(hud.tool == null, "a second cancel puts the tool away")
	# Floors.
	hud.start_tool("t_floor")
	hud.tool_tap(O + Vector2i(-2, 4))
	hud.tool_tap(O + Vector2i(-6, 6))
	check(hud.tool_confirm() == 15 and World.floor_at(O + Vector2i(-6, 6)) != null, "an area of floors is placed")
	hud.tool_tap(O + Vector2i(-2, 4))
	hud.tool_tap(O + Vector2i(-2, 7))
	check(hud.tool_confirm() == 1, "only free cells of an area are filled")
	hud.tool_tap(O + Vector2i(10, 10))
	hud.tool_tap(O + Vector2i(60, 60))
	check(hud.tool.preview.size() <= 200 and hud.tool.preview.size() > 150, "a large area is cut to the limit")
	hud.tool_cancel()
	hud.start_tool("t_deck")
	hud.tool_tap(O + Vector2i(8, 0))
	hud.tool_tap(O + Vector2i(9, 1))
	check(hud.tool_confirm() == 4 and World.floor_at(O + Vector2i(8, 0), 1) != null, "platforms go on the raised level")
	hud.start_tool("t_belt")
	check(hud.tool.can_change_level(), "the raised level can be chosen once a platform exists")
	hud.tool_level()
	hud.tool_tap(O + Vector2i(8, 0))
	hud.tool_tap(O + Vector2i(9, 0))
	check(hud.tool_confirm() == 2 and World.object_at(O + Vector2i(8, 0), 1) != null, "belts can run on the raised level")
	# Removing.
	hud.start_remove()
	hud.tool_tap(O)
	check(b.remove_marked, "tapping marks a building for removal")
	hud.tool_tap(O)
	check(not b.remove_marked, "tapping again takes the mark off")
	var f := World.floor_at(O + Vector2i(-2, 4))
	World.finish(f)
	var on := World.place("t_belt", f.cell, 0, 0, true)
	check(hud.building_at(f.cell) == on, "what stands on a floor comes before the floor")
	hud.start_remove(true)
	hud.tool_tap(O + Vector2i(-6, 4))
	hud.tool_tap(O + Vector2i(-2, 7))
	check(on.built and not on.remove_marked, "an area waits for confirm")
	hud.tool_confirm()
	check(on.remove_marked and World.floor_at(O + Vector2i(-6, 6)) == null, "an area marks buildings and cancels blueprints")
	check(not f.remove_marked, "a floor in use is not marked")
	hud.end_tool()
	var hub := World.place("t_hub", O + Vector2i(-8, -8), 0, 0, true)
	hud.start_remove()
	hud.tool_tap(hub.cell)
	check(not hub.remove_marked, "the hub cannot be removed")
	hud.end_tool()
	check(view.overlay_painters.size() == 1, "a finished tool leaves nothing drawn on the map")
	await frames()


func _selection(main: Node) -> void:
	var b := World.object_at(O)
	hud.select_cell(O)
	check(hud.card.visible and hud.card.building == b, "tapping a building opens its card")
	check(hud.card.recipe_ids(b) == ["t_make"], "only unlocked recipes are offered")
	hud.card.choose_recipe("t_make")
	check(b.recipe == "t_make", "a recipe can be chosen without the machines system")
	hud.select_cell(O + Vector2i(-20, -20))
	check(not hud.card.visible and hud.card.building == null, "empty ground clears the selection")
	World.deposits[O + Vector2i(-20, 0)] = {"item": "t_part", "quality": 2, "found": true, "quality_known": true}
	hud.select_cell(O + Vector2i(-20, 0))
	check(hud.card.visible and hud.card.deposit == O + Vector2i(-20, 0), "a found deposit has a card")
	hud.select_building(b)
	World.remove(b, false)
	check(not hud.card.visible, "the card closes when its building goes")
	var crew := Common.Crew.new()
	Common.stand_in(main, "crew", crew)
	var ana: Object = crew.astronauts[0]
	hud.select_cell(Vector2i(ana.pos))
	check(hud.card.astronaut == ana and crew.selected == ana, "tapping an astronaut selects them")
	hud.start_go(ana)
	hud.tool_tap(O + Vector2i(1, 1))
	check(crew.sent == [[ana, O + Vector2i(1, 1)]] and hud.tool == null and hud.card.astronaut == ana, "Go here sends the astronaut")
	hud.clear_selection()
	check(crew.selected == null, "closing the card lets go of the astronaut")


func _sheets(main: Node) -> void:
	hud.open_sheet("build")
	await frames(3)
	var shown: Array = hud.sheet.choices("crew")
	check(not shown.has("t_secret"), "locked pieces are not offered")
	check(hud.sheet.choices("base").is_empty(), "a second hub is not offered")
	World.unlock_building("t_secret")
	check(hud.sheet.choices("crew").has("t_secret"), "unlocked pieces appear")
	for s in ["crew", "scan", "goals"]:
		hud.open_sheet(s)
		await frames(3)
		check(hud.sheet_name == s, "the %s sheet opens" % s)
	var explore := Common.Explore.new()
	Common.stand_in(main, "explore", explore)
	hud.open_sheet("scan")
	hud.scan_for("iron_ore")
	check(explore.pings.size() == 3 and hud.sheet == null, "a scan runs and closes the sheet")
	await frames(3)
	World.say("line", "First", O)
	for i in 4:
		World.say("info", "Message %d" % i)
	World.say("info", "Message 3")
	check(hud.alerts.get_child_count() == 3 and hud.alerts.get_child(0).get_meta("text") == "Message 3" and hud.alerts.get_child(1).get_meta("text") == "Message 2",
		"three newest messages are kept, without repeats")
	hud.alerts.clear()
	Sim.set_speed(1)
	hud.cycle_speed()
	check(Sim.speed == 2, "speed goes up")
	hud.toggle_pause()
	hud.toggle_pause()
	check(Sim.speed == 2, "pause remembers the speed")
	hud.show_menu()
	check(Sim.speed == 0 and hud.dialog.visible, "the menu pauses")
	hud.close_dialog()
	check(Sim.speed == 2 and not hud.dialog.visible, "resuming restores the speed")
	hud.show_welcome()
	hud.close_dialog()
	hud.show_won()
	hud.close_dialog()
	Sim.set_speed(1)


func _touch() -> void:
	hud.clear_selection()
	Common.clear_ground()
	await frames(3)
	var mid: Vector2 = hud.size * Vector2(0.5, 0.45)
	for rot in 4:
		view.rot = rot
		view.set_focus(Vector2(O))
		var held: Vector2 = hud.cell_under(mid)
		touch(0, mid, true)
		slide(0, mid, mid + Vector2(130, -90))
		check(hud.cell_under(mid + Vector2(130, -90)).distance_to(held) < 0.01 and view.focus.distance_to(Vector2(O)) > 0.5, "the ground follows the finger at rotation %d" % rot)
		touch(0, mid + Vector2(130, -90), false)
		var c: Vector2 = view.focus
		hud.turn_view()
		check(view.focus == c, "turning keeps the focus")
	view.rot = 1
	view.set_focus(Vector2(O))
	var p := mid + Vector2(-100, 60)
	var q := mid + Vector2(120, 60)
	touch(0, p, true)
	touch(1, q, true)
	var centre: Vector2 = hud.cell_under((p + q) * 0.5)
	var zoom: float = view.zoom
	slide(1, q, q + Vector2(110, 40))
	var now := (p + q + Vector2(110, 40)) * 0.5
	check(view.zoom > zoom * 1.4, "spreading two fingers zooms in")
	check(hud.cell_under(now).distance_to(centre) < 0.01, "what was between the fingers stays between them")
	touch(1, q + Vector2(110, 40), false)
	touch(0, p, false)
	check(not hud.card.visible, "a pinch is not a tap")
	view.rot = 0
	view.set_zoom(0.8)
	view.set_focus(Vector2(O))
	await frames()
	var b := World.place("t_store", O + Vector2i(1, 1), 0, 0, true)
	var on_b: Vector2 = view.cell_to_screen(b.centre())
	touch(0, on_b, true)
	touch(0, on_b, false)
	check(hud.card.building == b, "a tap selects")
	await frames(4)
	# A finger that lands on a panel belongs to the panel.
	var focus: Vector2 = view.focus
	var on_card: Vector2 = hud.card.global_position + Vector2(120, 40)
	touch(0, on_card, true)
	slide(0, on_card, on_card + Vector2(0, -300))
	touch(0, on_card + Vector2(0, -300), false)
	check(view.focus.is_equal_approx(focus) and hud.card.building == b, "touches that start on a panel do not reach the map")
	hud.clear_selection()
	# With a tool in hand one finger moves the outline and two move the map.
	hud.start_tool("t_store")
	await frames()
	check(hud._tool_panel.size.y < 260.0, "the tool panel is no taller than its content")
	focus = view.focus
	touch(0, mid, true)
	slide(0, mid, mid + Vector2(100, 50))
	touch(0, mid + Vector2(100, 50), false)
	var want: Vector2 = hud.cell_under(mid + Vector2(100, 50) + hud.LIFT)
	check(view.focus == focus and hud.tool.def_id == "t_store" and Iso.centre(hud.tool.cell, Vector2i(2, 1), 0).distance_to(want) < 0.8, "a drag moves the outline, held above the finger")
	var cell: Vector2i = hud.tool.cell
	touch(0, mid, true)
	touch(1, mid + Vector2(150, 0), true)
	slide(0, mid, mid + Vector2(0, 80), 1)
	slide(1, mid + Vector2(150, 0), mid + Vector2(150, 80), 1)
	touch(1, mid + Vector2(150, 80), false)
	slide(0, mid + Vector2(0, 80), mid + Vector2(0, 160))
	touch(0, mid + Vector2(0, 160), false)
	check(view.focus != focus and hud.tool.cell == cell, "two fingers move the map and leave the outline")
	touch(0, mid, true)
	touch(0, mid, false)
	check(Iso.centre(hud.tool.cell, Vector2i(2, 1), 0).distance_to(hud.cell_under(mid)) < 0.8, "a tap moves the outline there")
	hud.end_tool()
	# Buttons work by touch, and a list scrolls without pressing what the finger landed on.
	await frames(3)
	for i in 16:
		Defs.add_building("t_many_%d" % i, {"class": "deco", "category": "structures"})
		World.unlock_building("t_many_%d" % i)
	hud.open_sheet("build")
	hud.sheet.show_category("structures")
	await frames(4)
	var on_list: Vector2 = hud.sheet.global_position + hud.sheet.size * Vector2(0.3, 0.8)
	touch(0, on_list, true)
	for i in 6:
		slide(0, on_list - Vector2(0, 40 * i), on_list - Vector2(0, 40 * (i + 1)), 1)
		await frames(1)
	touch(0, on_list - Vector2(0, 240), false)
	await frames(2)
	check(hud.sheet != null and hud.sheet._scroll.scroll_vertical > 80 and hud.tool == null, "dragging a list scrolls it and presses nothing")
	await frames(30)
	touch(0, on_list, true)
	await frames(2)
	touch(0, on_list, false)
	await frames(2)
	check(hud.tool != null and hud.sheet == null, "tapping a card starts its tool")
	hud.end_tool()
	hud.close_sheet()


func _new_game_state(main: Node) -> void:
	hud.start_tool("t_works")
	hud.open_sheet("goals")
	hud.select_cell(O)
	main.new_game(7)
	check(hud.tool == null and hud.sheet == null and not hud.card.visible, "a new colony clears the interface")
