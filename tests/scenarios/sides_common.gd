extends "res://tests/scenarios/ui_common.gd"
## Shared pieces for the scenarios about the sides of machines.


## Flat, open ground with everything unlocked and nobody about.
static func plain(main: Node, zoom: float = 1.0, turn: int = 0) -> void:
	clear_ground()
	World.reveal(O, 26)
	main.view.reload()
	for id in Defs.buildings:
		World.unlocked_buildings[id] = true
	for id in Defs.recipes:
		World.unlocked_recipes[id] = true
	var crew := Sim.sys("crew")
	if crew != null:
		crew.astronauts.clear()
	var coach := Sim.sys("coach")
	if coach != null:
		coach.collapsed = true
	Sim.set_speed(0)
	main.view.rot = turn
	main.view.set_focus(Vector2(O))
	main.view.set_zoom(zoom)


static func put(id: String, x: int, y: int, facing: int = 0) -> Building:
	if Defs.buildings[id].has("needs_deposit"):
		World.deposits[O + Vector2i(x, y)] = {"item": Defs.buildings[id]["needs_deposit"][0], "quality": 1, "found": true, "quality_known": true}
	return World.place(id, O + Vector2i(x, y), facing, 0, true)


## Outlines of one building at every facing, painted at once.
class Ghosts extends RefCounted:
	const Tool := preload("res://src/ui/tool.gd")
	var tools: Array = []

	func add(main: Node, id: String, x: float, y: float, facing: int) -> void:
		var t := Tool.new()
		t.hud = main.hud
		t.view = main.view
		t.start_place(id, Vector2(O) + Vector2(x, y))
		for i in facing:
			t.rotate_piece()
		tools.append(t)

	func paint(ci: CanvasItem) -> void:
		for t in tools:
			t._paint_piece(ci)
