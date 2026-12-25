extends RefCounted
## Draws the crew and the graves.

const Nav := preload("res://src/systems/crew/nav.gd")
const Suit := preload("res://src/systems/crew/suit.gd")
const HouseSigns := preload("res://src/systems/crew/house_signs.gd")
const Icon := preload("res://src/ui/icon.gd")
const Marks := preload("res://src/systems/production/marks.gd")
const Astronaut := preload("res://src/systems/crew/astronaut.gd")

const SIZE := 1.15
const RING := Color(1.0, 0.93, 0.55)
const THIRST := Color("5ab4f0")
const PALE := Color("e8e4de")
const HUNGER := Color("f0b04a")
const DANGER := Color("ff5a48")
const LEGS := Color("8d95a6")
const BOOTS := Color("474c5a")
## Pixels a sitting body is lower than a standing one.
const SEAT := 15.0
## Where each item of a pile of 2, 3 or 4 goes.
const PILE := [[Vector2(-12, 0), Vector2(12, 0)], [Vector2(-12, 0), Vector2(12, 0), Vector2(0, -15)],
	[Vector2(-12, -14), Vector2(12, -14), Vector2(-12, 2), Vector2(12, 2)]]

var crew: Node
var _view: WorldView


func _init(owner: Node) -> void:
	crew = owner


func collect(view: WorldView, out: Array) -> void:
	crew.talk.frame(view)
	if _view != view:
		_view = view
		view.overlay_painters.append(_bubbles)
	# Ticks are a tenth of a second apart; draw between the last two positions.
	var f := clampf(float(Sim.get("_acc")) / Sim.TICK, 0.0, 1.0)
	var area := view.visible_cells.grow(2)
	for g in crew.graves:
		if area.has_point(g["cell"]):
			view.add_custom(out, Vector2(g["cell"]), 0.0, _grave.bind(view, Vector2(g["cell"])), -0.1)
	for a in crew.astronauts:
		if not a.alive or not area.has_point(a.cell()) or (a.inside != 0 and a.indoor >= 1.0 and a.prev_indoor >= 1.0):
			continue
		var pos: Vector2 = a.prev_pos.lerp(a.pos, f)
		var height: float = lerpf(a.prev_height, a.height, f)
		# Just in front of a low piece on the same cell; a person being carried goes above their helper.
		view.add_custom(out, pos, height, _astronaut.bind(view, a, pos, height, lerpf(a.prev_lift, a.lift, f)),
			0.45 if a.carried_by != null else 0.35)
		if _needs_sign(a):
			view.add_sign(_sign.bind(view, a))


func _needs_sign(a: Astronaut) -> bool:
	if a.state == "collapsed":
		return a.carried_by == null
	return a.inside == 0 and (a.state == "hungry" or a.state == "thirsty" or not a.conditions.is_empty() or _no_bed(a))


## Lying on the floor.
static func _on_floor(a: Astronaut) -> bool:
	var steps: Array = a.job.get("steps", [])
	return not steps.is_empty() and steps[0]["do"] == "nap" and steps[0].has("paused") and a.next < 0


static func _no_bed(a: Astronaut) -> bool:
	return not a.has_bed and _on_floor(a)


## What is wrong with someone, above their head. The body has been drawn before, so `head` is up to date.
func _sign(ci: CanvasItem, view: WorldView, a: Astronaut) -> void:
	var top: Vector2 = a.head
	if a.state == "collapsed":
		var ring := top
		var left := clampf(a.countdown / crew.COLLAPSE_TIME, 0.0, 1.0)
		ci.draw_circle(ring, 20.0, Color(0.1, 0.08, 0.09, 0.95))
		ci.draw_arc(ring, 16.0, -PI * 0.5, -PI * 0.5 + TAU * left, 32, DANGER, 5.0)
		ci.draw_line(ring + Vector2(0, -8), ring + Vector2(0, 2), Color.WHITE, 3.5)
		ci.draw_circle(ring + Vector2(0, 7), 2.2, Color.WHITE)
	elif a.state == "hungry" or a.state == "thirsty":
		if crew.anything_for(a.state):
			_warning(ci, top - Vector2(0, 12), a.state, view.clock)
		else:
			_nothing_left(ci, top - Vector2(0, 16), a.state, view)
	elif _no_bed(a):
		var s := Marks.scale_for(view.zoom)
		var at := top - Vector2(0, 14.0 * s)
		ci.draw_circle(at, 15.0 * s, Color(0.1, 0.08, 0.09, 0.9))
		Icon.paint(ci, "bed", at, 20.0 * s, PALE)
		ci.draw_line(at + Vector2(-10, 10) * s, at + Vector2(10, -10) * s, DANGER, 3.0 * s, true)
	else:
		_plaster(ci, top - Vector2(0, 8))


