extends "res://src/ui/sheet.gd"
## What the colony makes and uses each minute, in the groups of the Stock panel. Tap a row to see the buildings behind
## it, and one of those to go there.

const Storage := preload("res://src/systems/storage.gd")
const Stats := preload("res://src/systems/stats.gd")
const Words := preload("res://src/systems/production/words.gd")
const NUMBER_W := 104.0
## Colours of the balance: more used than made, about even, more made than used.
const TONES := {-1: Kit.BAD, 0: Kit.TEXT, 1: Kit.GOOD}
## Buildings listed on each side of an item.
const MOST := 12

## The item whose buildings are listed, or "" for the whole table.
var item: String = ""
var _top: VBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
## Item -> [made label, used label, balance label]
var _rows: Dictionary = {}
## Building id -> the label with what it is doing.
var _states: Dictionary = {}


func _init(h: Control) -> void:
	super(h, "Production")
	var stock := Kit.button("Stock", h.open_sheet.bind("stock"))
	stock.custom_minimum_size.x = 120
	head.add_child(stock)
	head.move_child(stock, 1)
	_top = Kit.column(4)
	body.add_child(_top)
	_list = Kit.column(10)
	_scroll = Kit.scroller(_list)
	body.add_child(_scroll)


## Lists the buildings behind an item; "" goes back to the table.
func show_item(id: String) -> void:
	item = id
	_scroll.scroll_vertical = 0
	refresh()


func refresh() -> void:
	var stats := Sim.sys("stats")
	if stats == null:
		return
	var rates: Dictionary = stats.rates()
	if item == "":
		_refresh_table(rates)
	else:
		_refresh_item(stats, rates)
	for k in _rows:
		_fill(_rows[k], rates.get(k, [0.0, 0.0]))


# ---------------------------------------------------------------- the table

func _refresh_table(rates: Dictionary) -> void:
	Kit.sync(_top, "table", func() -> void:
		_top.add_child(Kit.label("Each minute, over the last two minutes. Parts for new buildings are not counted.", 24, Kit.DIM, true))
		_top.add_child(_columns()))
	# In the order of the item list, so rows keep their place while the numbers change.
	var key: Array = []
	for g in Storage.GROUPS:
		var ids: Array = Defs.items.keys().filter(func(k: String) -> bool: return rates.has(k) and Storage.group_of(k) == g[0])
		if not ids.is_empty():
			key.append([g[1], ids])
	Kit.sync(_list, ["table", key], func() -> void:
		_rows.clear()
		_states.clear()
		if key.is_empty():
			empty_note(_list, "Nothing was made or used in the last two minutes.")
		for g in key:
			_list.add_child(Kit.label(g[0], 26, Kit.DIM))
			for k in g[1]:
				var line := _numbers(k)
				var b := Kit.card_button(line, show_item.bind(k), Vector2(0, Kit.TAP))
				b.name = k
				_list.add_child(b))


## The words above the numbers, in line with them.
func _columns() -> Control:
	var line := Kit.row(8)
	var gap := Kit.label("", 24)
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(gap)
	for t in ["Made", "Used", "Balance"]:
		line.add_child(_number_label(t, 24, Kit.DIM))
	var edge := Control.new()
	edge.custom_minimum_size.x = 4
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(edge)
	return line


static func _number_label(text: String, px: int, color: Color) -> Label:
	var l := Kit.label(text, px, color)
	l.custom_minimum_size.x = NUMBER_W
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


func _numbers(id: String) -> HBoxContainer:
	var line := Kit.row(8)
	line.add_child(ItemIcon.new(id, 46))
	var what := Kit.label(Defs.item_name(id), 26, Kit.TEXT, true)
	what.max_lines_visible = 2
	what.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(what)
	var labels: Array = []
	for i in 3:
		var l := _number_label("", 28, Kit.TEXT)
		labels.append(l)
		line.add_child(l)
	_rows[id] = labels
	return line


static func _fill(labels: Array, r: Array) -> void:
	labels[0].text = _number(r[0])
	labels[1].text = _number(r[1])
	var way: int = Stats.verdict(r[0], r[1])
	var d := _number(absf(r[0] - r[1]))
	labels[2].text = "0" if absf(r[0] - r[1]) < Stats.EVEN else ("+" if r[0] > r[1] else "-") + d
	labels[2].add_theme_color_override("font_color", TONES[way])


static func _number(v: float) -> String:
	return Words.number(roundf(v) if v >= 10.0 else snappedf(v, 0.1))


# ---------------------------------------------------------------- one item

func _refresh_item(stats: Object, _rates: Dictionary) -> void:
	var makers: Array = stats.makers(item)
	var users: Array = stats.users(item)
	var ids := func(l: Array) -> Array: return l.map(func(b: Building) -> int: return b.id)
	Kit.sync(_top, ["item", item], func() -> void:
		_rows.clear()
		_top.add_child(Kit.button("Back to all goods", show_item.bind("")))
		_top.add_child(_columns())
		var line := _numbers(item)
		line.custom_minimum_size.y = 64
		line.add_child(Control.new())
		_top.add_child(line))
	Kit.sync(_list, ["item", item, ids.call(makers), ids.call(users)], func() -> void:
		_states.clear()
		_side("Made by", makers, "Nothing makes it now.")
		_side("Used by", users, "Nothing uses it now."))
	for id in _states:
		_states[id].text = _state(World.buildings.get(id))


func _side(title: String, list: Array, none: String) -> void:
	_list.add_child(Kit.label(title, 26, Kit.DIM))
	if list.is_empty():
		_list.add_child(Kit.label(none, 26, Kit.TEXT, true))
	for b: Building in list.slice(0, MOST):
		var line := Kit.row(12)
		line.add_child(Kit.Icon.Piece.new(b.def, Vector2(80, 70)))
		var words := Kit.column(0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_child(Kit.label(b.def["name"], 26))
		var state := Kit.label("", 24, Kit.DIM)
		state.clip_text = true
		words.add_child(state)
		_states[b.id] = state
		line.add_child(words)
		var show := Kit.label("Show", 26, Kit.ACCENT)
		line.add_child(show)
		_list.add_child(Kit.card_button(line, visit.bind(b), Vector2(0, 96)))
	if list.size() > MOST:
		_list.add_child(Kit.label("And %d more." % (list.size() - MOST), 26, Kit.DIM))


static func _state(b: Building) -> String:
	var machines := Sim.sys("machines")
	if b == null:
		return ""
	return String(machines.status(b).get("text", "")) if machines != null else ""


## Closes the panel, moves the map to a building and opens its card.
func visit(b: Building) -> void:
	if World.buildings.get(b.id) != b:
		return
	hud.close_sheet()
	hud.select_building(b)
	hud.go_to(b.centre())
