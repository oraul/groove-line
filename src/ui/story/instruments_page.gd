extends RefCounted
## The page of instruments in the journal: every kind the colony can build, as a dark outline until the first one is
## made, then with its picture, the day it was first made and how many were made and shipped.

const Kit := preload("res://src/ui/kit.gd")
const COLUMNS := 3
const PICTURE := 104.0


class Token extends Control:
	var item: String
	var known: bool

	func _init(id: String, on: bool) -> void:
		item = id
		known = on
		custom_minimum_size = Vector2(PICTURE, PICTURE)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var px := minf(size.x, size.y) * 0.9
		if known:
			Art.draw_item(self, item, size * 0.5, px)
		else:
			Art.draw_item_silhouette(self, item, size * 0.5, px, Color(0.33, 0.29, 0.3))


## Fills `list`, and keeps the numbers current without building everything again.
static func fill(list: VBoxContainer) -> void:
	var firsts := Sim.sys("firsts")
	var ids: Array = firsts.items() if firsts != null else []
	var days: Array = ids.map(func(id: String) -> int: return firsts.day_of(id))
	Kit.sync(list, ["instruments", ids, days], func() -> void:
		var done := days.filter(func(d: int) -> bool: return d != 0).size()
		list.add_child(Kit.label("%d of %d kinds made" % [done, ids.size()], 26, Kit.ACCENT))
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(grid)
		var counts := {}
		for i in ids.size():
			grid.add_child(_cell(ids[i], days[i], counts))
		list.set_meta("counts", counts))
	var counts: Dictionary = list.get_meta("counts", {})
	for id in counts:
		var text := "Made %d" % firsts.made(id)
		if firsts.shipped(id) > 0:
			text += ", sent %d" % firsts.shipped(id)
		if counts[id].text != text:
			counts[id].text = text


static func _cell(id: String, day: int, counts: Dictionary) -> Control:
	var known := day != 0
	var p := Kit.panel(Kit.CARD if known else Color(Kit.CARD, 0.45), 18, 10)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := Kit.column(2)
	p.add_child(col)
	var pic := Token.new(id, known)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(pic)
	col.add_child(_line(Defs.item_name(id), 24, Kit.TEXT if known else Kit.DIM))
	if known:
		col.add_child(_line("Day %d" % day if day > 0 else "Made long ago", 22, Kit.ACCENT))
		counts[id] = _line("", 22, Kit.DIM)
		col.add_child(counts[id])
	else:
		col.add_child(_line("Not made yet", 22, Kit.FAINT))
		col.add_child(_line("", 22, Kit.FAINT))
	return p


static func _line(text: String, px: int, color: Color) -> Label:
	var l := Kit.label(text, px, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	return l