## An empty cup or bowl, crossed out: there is none left in the whole colony.
func _nothing_left(ci: CanvasItem, at: Vector2, state: String, view: WorldView) -> void:
	var s := Marks.scale_for(view.zoom)
	at.y -= absf(sin(view.clock * 4.0)) * 4.0 + 6.0 * s
	ci.draw_circle(at, 21.0 * s, Color(0.1, 0.06, 0.07, 0.95))
	ci.draw_arc(at, 20.0 * s, 0.0, TAU, 28, DANGER, 3.5 * s, true)
	Icon.paint(ci, "cup_empty" if state == "thirsty" else "bowl_empty", at, 25.0 * s, PALE)
	ci.draw_line(at + Vector2(-13, 13) * s, at + Vector2(13, -13) * s, DANGER, 4.5 * s, true)


func _bubbles(ci: CanvasItem) -> void:
	crew.talk.paint(ci, _view)


func _oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		pts.append(c + Vector2(cos(TAU * i / 14.0) * rx, sin(TAU * i / 14.0) * ry))
	ci.draw_colored_polygon(pts, col)


func _astronaut(ci: CanvasItem, view: WorldView, a: Astronaut, pos: Vector2, height: float, lift: float) -> void:
	var ground := view.cell_pos(pos, height)
	if crew.selected == a:
		ci.draw_set_transform(ground, 0.0, Vector2(1.0, 0.5))
		ci.draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 28, Color(0, 0, 0, 0.35), 8.0)
		ci.draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 28, RING, 4.0)
		ci.draw_set_transform(Vector2.ZERO)
	if a.state == "collapsed":
		_lying(ci, view, a, ground, lift)
		return
	if _on_floor(a) and a.carried_by == null:
		_lying(ci, view, a, ground, lift)
		_zeds(ci, a.head + Vector2(-34, 22), view.clock)
		return
	if a.inside != 0:
		_in_the_door(ci, view, a, ground)
		return
	if a.landing > 0.0:
		lift += 260.0 * a.landing * a.landing / 2.25
	var shrink := clampf(1.0 - lift / 160.0, 0.35, 1.0)
	_oval(ci, ground, 19.0 * shrink, 9.0 * shrink, Color(0, 0, 0, 0.3))
	var feet := ground - Vector2(0, lift)
	if a.landing > 0.0:
		_oval(ci, feet + Vector2(0, 5), 5.0, 12.0 + 4.0 * sin(view.clock * 40.0), Color(1.0, 0.75, 0.3, 0.9))
	elif a.next >= 0 and lift < 1.0:
		if a.mod("pace") < 0.75:
			# A limp: slow, and heavier on one foot.
			var s := sin(view.clock * 5.0)
			feet.y -= 4.5 * s if s > 0.0 else -1.2 * s
		else:
			feet.y -= absf(sin(view.clock * 9.0 + a.name.length())) * 3.5
	elif not a.job.is_empty() and a.next < 0 and a.job["steps"].size() > 0 and _hands_on(a.job["steps"][0]):
		# Working: a quick small nod and a few sparks.
		feet.y -= absf(sin(view.clock * 14.0)) * 2.0
		_sparks(ci, view, a, feet)
	var band := Sim.sys("band")
	if band != null:
		feet += band.sway(a)
		band.paint_on(ci, view, a, feet, false)
	var top := feet - Vector2(0, 84)
	match a.pose:
		"sit":
			_sitting(ci, view, a, feet)
			top.y += SEAT
		"stretch":
			var s := maxf(0.0, sin(view.clock * 2.4))
			Suit.draw(ci, a.look, a.trim, a.facing, view.rot, feet, Color.WHITE, Vector2(SIZE * (1.0 - 0.05 * s), SIZE * (1.0 + 0.08 * s)), 0.0, a)
			_arms_up(ci, feet, s)
			top.y -= 10.0 * s
		_: Suit.draw(ci, a.look, a.trim, a.facing, view.rot, feet, Color.WHITE, Vector2.ONE * SIZE, 0.0, a)
	if band != null:
		band.paint_on(ci, view, a, feet, true)
	# What they carry and the marks go above the hat.
	top.y -= Suit.Looks.hat_height(a) * SIZE
	a.head = top
	var load: Array = []
	for item in a.carry:
		for i in int(a.carry[item]):
			load.append(item)
	# One item large, more as a small pile.
	if load.size() == 1:
		Art.draw_item(ci, load[0], top, 30.0)
		top.y -= 20.0
	elif load.size() > 1:
		var n := mini(load.size(), 4)
		for i in n:
			Art.draw_item(ci, load[i], top + PILE[n - 2][i], 25.0)
		top.y -= 22.0 if n == 2 else 34.0
	if not a.job.is_empty() and not a.job["steps"].is_empty() and a.job["steps"][0]["do"] == "admit":
		top.y -= 34.0
	a.head = top
	if not _needs_sign(a) and a.job.get("kind", "") in ["sleep", "rest"] and a.busy > 0.0:
		_zeds(ci, top, view.clock)


