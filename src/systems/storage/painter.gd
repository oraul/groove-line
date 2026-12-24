extends RefCounted
## What lies in storage, on the map: goods stacked on a pallet, a heap for goods on the ground, and above the other
## storage buildings a small sign with the two most common items and a bar for how full they are.

const Marks := preload("res://src/systems/production/marks.gd")

## Below this zoom the signs are left out.
const SIGN_FROM := 0.42
const WOOD := Color("b98a5a")
const BACK := Color(0.09, 0.07, 0.09, 0.86)
const ROOM := Color("8fd0a0")
const NEARLY := Color("ffc04a")
const FULL := Color("ff7a62")
const EMPTY := Color(1, 1, 1, 0.45)
## Units one token on a pallet stands for, and where the stacks are, back to front.
const UNITS := 3
const STACKS := [Vector2(-0.19, -0.19), Vector2(0.19, -0.19), Vector2(-0.19, 0.19), Vector2(0.19, 0.19)]
const TOKEN := 30.0
const TIER := 13.0
const DECK := 9.0
## Places of the tokens of a heap, from the bottom up.
const HEAP := [Vector2(-20, -2), Vector2(20, -2), Vector2(0, 7), Vector2(0, -8), Vector2(-10, -14), Vector2(11, -14), Vector2(0, -27)]

var _box := StyleBoxFlat.new()


func _init() -> void:
	_box.bg_color = BACK


func collect(view: WorldView, out: Array) -> void:
	for b: Building in view.visible_buildings:
		var c := b.cls()
		if c == "pile":
			view.add_custom(out, b.centre(), float(b.level), _heap.bind(view, b), 0.05)
		elif c == "storage":
			if b.def.get("sprite", "") == "":
				view.add_custom(out, b.centre(), float(b.level), _pallet.bind(view, b))
			elif b.built and view.zoom >= SIGN_FROM and not b.remove_marked:
				view.add_sign(_sign.bind(view, b))


## Tokens to draw: each kind in turn, as many as it is worth.
static func tokens(inv: Dictionary, units: int, most: int) -> Array:
	var out: Array = []
	for k in inv:
		for i in ceili(float(inv[k]) / units):
			if out.size() < most:
				out.append(k)
	return out


func _pallet(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var tint := Color.WHITE
	if not b.built:
		tint = WorldView.BLUEPRINT
	elif b.remove_marked:
		tint = WorldView.REMOVING
	var at := func(p: Vector2, h: float) -> Vector2:
		return view.cell_pos(b.centre() + Iso.rot_vec(p, (4 - view.rot) & 3), float(b.level)) - Vector2(0, h)
	draw_pallet(ci, at, b.inv, tint)


## A wooden deck with goods on it. `at` turns a place on the cell, with +x and +y towards the viewer, and a height
## into a position to draw at; `k` scales the goods.
static func draw_pallet(ci: CanvasItem, at: Callable, inv: Dictionary, tint: Color = Color.WHITE, k: float = 1.0) -> void:
	var slab := func(r: Rect2, low: float, high: float, col: Color) -> void:
		var e := r.end
		var q := r.position
		ci.draw_colored_polygon(PackedVector2Array([at.call(Vector2(q.x, e.y), high), at.call(e, high), at.call(e, low), at.call(Vector2(q.x, e.y), low)]), col.darkened(0.35) * tint)
		ci.draw_colored_polygon(PackedVector2Array([at.call(e, high), at.call(Vector2(e.x, q.y), high), at.call(Vector2(e.x, q.y), low), at.call(e, low)]), col.darkened(0.5) * tint)
		ci.draw_colored_polygon(PackedVector2Array([at.call(q, high), at.call(Vector2(e.x, q.y), high), at.call(e, high), at.call(Vector2(q.x, e.y), high)]), col * tint)
	for y in [-0.4, -0.06, 0.28]:
		slab.call(Rect2(-0.42, y, 0.84, 0.12), 0.0, 5.0, WOOD.darkened(0.3))
	for i in 5:
		slab.call(Rect2(-0.42 + i * 0.176, -0.42, 0.136, 0.84), 5.0, DECK, WOOD if i % 2 == 0 else WOOD.lightened(0.08))
	var list := tokens(inv, UNITS, 12)
	for s in STACKS.size():
		var i := s
		var tier := 0
		while i < list.size():
			Art.draw_item(ci, list[i], at.call(STACKS[s], DECK + 6.0 + tier * TIER), TOKEN * k)
			i += STACKS.size()
			tier += 1


func _heap(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var p := view.cell_pos(b.centre(), float(b.level))
	ci.draw_colored_polygon(Art._ellipse(p + Vector2(0, 4), 42.0, 21.0, 18), Color(0.08, 0.04, 0.04, 0.35))
	# One of everything first, so nothing hides in the heap.
	var list: Array = b.inv.keys().slice(0, HEAP.size())
	list.append_array(tokens(b.inv, 4, HEAP.size() * 2))
	for i in clampi(ceili(b.count(b.inv) / 4.0), mini(b.inv.size(), HEAP.size()), HEAP.size()):
		if i < list.size():
			Art.draw_item(ci, list[i], p + HEAP[i], 32.0)


## The most common items first, at most `n`.
static func top_items(inv: Dictionary, n: int = 2) -> Array:
	var keys := inv.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return int(inv[x]) > int(inv[y]) if int(inv[x]) != int(inv[y]) else x < y)
	return keys.slice(0, n)


static func fill_color(part: float) -> Color:
	return FULL if part >= 0.98 else (NEARLY if part >= 0.8 else ROOM)


func _sign(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var s := Marks.scale_for(view.zoom)
	var storage := Sim.sys("storage")
	var part: float = clampf(storage.fill(b), 0.0, 1.0)
	var top := top_items(b.inv)
	var wide := (34.0 + 26.0 * maxi(0, top.size() - 1)) * s
	var half := Vector2(maxf(wide, 40.0 * s) * 0.5, (19.0 if not top.is_empty() else 7.0) * s)
	var mid := view.cell_pos(b.centre(), float(b.level)) + Vector2(0, Marks.top_of(b, view.rot) + 8.0) - Vector2(0, half.y)
	_box.set_corner_radius_all(roundi(minf(half.y, 9.0 * s)))
	ci.draw_style_box(_box, Rect2(mid - half, half * 2.0))
	for i in top.size():
		Art.draw_item(ci, top[i], mid + Vector2((i - (top.size() - 1) * 0.5) * 27.0, -5.0) * s, 23.0 * s)
	var bar := Rect2(mid.x - half.x + 5.0 * s, mid.y + half.y - 9.0 * s, half.x * 2.0 - 10.0 * s, 5.0 * s)
	if b.data.get("clearing", false):
		ci.draw_rect(bar, EMPTY)
		return
	ci.draw_rect(bar, Color(1, 1, 1, 0.22))
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * part, bar.size.y)), fill_color(part))
