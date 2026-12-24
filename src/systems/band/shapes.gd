extends RefCounted
## Small pictures of the instruments, drawn in code: in the hands, on the back, by the memorial and in panels.
##
## Each picture is a list of simple pieces in a square from -50 to 50, up is negative:
##   ["o", centre, radius, colour]          a disc
##   ["e", centre, radii, colour]           an ellipse
##   ["l", [points], width, colour]         a line
##   ["r", centre, radius, from, to, width, colour]   a part of a ring
##   ["p", [points], colour]                a filled shape

const Instruments := preload("res://src/data/instruments.gd")

const RIM := Color(1.0, 0.96, 0.86)
const DARK := Color("33272a")
const STEEL := Color("d5dbe3")
const SKIN := Color("f6efe0")
const WOOD := Color("6b4226")
const GOLD := Color("e0a53a")

static var _made: Dictionary = {}


## Draws an instrument, `px` high and wide at most, turned by `turn`. The light rim keeps it apart from what is
## behind; `lift` brightens it against the dark of the night.
static func paint(ci: CanvasItem, item: String, at: Vector2, px: float, turn: float = 0.0, rim: Color = RIM,
		lift: Color = Color.WHITE) -> void:
	var list := pieces(item)
	var k := px / 100.0
	ci.draw_set_transform(at, turn, Vector2(k, k))
	if rim.a > 0.0:
		for p in list:
			_piece(ci, p, 1.8 / k, rim * lift)
	for p in list:
		_piece(ci, p, 0.0, lift)
	ci.draw_set_transform(Vector2.ZERO)


## With `grow` the outline in the colour given, without it the piece itself, brightened by that colour.
static func _piece(ci: CanvasItem, p: Array, grow: float, tone: Color) -> void:
	var col: Color = tone if grow > 0.0 else p[p.size() - 1] * tone
	match p[0]:
		"o": ci.draw_circle(p[1], p[2] + grow, col)
		"e": ci.draw_colored_polygon(_ellipse(p[1], p[2] + Vector2(grow, grow)), col)
		"l":
			ci.draw_polyline(PackedVector2Array(p[1]), col, p[2] + grow * 2.0)
			for q in [p[1][0], p[1][p[1].size() - 1]]:
				if grow > 0.0:
					ci.draw_circle(q, p[2] * 0.5 + grow, col)
		"r": ci.draw_arc(p[1], p[2], p[3], p[4], 20, col, p[5] + grow * 2.0)
		"p":
			ci.draw_colored_polygon(PackedVector2Array(p[1]), col)
			if grow > 0.0:
				var line: Array = p[1].duplicate()
				line.append(p[1][0])
				ci.draw_polyline(PackedVector2Array(line), col, grow * 2.0)
				for q in p[1]:
					ci.draw_circle(q, grow, col)