func _zeds(ci: CanvasItem, top: Vector2, clock: float) -> void:
	for i in 2:
		var s := fmod(clock * 0.6 + i * 0.5, 1.0)
		_zed(ci, top + Vector2(12.0 + 10.0 * s, -18.0 * s), 5.0 + 4.0 * s, Color(1, 1, 1, 1.0 - s))


## Stepping in or out: towards the door, smaller and fainter.
func _in_the_door(ci: CanvasItem, view: WorldView, a: Astronaut, ground: Vector2) -> void:
	var f := clampf(float(Sim.get("_acc")) / Sim.TICK, 0.0, 1.0)
	var k := clampf(lerpf(a.prev_indoor, a.indoor, f), 0.0, 1.0)
	var b: Building = World.buildings.get(a.inside)
	if b == null or k >= 1.0:
		return
	var to := HouseSigns.door_at(b, b.door()) if not b.door().is_empty() else b.centre()
	var feet := ground.lerp(view.cell_pos(to, b.level), 0.75 * k)
	feet.y -= absf(sin(k * PI * 2.0)) * 3.0
	_oval(ci, feet, 19.0 * (1.0 - 0.4 * k), 9.0 * (1.0 - 0.4 * k), Color(0, 0, 0, 0.3 * (1.0 - k)))
	Suit.draw(ci, a.look, a.trim, a.facing, view.rot, feet, Color(1, 1, 1, 1.0 - k * k), Vector2.ONE * SIZE * (1.0 - 0.3 * k), 0.0, a)
	a.head = feet - Vector2(0, 84)


## On the ground with the legs out in front.
func _sitting(ci: CanvasItem, view: WorldView, a: Astronaut, feet: Vector2) -> void:
	var out := Iso.to_screen(Vector2(Iso.DIRS[a.facing]), view.rot).normalized()
	var side := Vector2(out.x, -out.y) if absf(out.x) > 0.0 else Vector2.RIGHT
	var legs := func() -> void:
		for i in [-1.0, 1.0]:
			var hip: Vector2 = feet - Vector2(0, 5) + side * 5.0 * i
			ci.draw_line(hip, hip + out * 20.0, LEGS, 9.0)
			ci.draw_circle(hip + out * 21.0, 5.5, BOOTS)
	# Behind the body when they look away from us.
	if out.y < 0.0:
		legs.call()
	Suit.draw(ci, a.look, a.trim, a.facing, view.rot, feet + Vector2(0, SEAT), Color.WHITE, Vector2.ONE * SIZE, Suit.SEATED, a)
	if out.y >= 0.0:
		legs.call()


func _arms_up(ci: CanvasItem, feet: Vector2, s: float) -> void:
	if s < 0.15:
		return
	for i in [-1.0, 1.0]:
		var shoulder := feet + Vector2(i * 15.0, -39.0)
		var hand := shoulder + Vector2(i * 5.0, -24.0 * s)
		ci.draw_line(shoulder, hand, BOOTS, 9.0)
		ci.draw_circle(hand, 5.0, BOOTS)


func _hands_on(s: Dictionary) -> bool:
	return s.has("at") and (s["do"] == "work" or s["do"] == "dismantle" or (s["do"] == "give" and s.has("given")))


