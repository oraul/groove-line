extends RefCounted
## Draws the space elevator: a tower of five stages, the cable into the sky, lamps that keep the colour of
## every family sent up so far, scaffolding around the stage being built, and the cabins of a shipment.
##
## The tower is one drawable standing on the middle of its site, so what is in front of it covers it and
## what is behind it is covered. Nothing is drawn while no part of it is on the screen.

const Pictures := preload("res://src/systems/fx/pictures.gd")

## Stages, bottom to top; each is a list of [sprite, scale, height it adds in pixels].
const STAGES := [
	[["rocket_baseB", 2.15, 172.0]],
	[["structure_detailed", 1.34, 98.0], ["structure_detailed", 1.34, 98.0], ["structure_detailed", 1.12, 82.0], ["structure_detailed", 1.12, 82.0]],
	[["rocket_fuelA", 1.4, 57.0], ["structure_diagonal", 0.96, 70.0], ["structure_diagonal", 0.96, 70.0]],
	[["rocket_fuelA", 1.3, 53.0], ["rocket_sidesA", 1.3, 101.0]],
	[["rocket_finsB", 1.3, 69.0], ["rocket_fuelB", 1.0, 73.0], ["rocket_topB", 1.0, 75.0]],
]
## Where a stage wears its ring of lamps: [height above the bottom of the stage, half width].
const LAMPS := [[140.0, 88.0], [198.0, 74.0], [38.0, 60.0], [78.0, 55.0], [82.0, 43.0]]
## Light of each family, in the order of the elevator's sections.
const FAMILY := [Color("ffe27a"), Color("ff6a5c"), Color("6fe08e"), Color("ffa03c"), Color("a992ff")]
const CABLE := Color(0.9, 0.94, 1.0)
const CABLE_LENGTH := 2600.0
const STEEL := Color("c9a24a")
const STEEL_DARK := Color("7d6334")
const PLANK := Color("e0c48a")
const BEACON := Color(1.0, 0.25, 0.2)
## Seconds the first cabin stands lit up before it leaves, and how long its ride lasts.
const CHARGE := 2.2
const RIDE := 5.2
## The final shipment sends one cabin for each family, this many seconds apart (four beats).
const APART := 60.0 / 104.0 * 4.0
const FINAL := 6
const TRAIL := 620.0

## Cabins under way: [seconds from the start of the shipment to lift-off, colour, size].
var _cabins: Array = []
## The ride completes a shipment, so the lamps of its stage come on with it.
var _completes: bool = false
var _since: float = -1.0
## Stage -> height of its bottom. One more entry for the top.
var _floors: Array = [0.0]


func _init() -> void:
	for s in STAGES:
		var h: float = _floors.back()
		for p in s:
			h += p[2]
		_floors.append(h)


## Height of a tower of `sections` stages, in pixels.
func height(sections: int) -> float:
	return _floors[clampi(sections, 0, STAGES.size())]


## Lift-off times of a shipment, in seconds after it was sent. Only its last load is `complete`.
static func launches(index: int, complete: bool = true) -> Array:
	if index != FINAL or not complete:
		return [CHARGE]
	return range(FAMILY.size()).map(func(i: int) -> float: return CHARGE + 0.7 + i * APART)


static func colour_of(index: int) -> Color:
	return FAMILY[index] if index >= 0 and index < FAMILY.size() else Color(1.0, 0.95, 0.85)


func start_ride(index: int, complete: bool = true) -> void:
	_cabins = []
	_completes = complete
	var at := launches(index, complete)
	for i in at.size():
		_cabins.append([at[i], colour_of(i if index == FINAL and complete else index), 1.0])
	_since = -1.0


## A small cabin in the colour of a family. It does not get in the way of a large one.
func start_small(family: int) -> void:
	if riding():
		return
	_cabins = [[CHARGE, colour_of(family), 0.62]]
	_completes = false
	_since = -1.0


func stop_ride() -> void:
	_cabins = []
	_since = -1.0


