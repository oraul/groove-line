extends RefCounted
## Draws what events put on the map: supply capsules, the sign over a machine in trouble, a squeaking belt.

const Drops := preload("res://src/systems/events/drops.gd")
const Marks := preload("res://src/systems/production/marks.gd")
const AMBER := Color("f2a63c")
const DARK := Color(0.1, 0.08, 0.09, 0.95)

var events: Node


func _init(owner: Node) -> void:
	events = owner


func collect(view: WorldView, out: Array) -> void:
	for d in events.drops.list:
		if view.is_cell_visible(Vector2(d["cell"])):
			view.add_custom(out, Vector2(d["cell"]), 0.0, _capsule.bind(view, d))
	for id in events.troubles.list:
		var b: Building = World.buildings.get(id)
		if b != null and view.is_cell_visible(b.centre()):
			view.add_custom(out, b.centre(), 0.0, _trouble.bind(view, b), 60.0)
	if not events.squeak.is_empty():
		var at := Vector2(World.unpack(events.squeak["cell"]))
		if view.is_cell_visible(at):
			view.add_custom(out, at, 0.0, _notes.bind(view, at), 0.4)


func _capsule(ci: CanvasItem, view: WorldView, d: Dictionary) -> void:
	var ground := view.cell_pos(Vector2(d["cell"]))
	var age: float = Sim.time + Sim.tick_fraction() * Sim.TICK - float(d["born"])
	var fall := clampf(1.0 - age / Drops.FALL, 0.0, 1.0)
	var up := fall * fall * 900.0
	var fade := 1.0
	if d["open"] >= 0.0:
		fade = clampf((Drops.LINGER - (Sim.time - float(d["open"]))) / 3.0, 0.0, 1.0)
	ci.draw_colored_polygon(Art._ellipse(ground, 50.0 * (1.0 - fall * 0.6), 24.0 * (1.0 - fall * 0.6)), Color(0.05, 0.03, 0.03, 0.35 * fade))
	var at := ground - Vector2(0, up)
	if fall > 0.0:
		ci.draw_colored_polygon(Art._ellipse(at + Vector2(0, 14), 12.0, 26.0 + 6.0 * sin(view.clock * 40.0)), Color(1.0, 0.75, 0.3, 0.9))
	elif age < Drops.FALL + 1.2:
		var puff := (age - Drops.FALL) / 1.2
		for i in 8:
			var dir := Vector2.from_angle(TAU * i / 8.0) * Vector2(1.0, 0.5)
			ci.draw_circle(ground + dir * (30.0 + 60.0 * puff), 16.0 * (1.0 - puff * 0.5), Color(0.85, 0.6, 0.5, 0.5 * (1.0 - puff)))
	Art.draw_sprite(ci, "rocket_topB", 0, view.rot, at, Color(1, 1, 1, fade), 0.95)
	if d["open"] < 0.0 and fall <= 0.0:
		var blink := 0.5 + 0.5 * sin(view.clock * 5.0)
		ci.draw_circle(at + Vector2(0, -88), 6.0, Color(AMBER, 0.4 + 0.6 * blink))
	elif d["open"] >= 0.0:
		Art.draw_sprite(ci, "barrels", 0, view.rot, ground + Vector2(44, 20), Color(1, 1, 1, fade), 0.7)


func _trouble(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var at := view.cell_pos(b.centre()) + Vector2(0, Marks.top_of(b, view.rot) - 24.0 - absf(sin(view.clock * 3.0)) * 5.0)
	ci.draw_circle(at, 22.0, DARK)
	ci.draw_arc(at, 20.0, 0.0, TAU, 28, AMBER, 3.0, true)
	# A wrench.
	ci.draw_line(at + Vector2(-8, 8), at + Vector2(5, -5), AMBER, 5.0, true)
	ci.draw_arc(at + Vector2(7, -7), 6.0, -PI * 0.05, PI * 1.55, 12, AMBER, 4.0, true)


func _notes(ci: CanvasItem, view: WorldView, cell: Vector2) -> void:
	var at := view.cell_pos(cell) - Vector2(0, 24)
	for i in 2:
		var s := fmod(view.clock * 0.7 + i * 0.5, 1.0)
		var p := at + Vector2(sin(s * 5.0) * 8.0 + i * 10.0, -44.0 * s)
		var col := Color(1.0, 0.92, 0.75, 1.0 - s)
		ci.draw_colored_polygon(Art._ellipse(p, 5.0, 3.6, 10), col)
		ci.draw_line(p + Vector2(4, 0), p + Vector2(4, -16), col, 2.5)
		ci.draw_line(p + Vector2(4, -16), p + Vector2(10, -12), col, 2.5)