func _sparks(ci: CanvasItem, view: WorldView, a: Astronaut, feet: Vector2) -> void:
	var dir := (Iso.to_screen(Vector2(Iso.DIRS[a.facing]), view.rot)).normalized()
	var at := feet + dir * 26.0 - Vector2(0, 30)
	for i in 4:
		var s := fmod(view.clock * 2.6 + i * 0.27, 1.0)
		var out := Vector2(cos(i * 2.4 + 0.4), sin(i * 2.4) - 0.5) * 16.0 * s
		ci.draw_circle(at + out, 2.8 * (1.0 - s) + 0.6, Color(1.0, 0.9, 0.5, 1.0 - s * 0.6))


func _zed(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	ci.draw_polyline(PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(-r, r), at + Vector2(r, r)]), col, 2.5)


func _warning(ci: CanvasItem, at: Vector2, state: String, clock: float) -> void:
	at.y -= absf(sin(clock * 4.0)) * 3.0
	var col := THIRST if state == "thirsty" else HUNGER
	ci.draw_circle(at, 16.0, Color(0.1, 0.08, 0.09, 0.95))
	ci.draw_arc(at, 15.0, 0.0, TAU, 24, col, 3.0)
	if state == "thirsty":
		ci.draw_circle(at + Vector2(0, 3), 6.0, col)
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-5.2, 0), at + Vector2(0, -10), at + Vector2(5.2, 0)]), col)
	else:
		# A fork and a knife.
		ci.draw_line(at + Vector2(-4, -8), at + Vector2(-4, 8), col, 2.5)
		ci.draw_line(at + Vector2(-7, -8), at + Vector2(-7, -2), col, 2.0)
		ci.draw_line(at + Vector2(-1, -8), at + Vector2(-1, -2), col, 2.0)
		ci.draw_line(at + Vector2(-7, -2), at + Vector2(-1, -2), col, 2.0)
		ci.draw_line(at + Vector2(6, -8), at + Vector2(6, 8), col, 3.0)


## A white cross on red: injured or sick.
func _plaster(ci: CanvasItem, at: Vector2) -> void:
	ci.draw_circle(at, 13.0, Color(0.1, 0.08, 0.09, 0.9))
	ci.draw_circle(at, 11.0, Color("d8483c"))
	ci.draw_rect(Rect2(at - Vector2(2.2, 7), Vector2(4.4, 14)), Color.WHITE)
	ci.draw_rect(Rect2(at - Vector2(7, 2.2), Vector2(14, 4.4)), Color.WHITE)


func _lying(ci: CanvasItem, view: WorldView, a: Astronaut, ground: Vector2, lift: float) -> void:
	# Held above the helper's head while being carried.
	var at := ground - Vector2(0, lift + (92.0 if a.carried_by != null else 0.0))
	if a.carried_by == null:
		_oval(ci, at + Vector2(0, 2), 42.0, 13.0, Color(0, 0, 0, 0.3))
	ci.draw_set_transform(at + Vector2(-31, 0), PI * 0.5, Vector2(0.8, 1.0))
	Suit.draw(ci, a.look, a.trim, 0, 0, Vector2.ZERO, Color(0.86, 0.82, 0.86), Vector2.ONE * SIZE, 0.0, a, false)
	ci.draw_set_transform(Vector2.ZERO)
	a.head = at - Vector2(0, 52)


func _grave(ci: CanvasItem, view: WorldView, cell: Vector2) -> void:
	var p := view.cell_pos(cell)
	_oval(ci, p + Vector2(0, 2), 27.0, 12.0, Color(0, 0, 0, 0.28))
	_oval(ci, p, 22.0, 9.0, Color(0.42, 0.27, 0.22))
	var stone := PackedVector2Array([p + Vector2(-13, 0), p + Vector2(-13, -30), p + Vector2(-8, -39), p + Vector2(0, -42),
		p + Vector2(8, -39), p + Vector2(13, -30), p + Vector2(13, 0)])
	var side := PackedVector2Array()
	for v in stone:
		side.append(v + Vector2(5, -3))
	ci.draw_colored_polygon(side, Color(0.45, 0.46, 0.5))
	ci.draw_colored_polygon(stone, Color(0.76, 0.77, 0.8))
	ci.draw_line(p + Vector2(0, -34), p + Vector2(0, -14), Color(0.35, 0.36, 0.4), 3.5)
	ci.draw_line(p + Vector2(-6, -27), p + Vector2(6, -27), Color(0.35, 0.36, 0.4), 3.5)
