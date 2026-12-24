extends RefCounted
## The tokens of items: every shape has a drawing, every instrument its own, and two items of one shape have colours
## that are clearly apart in both sets of colours.

const Tokens := preload("res://src/view/tokens.gd")
const Palette := preload("res://src/view/palette.gd")
const Content := preload("res://src/data/content.gd")
## Distance in the Lab colour space under which two colours look alike at the size of a belt.
const APART := 20.0

var fails: int = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(_main: Node) -> bool:
	check(absf(gap(Color("e3a03a"), Color("c9861a")) - 9.8) < 0.3, "the distance of colours is measured right")
	for shape in Tokens.GOODS + Tokens.INSTRUMENTS + Tokens.CASES.keys():
		var pen := Tokens.Pen.new(Color.RED)
		check(Tokens.CASES.has(shape) or pen.has_method("_shape_" + shape), "'%s' has a drawing" % shape)
		pen.draw(shape)
		var rim: Array = pen.widened(0.16)
		check(pen.parts.size() > 0 and rim.size() >= pen.parts.size(), "'%s' is drawn with its rim" % shape)
		for p in pen.parts:
			if p[1] == 0.0:
				check(not Geometry2D.triangulate_polygon(p[0]).is_empty(), "every area of '%s' can be filled" % shape)
			for at: Vector2 in p[0]:
				check(absf(at.x) < 1.15 and absf(at.y) < 1.15, "'%s' stays inside its square: %s" % [shape, at])
	for set_name in Palette.SETS:
		_apart(Palette.SETS[set_name]["items"], set_name)
	_names()
	return fails == 0


func _apart(own: Dictionary, set_name: String) -> void:
	var items := Content.items()
	var groups := {}
	for id in items:
		if id.begins_with("tuned_"):
			continue  # told apart by their gold note
		var shape := "case" if Tokens.CASES.has(items[id]["shape"]) else String(items[id]["shape"])
		check(shape != "instrument", "the instrument '%s' has a shape of its own" % id)
		groups.get_or_add(shape, []).append(id)
	for shape in groups:
		var ids: Array = groups[shape]
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				var d := gap(own.get(ids[i], items[ids[i]]["color"]), own.get(ids[j], items[ids[j]]["color"]))
				check(d >= APART, "'%s' and '%s' are both a %s and look alike in the %s set (%.1f)" % [ids[i], ids[j], shape, set_name, d])


func _names() -> void:
	Defs.add_item("t_thing", {"shape": "box"})
	Defs.add_item("t_lute", {"shape": "instrument"})
	Defs.add_item("tuned_banjo", {"shape": "instrument"})
	Defs.add_item("t_case", {"shape": "drum_kit"})
	Defs.add_item("t_crate", {"shape": "orchestra_crate"})
	check(Tokens.shape_of("tuned_banjo") == "banjo", "a tuned one looks like the plain one")
	check(Tokens.shape_of("t_lute") == "instrument" and Tokens.is_instrument("t_lute"), "one without a drawing gets the plain one")
	check(not Tokens.is_instrument("t_thing") and not Tokens.is_instrument("t_case") and Tokens.is_set("t_case"), "a set is not an instrument")
	check(not Tokens.is_set("t_crate"), "the empty crate is no set")


## Euclidean distance in CIE Lab.
static func gap(a: Color, b: Color) -> float:
	return _lab(a).distance_to(_lab(b))


static func _lab(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var x: float = f.call((0.4124 * l.r + 0.3576 * l.g + 0.1805 * l.b) / 0.95047)
	var y: float = f.call(0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b)
	var z: float = f.call((0.0193 * l.r + 0.1192 * l.g + 0.9505 * l.b) / 1.08883)
	return Vector3(116.0 * y - 16.0, 500.0 * (x - y), 200.0 * (y - z))