func riding() -> bool:
	return not _cabins.is_empty()


## `share` is how much of the next stage was delivered (0..1), or below zero when none is being built.
## `shipped` counts the shipments sent.
func collect(view: WorldView, out: Array, b: Building, sections: int, share: float, shipped: int) -> void:
	var ride := -1.0
	if not _cabins.is_empty():
		if _since < 0.0:
			_since = view.clock
		ride = view.clock - _since
		if ride < CHARGE and _completes:
			# The new light comes on as the cabin leaves.
			shipped -= 1
		if ride > float(_cabins.back()[0]) + RIDE + 1.0:
			_cabins = []
			_since = -1.0
	if sections <= 0 and share < 0.0:
		return
	var foot := view.cell_pos(b.centre(), float(b.level))
	var half := view.get_viewport_rect().size * 0.5 / view.zoom
	var seen := Rect2(view.cell_pos(view.focus) - half, half * 2.0).grow(40.0)
	var top := foot.y - height(sections) - (CABLE_LENGTH if sections >= 3 or not _cabins.is_empty() else 200.0)
	if sections > 0 and seen.intersects(Rect2(foot.x - 60.0, foot.y - 260.0, 900.0, 320.0)):
		# On the ground, under everything that stands on it.
		view.add_custom(out, b.centre(), float(b.level), _shadow.bind(foot, height(sections), sections >= 3), -1500.0)
	if seen.intersects(Rect2(foot.x - 260.0, top, 520.0, foot.y + 110.0 - top)):
		view.add_custom(out, b.centre(), float(b.level), _paint.bind(view, b, foot, sections, share, shipped, ride, maxf(top, seen.position.y)), 0.2)


## The shadow falls to the right and gets lighter with the distance.
func _shadow(ci: CanvasItem, foot: Vector2, h: float, cable: bool) -> void:
	var along := Vector2(0.78, -0.2)
	var at := foot + Vector2(30, -8)
	var mid := at + along * h * 0.2
	var tip := at + along * h * 0.8
	var near := Color(0.06, 0.02, 0.04, 0.34)
	var far := Color(near, 0.27)
	var end := Color(near, 0.09)
	ci.draw_polygon(PackedVector2Array([at - Vector2(0, 48), mid - Vector2(0, 30), mid + Vector2(0, 30), at + Vector2(0, 48)]), PackedColorArray([near, far, far, near]))
	ci.draw_polygon(PackedVector2Array([mid - Vector2(0, 30), tip - Vector2(0, 13), tip + Vector2(0, 13), mid + Vector2(0, 30)]), PackedColorArray([far, end, end, far]))
	if cable:
		ci.draw_polyline_colors(PackedVector2Array([tip, tip + along * 420.0]), PackedColorArray([end, Color(near, 0.0)]), 5.0)


func _paint(ci: CanvasItem, view: WorldView, b: Building, foot: Vector2, sections: int, share: float, shipped: int, ride: float, sky: float) -> void:
	var turn := b.facing
	var clock := view.clock
	var top := height(sections)
	if sections >= 2:
		_guys(ci, foot)
	if sections >= 3:
		_cable(ci, view, foot - Vector2(0, top), sky, clock, shipped)
	for i in sections:
		var at: float = _floors[i]
		for p in STAGES[i]:
			Art.draw_sprite(ci, p[0], turn, view.rot, foot - Vector2(0, at), Color.WHITE, p[1])
			at += p[2]
	if share >= 0.0 and sections < STAGES.size():
		_site(ci, view, turn, foot, sections, share, clock)
	if sections >= 5:
		# The control station listens to the sky.
		Art.draw_sprite(ci, "satelliteDish", turn, view.rot, foot + Vector2(-46, -float(_floors[4]) - 40.0), Color.WHITE, 0.85)
		Art.draw_sprite(ci, "satelliteDish", turn + 1, view.rot, foot + Vector2(48, -float(_floors[4]) - 62.0), Color.WHITE, 0.7)
	if sections >= 4 and ride < 0.0:
		# The cabin waits at its dock.
		Art.draw_sprite(ci, "monorail_trainBox", turn, view.rot, foot - Vector2(0, float(_floors[3]) + 6.0), Color.WHITE, 0.62)
	for i in sections:
		_lamps(ci, view, foot - Vector2(0, float(_floors[i])), i, i < shipped, clock)
	if share < 0.0 or sections >= STAGES.size():
		_beacon(ci, view, foot - Vector2(0, top + 6.0), clock)
	if ride >= 0.0:
		_ride(ci, view, turn, foot, top, sections, ride)


