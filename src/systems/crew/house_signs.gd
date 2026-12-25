extends RefCounted
## What the player sees of the buildings the crew lives in: a mat on the ground at every door, a door on walls whose
## picture has none, little heads above the roof for who is inside with what they do there, and above the place where
## the crew eats and drinks how many bottles and portions are left.

const Marks := preload("res://src/systems/production/marks.gd")
const Icon := preload("res://src/ui/icon.gd")
const Suit := preload("res://src/systems/crew/suit.gd")
const Indoors := preload("res://src/systems/crew/indoors.gd")
const Astronaut := preload("res://src/systems/crew/astronaut.gd")

## Mats lie with the pads of the ports: under everything that stands.
const FLOOR_DEPTH := -1000.0
const MAT := Color(0.95, 0.90, 0.80)
const MAT_DARK := Color(0.16, 0.12, 0.12)
## The mat, in cells: away from the middle of the door's cell, and across.
const MAT_AT := Rect2(0.56, -0.3, 0.34, 0.6)
const STRIPES := 3
const DOOR_WIDE := 0.44
const DOOR_HIGH := 46.0
const DOOR_FRAME := Color("f4e6cf")
const DOOR_PANE := Color("3a4250")

## Below these zooms the signs and the heads are left out.
const SIGN_FROM := 0.32
const HEADS_FROM := 0.32
const MOST_HEADS := 4
const BACK := Color(0.09, 0.07, 0.09, 0.9)
const WHITE := Color(0.97, 0.95, 0.92)
const AMBER := Color("ffc04a")
const RED := Color("ff6a58")
const BOTTLE := Color("7ccbff")
const BOWL := Color("ffb868")
const DOING := {"drink": ["cup", BOTTLE], "eat": ["bowl", BOWL], "sleep": ["zed", Color("cfd6ff")], "heal": ["plus", Color("8ef0a0")],
	"care": ["plus", Color("8ef0a0")]}

var crew: Node
var _houses: Array = []
var _count_at: int = -1000
## "water" and "food" -> 0..2, see needs.scarce(); looked up again now and then.
var _short := {"water": 0, "food": 0}
var _box := StyleBoxFlat.new()


func _init(owner: Node) -> void:
	crew = owner
	_box.bg_color = BACK
	_box.set_border_width_all(2)


func collect(view: WorldView, out: Array) -> void:
	_houses.clear()
	for places in [crew.work.bed_homes, crew.work.canteens, crew.work.medbays]:
		for id in places:
			var b: Building = places[id]
			if view.is_cell_visible(b.centre()):
				_houses.append(b)
	if _houses.is_empty():
		return
	var tick: int = World.tick
	if tick - _count_at >= 10 or tick < _count_at:
		_count_at = tick
		_short["water"] = crew.needs.scarce("water")
		_short["food"] = crew.needs.scarce("food")
	out.append([FLOOR_DEPTH, 1, _mats.bind(view)])
	var tables: bool = not crew.work.canteens.is_empty()
	for b: Building in _houses:
		var d := b.door()
		if d.is_empty():
			continue
		var turned: int = (int(d["dir"]) + view.rot) & 3
		if turned >= 2 and b.level == 0:
			# Behind the building: shines through it a little.
			view.add_custom(out, b.centre(), b.level, _mat.bind(view, b, d, 0.4), 0.05)
		elif b.def.get("door", {}).has("wall"):
			view.add_custom(out, b.centre(), b.level, _door.bind(view, b, d), 0.04)
		if view.zoom < SIGN_FROM:
			continue
		var up := 0.0
		if b.cls() == "canteen" or (b.cls() == "hub" and not tables and _feeds(b)):
			view.add_sign(_stock.bind(view, b))
			up = 40.0
		if view.zoom >= HEADS_FROM:
			var who: Array = crew.astronauts.filter(func(a: Astronaut) -> bool: return a.inside == b.id and a.indoor > 0.5)
			if not who.is_empty():
				view.add_sign(_heads.bind(view, b, who, up))


## The hub carries the sign while its landing supplies last, and when nobody has anything left.
func _feeds(hub: Building) -> bool:
	return crew.needs.table() in ["hub", ""] or hub.inv.has("drinking_water")


# ---------------------------------------------------------------- doors

## Where the door is drawn: the def's cell, moved towards the middle of the wall.
static func door_at(b: Building, d: Dictionary) -> Vector2:
	var at := Vector2(d["cell"])
	var v := Vector2(Iso.DIRS[(int(d["dir"]) + 1) & 3])
	var to_middle := (b.centre() - at).dot(v)
	return at + v * clampf(to_middle, -float(d["shift"]), float(d["shift"]))


func _mats(ci: CanvasItem, view: WorldView) -> void:
	for b: Building in _houses:
		var d := b.door()
		if not d.is_empty():
			_mat(ci, view, b, d, 0.92)


func _mat(ci: CanvasItem, view: WorldView, b: Building, d: Dictionary, alpha: float) -> void:
	var from := door_at(b, d)
	var u := Vector2(Iso.DIRS[d["dir"]])
	var v := Vector2(-u.y, u.x)
	var quad := func(r: Rect2) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for p: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			pts.append(view.cell_pos(from + u * p.x + v * p.y, b.level))
		return pts
	ci.draw_colored_polygon(quad.call(MAT_AT.grow(0.04)), Color(MAT_DARK, 0.75 * alpha))
	ci.draw_colored_polygon(quad.call(MAT_AT), Color(MAT, alpha))
	for i in STRIPES:
		var x := MAT_AT.position.x + MAT_AT.size.x * (i + 0.72) / (STRIPES + 0.45)
		ci.draw_colored_polygon(quad.call(Rect2(x, MAT_AT.position.y + 0.06, 0.035, MAT_AT.size.y - 0.12)), Color(MAT_DARK, 0.6 * alpha))