static func _ellipse(c: Vector2, r: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 20:
		out.append(c + Vector2(cos(TAU * i / 20.0) * r.x, sin(TAU * i / 20.0) * r.y))
	return out


static func pieces(item: String) -> Array:
	if not _made.has(item):
		_made[item] = _make(item, Defs.items.get(item, {}).get("color", GOLD))
	return _made[item]


static func _keys(from: Vector2, wide: float, high: float) -> Array:
	var out: Array = [["p", _box(from, Vector2(wide, high)), SKIN]]
	for i in 5:
		var x := from.x + wide * (i + 0.75) / 5.4
		out.append(["l", [Vector2(x, from.y), Vector2(x, from.y + high * 0.6)], wide * 0.07, DARK])
	return out


static func _box(from: Vector2, size: Vector2) -> Array:
	return [from, from + Vector2(size.x, 0), from + size, from + Vector2(0, size.y)]


static func _make(item: String, c: Color) -> Array:
	var v := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	match item:
		"chime_set":
			var out: Array = []
			for i in 5:
				var x := -34.0 + 17.0 * i
				out.append(["l", [v.call(x, -28), v.call(x, 44 - i * 11)], 10.0, c if i % 2 == 0 else c.lightened(0.35)])
			out.append(["l", [v.call(-46, -32), v.call(46, -32)], 11.0, WOOD])
			out.append(["r", v.call(0, -34), 11.0, PI, TAU, 5.0, STEEL])
			return out
		"cymbal":
			return [["l", [v.call(0, -6), v.call(0, 46)], 6.0, STEEL], ["l", [v.call(-20, 47), v.call(0, 30), v.call(20, 47)], 6.0, STEEL],
				["e", v.call(0, -10), v.call(48, 17), c], ["e", v.call(0, -12), v.call(33, 10), c.lightened(0.3)], ["e", v.call(0, -15), v.call(11, 6), c.darkened(0.25)]]
		"tambourine":
			var out: Array = [["o", v.call(0, 0), 40.0, SKIN], ["r", v.call(0, 0), 38.0, 0.0, TAU, 14.0, c]]
			for i in 6:
				out.append(["o", Vector2.from_angle(TAU * i / 6.0) * 38.0, 8.0, STEEL])
			return out
		"drum":
			return [["p", [v.call(-42, -18), v.call(42, -18), v.call(36, 30), v.call(0, 38), v.call(-36, 30)], c],
				["l", [v.call(-41, -14), v.call(-20, 32), v.call(0, -8), v.call(20, 32), v.call(41, -14)], 5.0, GOLD],
				["e", v.call(0, -19), v.call(44, 16), c.darkened(0.3)], ["e", v.call(0, -21), v.call(38, 12), SKIN]]
		"guitar":
			return [["l", [v.call(0, 0), v.call(0, -48)], 9.0, WOOD], ["l", [v.call(0, -40), v.call(0, -49)], 16.0, DARK],
				["o", v.call(0, 25), 24.0, c], ["o", v.call(0, -1), 17.0, c], ["o", v.call(0, 11), 8.0, DARK], ["l", [v.call(-10, 32), v.call(10, 32)], 5.0, WOOD]]
		"violin":
			return [["l", [v.call(0, -8), v.call(0, -46)], 8.0, DARK], ["r", v.call(0, -45), 5.0, 0.0, TAU, 5.0, c.lightened(0.2)],
				["o", v.call(0, 28), 20.0, c.lightened(0.12)], ["o", v.call(0, 0), 15.0, c.lightened(0.12)], ["l", [v.call(0, -6), v.call(0, 14)], 19.0, c.lightened(0.12)],
				["l", [v.call(0, 0), v.call(0, 34)], 7.0, DARK], ["l", [v.call(34, -40), v.call(22, 46)], 5.0, GOLD]]
		"banjo":
			return [["l", [v.call(0, 4), v.call(0, -48)], 8.0, WOOD], ["l", [v.call(0, -41), v.call(0, -50)], 14.0, DARK],
				["o", v.call(0, 22), 26.0, GOLD], ["o", v.call(0, 22), 20.0, SKIN], ["l", [v.call(-8, 28), v.call(8, 28)], 4.0, WOOD]]
		"piano":
			return [["l", [v.call(-38, 8), v.call(-38, 46)], 8.0, c.lightened(0.12)], ["l", [v.call(38, 8), v.call(38, 46)], 8.0, c.lightened(0.12)],
				["p", _box(v.call(-48, -42), v.call(96, 44)), c.lightened(0.12)], ["l", [v.call(-34, -28), v.call(34, -28)], 5.0, c.lightened(0.45)],
				["p", _box(v.call(-48, 0), v.call(96, 16)), c.lightened(0.25)]] + _keys(v.call(-42, -8), 84.0, 15.0)
		"trumpet":
			return [["r", v.call(-6, 9), 12.0, 0.0, TAU, 6.0, c.darkened(0.15)], ["l", [v.call(-44, 0), v.call(24, 0)], 8.0, c],
				["p", [v.call(16, -4), v.call(46, -24), v.call(46, 24), v.call(16, 4)], c], ["l", [v.call(46, -22), v.call(46, 22)], 6.0, c.lightened(0.45)],
				["l", [v.call(-46, -6), v.call(-46, 6)], 8.0, STEEL], ["l", [v.call(-12, -14), v.call(-12, 0)], 6.0, STEEL], ["l", [v.call(0, -14), v.call(0, 0)], 6.0, STEEL]]
		"horn":
			return [["r", v.call(-6, -6), 26.0, 0.0, TAU, 9.0, c], ["r", v.call(-6, -6), 13.0, 0.0, TAU, 6.0, c.darkened(0.25)],
				["p", [v.call(8, 12), v.call(20, 4), v.call(50, 22), v.call(26, 48)], c], ["l", [v.call(49, 22), v.call(26, 47)], 7.0, c.lightened(0.45)],
				["l", [v.call(-20, -28), v.call(-40, -42)], 6.0, STEEL]]
		"electric_guitar":
			return [["l", [v.call(0, 6), v.call(0, -48)], 8.0, GOLD], ["p", [v.call(-3, -38), v.call(-13, -50), v.call(9, -50), v.call(5, -38)], DARK],
				["p", [v.call(-24, -8), v.call(-6, 6), v.call(8, 4), v.call(26, -14), v.call(20, 14), v.call(30, 44), v.call(0, 38), v.call(-30, 46), v.call(-18, 16)], c],
				["l", [v.call(-9, 14), v.call(9, 14)], 5.0, STEEL], ["l", [v.call(-9, 26), v.call(9, 26)], 5.0, STEEL]]
		"electric_piano":
			return [["l", [v.call(-30, 46), v.call(28, 2)], 6.0, STEEL], ["l", [v.call(30, 46), v.call(-28, 2)], 6.0, STEEL],
				["p", _box(v.call(-49, -20), v.call(98, 26)), c]] + _keys(v.call(-43, -12), 86.0, 14.0)
		"synthesizer":
			return [["l", [v.call(-34, 10), v.call(-34, 46)], 6.0, STEEL], ["l", [v.call(34, 10), v.call(34, 46)], 6.0, STEEL],
				["p", [v.call(-38, -34), v.call(38, -34), v.call(48, 12), v.call(-48, 12)], c], ["o", v.call(-22, -23), 6.0, GOLD], ["o", v.call(-4, -23), 6.0, Color("ff6a5c")],
				["l", [v.call(12, -23), v.call(30, -23)], 8.0, DARK]] + _keys(v.call(-40, -10), 80.0, 16.0)
	# A bell, also for any instrument that has no picture yet.
	return [["o", v.call(0, 34), 9.0, DARK], ["p", [v.call(-12, -34), v.call(12, -34), v.call(22, 8), v.call(38, 28), v.call(-38, 28), v.call(-22, 8)], c],
		["l", [v.call(-37, 28), v.call(37, 28)], 9.0, c.darkened(0.25)], ["r", v.call(0, -38), 8.0, 0.0, TAU, 5.0, STEEL], ["l", [v.call(-10, -20), v.call(-16, 12)], 6.0, c.lightened(0.45)]]