func _beacon(ci: CanvasItem, view: WorldView, at: Vector2, clock: float) -> void:
	var on := pow(maxf(0.0, sin(clock * 2.4)), 3.0)
	ci.draw_circle(at, 5.0, Color(0.35, 0.08, 0.08))
	var col := Pictures.lit(BEACON, view.ambient)
	Pictures.draw(ci, Pictures.SOFT, at, Vector2(120, 120), Color(col, 0.75 * on))
	Pictures.draw(ci, Pictures.DISC, at, Vector2(13, 13), Color(col, 0.35 + 0.65 * on))


## A ring of lamps around a stage: pale until its family has gone up, then in the family's colour.
func _lamps(ci: CanvasItem, view: WorldView, foot: Vector2, stage: int, lit: bool, clock: float) -> void:
	var up: float = LAMPS[stage][0]
	var wide: float = LAMPS[stage][1]
	var col := Pictures.lit(FAMILY[stage], view.ambient)
	if lit:
		var breath := 0.42 + 0.1 * sin(clock * 1.6 + stage * 1.3)
		Pictures.draw(ci, Pictures.SOFT, foot - Vector2(0, up), Vector2(wide * 3.4, wide * 1.9), Color(col, breath))
	for k in 5:
		var a := PI * (0.06 + 0.22 * k)
		var at := foot + Vector2(cos(a) * wide, sin(a) * wide * 0.42 - up)
		ci.draw_circle(at, 7.5, Color(0.13, 0.12, 0.15))
		if lit:
			Pictures.draw(ci, Pictures.SOFT, at, Vector2(46, 46), Color(col, 0.8))
			ci.draw_circle(at, 5.5, col)
			ci.draw_circle(at - Vector2(1.5, 1.5), 2.2, Color(1, 1, 1, 0.9))
		else:
			ci.draw_circle(at, 4.5, Color(0.45, 0.46, 0.5))


## Ropes from the frame down to the corners of the site.
func _guys(ci: CanvasItem, foot: Vector2) -> void:
	var from := foot - Vector2(0, float(_floors[2]) - 20.0)
	for to in [Vector2(-172, 0), Vector2(172, 0), Vector2(0, -78)]:
		ci.draw_line(from, foot + to, Color(0.2, 0.18, 0.2, 0.55), 3.0)
		ci.draw_circle(foot + to, 6.0, Color(0.25, 0.24, 0.27))


## The cable sways slowly, more the higher it gets. Lights climb it, one for each family sent up and one white.
func _cable(ci: CanvasItem, view: WorldView, from: Vector2, sky: float, clock: float, shipped: int) -> void:
	var length := clampf(from.y - sky, 0.0, CABLE_LENGTH)
	if length < 4.0:
		return
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var n := clampi(int(length / 70.0), 4, 26)
	for i in n + 1:
		var h := length * i / n
		pts.append(from + Vector2(_sway(h, clock), -h))
		cols.append(Color(CABLE, 1.0 - 0.85 * h / CABLE_LENGTH))
	ci.draw_polyline(pts, Color(0.1, 0.09, 0.13, 0.35), 9.0)
	ci.draw_polyline_colors(pts, cols, 4.5)
	var lights := 1 + mini(shipped, FAMILY.size())
	for i in lights:
		var h := fposmod(clock * 95.0 + i * CABLE_LENGTH * 0.5 / lights, CABLE_LENGTH * 0.5)
		if h > length:
			continue
		var col := Pictures.lit(FAMILY[i - 1] if i > 0 else Color.WHITE, view.ambient)
		var at := from + Vector2(_sway(h, clock), -h)
		Pictures.draw(ci, Pictures.SOFT, at, Vector2(58, 58), Color(col, 0.75))
		Pictures.draw(ci, Pictures.DISC, at, Vector2(12, 12), col)


