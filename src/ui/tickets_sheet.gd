extends "res://src/ui/sheet.gd"
## Tickets: how many there are, how the crusher earns them and what they buy.


var _top: VBoxContainer
var _list: VBoxContainer


func _init(h: Control) -> void:
	super(h, "Tickets")
	var stock := Kit.button("Stock", h.open_sheet.bind("stock"))
	stock.custom_minimum_size.x = 120
	head.add_child(stock)
	head.move_child(stock, 1)
	_top = Kit.column(6)
	body.add_child(_top)
	_list = Kit.column(10)
	body.add_child(Kit.scroller(_list))


func refresh() -> void:
	var tickets := Sim.sys("tickets")
	if tickets == null:
		return
	var has_crusher := false
	for b in World.of_class("storage"):
		if World.crushes(b) and b.built:
			has_crusher = true
			break
	Kit.sync(_top, [tickets.count, int(tickets.progress() * 50.0), has_crusher], func() -> void:
		var line := Kit.row(14)
		line.add_child(Kit.label("1 ticket" if tickets.count == 1 else "%d tickets" % tickets.count, Kit.LARGE, Kit.ACCENT))
		var bar := Bar.new(tickets.progress())
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(bar)
		line.add_child(Kit.label("next", 26, Kit.DIM))
		_top.add_child(line)
		_top.add_child(Kit.label("A crusher turns goods you have too many of into tickets. What took more work to make is worth more, and each ticket costs a little more than the last."
			if has_crusher else "Build a crusher and lead a belt into it. Goods you have too many of become tickets.", 26, Kit.DIM, true)))
	var offers: Array = tickets.offers()
	Kit.sync(_list, offers, func() -> void:
		_list.add_child(Kit.label("Supplies", 26, Kit.DIM))
		for o in offers:
			if not o["gives"].is_empty():
				_list.add_child(_offer(tickets, o))
		_list.add_child(Kit.label("For the songbook", 26, Kit.DIM))
		for o in offers:
			if o["gives"].is_empty():
				_list.add_child(_offer(tickets, o)))


func _offer(tickets: Node, o: Dictionary) -> Control:
	var card := Kit.panel(Kit.CARD, 18, 14)
	var line := Kit.row(12)
	card.add_child(line)
	if not o["gives"].is_empty():
		line.add_child(Kit.chip(o["gives"].keys()[0], ""))
	var words := Kit.column(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title: String = o["name"]
	if int(o["most"]) > 1:
		title += "  %d of %d" % [int(o["owned"]), int(o["most"])]
	words.add_child(Kit.label(title, 30, Kit.TEXT, true))
	words.add_child(Kit.label(o["text"], 26, Kit.DIM, true))
	line.add_child(words)
	var full: bool = o["gives"].is_empty() and int(o["owned"]) >= int(o["most"])
	var b := Kit.button("Yours" if full else ("1 ticket" if int(o["cost"]) == 1 else "%d tickets" % int(o["cost"])), _buy.bind(tickets, o["id"]),
		"" if full or not o["ok"] else "Primary")
	b.custom_minimum_size.x = 170
	b.disabled = not o["ok"]
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(b)
	return card


func _buy(tickets: Node, id: String) -> void:
	if tickets.buy(id):
		var audio := Sim.sys("audio")
		if audio != null:
			audio.sfx("milestone")
		refresh()


## How far the next ticket is.
class Bar extends Control:
	var part: float

	func _init(p: float) -> void:
		part = clampf(p, 0.0, 1.0)
		custom_minimum_size = Vector2(80, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(0, size.y * 0.5 - 9, size.x, 18)
		draw_style_box(Kit.box(Color(0, 0, 0, 0.45), 9, 0), r)
		if part > 0.0:
			r.size.x = maxf(18.0, r.size.x * part)
			draw_style_box(Kit.box(Kit.ACCENT, 9, 0), r)