## A door in the wall of a building whose picture shows none. `door.wall` is how far the wall stands back from the
## edge of the cell.
func _door(ci: CanvasItem, view: WorldView, b: Building, d: Dictionary) -> void:
	var u := Vector2(Iso.DIRS[d["dir"]])
	var v := Vector2(-u.y, u.x)
	var foot := door_at(b, d) + u * (0.5 - float(b.def["door"]["wall"]))
	var rise := Vector2(0, float(b.def["door"].get("step", 8.0)))
	var pane := func(wide: float, high: float, low: float) -> PackedVector2Array:
		var l := view.cell_pos(foot - v * wide * 0.5, b.level) - rise
		var r := view.cell_pos(foot + v * wide * 0.5, b.level) - rise
		return PackedVector2Array([l - Vector2(0, low), r - Vector2(0, low), r - Vector2(0, high), l - Vector2(0, high)])
	ci.draw_colored_polygon(pane.call(DOOR_WIDE + 0.12, DOOR_HIGH + 5.0, 0.0), DOOR_FRAME)
	var busy: bool = crew.astronauts.any(func(a: Astronaut) -> bool: return a.inside == b.id)
	ci.draw_colored_polygon(pane.call(DOOR_WIDE, DOOR_HIGH, 0.0), DOOR_PANE.lerp(Color("ffcf80"), 0.7) if busy else DOOR_PANE)
	ci.draw_colored_polygon(pane.call(DOOR_WIDE * 0.62, DOOR_HIGH - 8.0, DOOR_HIGH * 0.52), Color("9fd0e6") if not busy else Color("fff0c8"))


# ---------------------------------------------------------------- signs above the roof

func _roof(view: WorldView, b: Building) -> Vector2:
	return view.cell_pos(b.centre(), b.level) + Vector2(0, Marks.top_of(b, view.rot))


func _pill(ci: CanvasItem, mid: Vector2, half: Vector2, rim: Color, s: float) -> void:
	_box.border_color = rim
	_box.set_border_width_all(maxi(1, roundi(2.0 * s)))
	_box.set_corner_radius_all(roundi(half.y))
	ci.draw_style_box(_box, Rect2(mid - half, half * 2.0))
	ci.draw_colored_polygon(PackedVector2Array([mid + Vector2(-6 * s, half.y - 1), mid + Vector2(6 * s, half.y - 1), mid + Vector2(0, half.y + 7 * s)]), rim)


## What the numbers above a building say: [[icon, text, colour, tint]].
func stock_of(b: Building) -> Array:
	var out: Array = []
	for e in [["water", "bottle", BOTTLE, int(b.inv.get("drinking_water", 0))],
			["food", "bowl", BOWL, int(b.inv.get("meal", 0)) + int(b.inv.get("ration", 0))]]:
		var col: Color = RED if e[3] <= 0 else (AMBER if _short[e[0]] > 0 else WHITE)
		out.append([e[1], str(e[3]), col, e[2] if e[3] > 0 else RED])
	return out


func _stock(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var s := Marks.scale_for(view.zoom)
	var font := ThemeDB.fallback_font
	var px := roundi(22.0 * s)
	var parts := stock_of(b)
	var wide := 14.0 * s
	for p in parts:
		p.append(font.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		wide += 26.0 * s + float(p[4]) + 10.0 * s
	var rim := Color(1, 1, 1, 0.25)
	for p in parts:
		if p[2] == RED or (p[2] == AMBER and rim != RED):
			rim = p[2]
	var mid := _roof(view, b) - Vector2(0, 24.0 * s)
	_pill(ci, mid, Vector2(wide * 0.5, 17.0 * s), rim, s)
	var x := mid.x - wide * 0.5 + 10.0 * s
	for p in parts:
		Icon.paint(ci, p[0], Vector2(x + 11.0 * s, mid.y), 24.0 * s, p[3])
		x += 25.0 * s
		ci.draw_string(font, Vector2(x, mid.y + 8.0 * s), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, p[2])
		x += float(p[4]) + 11.0 * s


func _heads(ci: CanvasItem, view: WorldView, b: Building, who: Array, up: float) -> void:
	var s := Marks.scale_for(view.zoom)
	var n := mini(who.size(), MOST_HEADS)
	var more := who.size() - n
	var each := 38.0 * s
	var wide := each * n + 10.0 * s + (30.0 * s if more > 0 else 0.0)
	var mid := _roof(view, b) - Vector2(0, (27.0 + up) * s)
	_pill(ci, mid, Vector2(wide * 0.5, 21.0 * s), Color(1, 1, 1, 0.3), s)
	var x := mid.x - wide * 0.5 + 5.0 * s
	for i in n:
		var a: Astronaut = who[i]
		Suit.bust(ci, a.look, a.trim, Rect2(x + 1.0 * s, mid.y - 17.0 * s, 28.0 * s, 33.0 * s), Color.WHITE, a)
		var what: Array = DOING.get(Indoors.doing(a), [])
		if not what.is_empty():
			var at := Vector2(x + 28.0 * s, mid.y + 9.0 * s)
			ci.draw_circle(at, 10.5 * s, Color(0.05, 0.04, 0.06))
			Icon.paint(ci, what[0], at, 16.0 * s, what[1])
		x += each
	if more > 0:
		ci.draw_string(ThemeDB.fallback_font, Vector2(x + 2.0 * s, mid.y + 7.0 * s), "+%d" % more, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(20.0 * s), WHITE)