static func _sway(h: float, clock: float) -> float:
	var k := minf(h / 900.0, 1.0)
	return sin(clock * 0.7 - h * 0.0016) * 17.0 * k * k + sin(clock * 1.9 - h * 0.006) * 1.6 * k


# ---------------------------------------------------------------- the stage being built

## The next stage inside its scaffolding: a faint outline of it, and as much of the real thing as was delivered.
func _site(ci: CanvasItem, view: WorldView, turn: int, foot: Vector2, stage: int, share: float, clock: float) -> void:
	var pieces: Array = STAGES[stage]
	var base: float = _floors[stage]
	var tall: float = _floors[stage + 1] - base
	var wide := 0.0
	for p in pieces:
		wide = maxf(wide, 46.0 * p[1] + 26.0)
	if stage == 0:
		wide = 132.0
	var up := maxf(tall * minf(share + 0.22, 1.0), 60.0)
	_scaffold(ci, foot - Vector2(0, base), wide, up, false)
	var left := share * pieces.size()
	var at := base
	for p in pieces:
		var spot := foot - Vector2(0, at)
		if left >= 1.0:
			Art.draw_sprite(ci, p[0], turn, view.rot, spot, Color.WHITE, p[1])
		else:
			Art.draw_sprite(ci, p[0], turn, view.rot, spot, Color(0.6, 0.85, 1.0, 0.2 + 0.05 * sin(clock * 2.0)), p[1])
			if left > 0.0:
				_grown(ci, view, p, turn, spot, left)
		left -= 1.0
		at += p[2]
	_scaffold(ci, foot - Vector2(0, base), wide, up, true)
	_crane(ci, foot - Vector2(0, base + up), wide, clock)


## The lowest part of a sprite.
func _grown(ci: CanvasItem, view: WorldView, p: Array, turn: int, at: Vector2, part: float) -> void:
	var s: Array = Art.sprites.get(p[0] + "_" + Iso.suffix(turn, view.rot), [])
	if s.is_empty():
		return
	var h: float = s[3] * clampf(part, 0.0, 1.0)
	var skip: float = s[3] - h
	ci.draw_texture_rect_region(Art.texture, Rect2(at + Vector2(s[4], s[5] + skip) * p[1], Vector2(s[2], h) * p[1]),
		Rect2(s[0], s[1] + skip, s[2], h))


## Poles at four corners with rungs and braces; the far half is drawn before the stage, the near half after it.
func _scaffold(ci: CanvasItem, foot: Vector2, wide: float, tall: float, front: bool) -> void:
	var corner := Vector2(0, wide * 0.5 if front else -wide * 0.5)
	var ends := [foot + Vector2(-wide, 0), foot + corner, foot + Vector2(wide, 0)]
	var col := STEEL if front else STEEL_DARK
	for e in (ends if front else [ends[1]]):
		ci.draw_line(e, e - Vector2(0, tall), col, 5.0)
	var rows := maxi(1, int(tall / 46.0))
	for r in range(1, rows + 1):
		var y := Vector2(0, tall * r / rows)
		for k in 2:
			ci.draw_line(ends[k] - y, ends[k + 1] - y, col, 3.5)
			if front and (r + k) % 2 == 0:
				ci.draw_line(ends[k] - y, ends[k + 1] - y + Vector2(0, tall / rows), Color(col.darkened(0.15), 0.85), 2.5)
	if front:
		var y := Vector2(0, tall * maxi(rows - 1, 1) / rows)
		for k in 2:
			ci.draw_line(ends[k] - y + Vector2(0, -4), ends[k + 1] - y + Vector2(0, -4), PLANK, 8.0)


