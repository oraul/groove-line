extends "res://src/ui/sheet.gd"
## Everything the colony holds, in groups, with whether it is growing. Tap something to see the store with most of it.

const StorePanel := preload("res://src/ui/store_panel.gd")

var _summary: VBoxContainer
var _list: VBoxContainer
## Item -> [number label, arrow, place label]
var _rows: Dictionary = {}


func _init(h: Control) -> void:
	super(h, "Stock")
	var other := Kit.button("Production", h.open_sheet.bind("production"))
	other.custom_minimum_size.x = 190
	head.add_child(other)
	head.move_child(other, 1)
	if Sim.sys("tickets") != null:
		var tickets := Kit.button("Tickets", h.open_sheet.bind("tickets"))
		tickets.custom_minimum_size.x = 150
		head.add_child(tickets)
		head.move_child(tickets, 2)
	_summary = Kit.column(4)
	body.add_child(_summary)
	_list = Kit.column(10)
	body.add_child(Kit.scroller(_list))


func refresh() -> void:
	var storage := Sim.sys("storage")
	if storage == null:
		return
	var all: Dictionary = storage.totals()
	var held := 0
	var room := 0
	for b in World.of_class("storage"):
		# Room for so much of every item cannot be summed up.
		if not b.def["params"].get("each", false) and not World.crushes(b):
			held += b.count(b.inv)
			room += int(b.def["capacity"])
	var ground := 0
	for b in World.of_class("pile"):
		ground += b.count(b.inv)
	Kit.sync(_summary, [held, room, ground], func() -> void:
		if room > 0:
			var line := Kit.row(14)
			var bar := StorePanel.Fill.new(float(held) / room)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(bar)
			line.add_child(Kit.label("%d of %d in storage" % [held, room], 26))
			_summary.add_child(line)
		else:
			_summary.add_child(Kit.label("No storage yet. Build a pallet so the crew can put things down.", 26, Kit.ACCENT, true))
		if ground > 0:
			_summary.add_child(Kit.label("%d lying on the ground. Build more storage." % ground, 26, Kit.BAD, true)))
	var groups: Array = storage.grouped(all)
	# Rows keep their place while numbers change, so nothing moves under the finger.
	var key: Array = []
	for g in groups:
		var ids: Array = g["items"].map(func(e: Array) -> String: return e[0])
		ids.sort_custom(func(x: String, y: String) -> bool: return Defs.items.keys().find(x) < Defs.items.keys().find(y))
		key.append([g["name"], ids])
	Kit.sync(_list, key, func() -> void:
		_rows.clear()
		if key.is_empty():
			empty_note(_list, "The colony holds nothing at all.")
		for g in key:
			_list.add_child(Kit.label(g[0], 26, Kit.DIM))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_list.add_child(grid)
			for item in g[1]:
				grid.add_child(_row(item)))
	for item in _rows:
		var r: Array = _rows[item]
		r[0].text = str(int(all.get(item, 0)))
		r[1].way = storage.trend(item)
		var best: Building = storage.fullest(item)
		r[2].text = "" if best == null else best.def["name"]


func _row(item: String) -> Button:
	var line := Kit.row(10)
	line.add_child(ItemIcon.new(item, 46))
	var text := Kit.column(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	var what := Kit.label(Defs.item_name(item), 25)
	what.clip_text = true
	text.add_child(what)
	var place := Kit.label("", 21, Kit.DIM)
	place.clip_text = true
	text.add_child(place)
	line.add_child(text)
	var n := Kit.label("", 28, Kit.ACCENT)
	line.add_child(n)
	var arrow := Trend.new()
	line.add_child(arrow)
	_rows[item] = [n, arrow, place]
	var b := Kit.card_button(line, find.bind(item), Vector2(0, Kit.TAP + 4))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.name = item
	return b


## Opens the card of the store that holds most of an item and moves the map there.
func find(item: String) -> void:
	var b: Building = Sim.sys("storage").fullest(item)
	if b == null:
		return
	hud.close_sheet()
	hud.select_building(b)
	hud.go_to(b.centre())


## Up, down or level.
class Trend extends Control:
	var way: int = 0:
		set(v):
			if v != way:
				way = v
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(22, 30)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var m := size * 0.5
		if way == 0:
			draw_line(m + Vector2(-7, 0), m + Vector2(7, 0), Kit.FAINT, 4.0, true)
			return
		var d := -8.0 * way
		draw_colored_polygon(PackedVector2Array([m + Vector2(-9, -d * 0.6), m + Vector2(9, -d * 0.6), m + Vector2(0, d)]), Kit.GOOD if way > 0 else Kit.ACCENT)