## A small crane on the scaffolding that swings a load to and fro.
func _crane(ci: CanvasItem, top: Vector2, wide: float, clock: float) -> void:
	var foot := top + Vector2(wide, 0)
	var head := foot - Vector2(0, 58)
	var swing := cos(clock * 0.6)
	var arm := head + Vector2(-84.0 - 26.0 * swing, -8.0 + 14.0 * swing)
	ci.draw_line(foot, head, STEEL, 7.0)
	ci.draw_line(head - (arm - head) * 0.3, arm, STEEL, 6.0)
	ci.draw_line(head - Vector2(0, 14), arm, STEEL_DARK, 2.0)
	var drop := 26.0 + 14.0 * sin(clock * 0.9)
	ci.draw_line(arm, arm + Vector2(0, drop), Color(0.15, 0.13, 0.15), 2.0)
	ci.draw_rect(Rect2(arm + Vector2(-11, drop), Vector2(22, 14)), Color("d8dde8"))
	ci.draw_rect(Rect2(arm + Vector2(-11, drop + 10), Vector2(22, 4)), Color("8f97a8"))


# ---------------------------------------------------------------- shipments

func _ride(ci: CanvasItem, view: WorldView, turn: int, foot: Vector2, top: float, sections: int, ride: float) -> void:
	var dock: float = _floors[3] + 6.0 if sections >= 4 else 0.0
	for c in _cabins:
		var t: float = ride - float(c[0])
		# Later cabins of the final shipment come into the dock shortly before they leave.
		if t < -CHARGE - 0.8 or t > RIDE + 0.9:
			continue
		var col := Pictures.lit(c[1], view.ambient)
		var warm := clampf(1.0 + t / CHARGE, 0.0, 1.0)
		var k := clampf(t / RIDE, 0.0, 1.0)
		# Slow at first, then faster and faster.
		var h := dock + (top - dock + CABLE_LENGTH * 0.75) * (k * k * (0.25 + 0.75 * k))
		var spot := foot + Vector2(_sway(maxf(0.0, h - top), view.clock), 26.0 * (1.0 - minf(1.0, h / 140.0)) - h)
		var fade := clampf((RIDE + 0.9 - t) / 0.9, 0.0, 1.0)
		if t > 0.0:
			_trail(ci, spot, h - dock, col, fade)
		if k >= 1.0:
			continue
		var pulse := 0.85 + 0.15 * sin(view.clock * 9.0)
		Pictures.draw(ci, Pictures.SOFT, spot - Vector2(0, 32), Vector2(330, 330) * (0.6 + 0.4 * warm) * float(c[2]), Color(col, 0.6 * warm * pulse))
		Art.draw_sprite(ci, "monorail_trainBox", turn, view.rot, spot, Color(1.0 + 0.2 * warm, 1.0 + 0.2 * warm, 1.0 + 0.2 * warm), 0.85 * float(c[2]))
		Pictures.draw(ci, Pictures.SOFT, spot - Vector2(0, 34) * float(c[2]), Vector2(110, 90) * float(c[2]), Color(col.lightened(0.6), 0.38 * warm * pulse))
		if t > 0.0:
			Pictures.draw(ci, Pictures.SOFT, spot + Vector2(0, 8), Vector2(76, 110), Color(col.lightened(0.6), 0.9))


## The glow a cabin leaves behind.
func _trail(ci: CanvasItem, spot: Vector2, climbed: float, col: Color, fade: float) -> void:
	var length := minf(climbed, TRAIL)
	if length < 6.0:
		return
	var steps := 7
	for w in [[46.0, 0.2], [20.0, 0.38], [7.0, 0.85]]:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in steps + 1:
			pts.append(spot + Vector2(0, length * i / steps))
			cols.append(Color(col.lightened(0.5) if w[0] < 10.0 else col, w[1] * fade * (1.0 - float(i) / steps)))
		ci.draw_polyline_colors(pts, cols, w[0])
