extends VBoxContainer
## The part of a card that shows what a storage building holds: a bar for how full it is, the goods as a list, and
## what it takes and who uses it, which the player can change. Also used for the hub and for goods on the ground.

const Kit := preload("res://src/ui/kit.gd")
const Storage := preload("res://src/systems/storage.gd")
const Painter := preload("res://src/systems/storage/painter.gd")

var hud: Control
var building: Building = null
var _choosing: bool = false
## What the chooser offers, looked up when it opens.
var _offer: Array = []
var _level: VBoxContainer
var _goods: GridContainer
var _takes: VBoxContainer
var _users: VBoxContainer


func _init(h: Control) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)
	_level = Kit.column(0)
	_goods = GridContainer.new()
	_goods.columns = 2
	_goods.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goods.add_theme_constant_override("h_separation", 28)
	_goods.add_theme_constant_override("v_separation", 4)
	_takes = Kit.column(8)
	_users = Kit.column(4)
	for c in [_level, _goods, _users, _takes]:
		add_child(c)


static func shows(b: Building) -> bool:
	return b.built and World.STORAGE_CLASSES.has(b.cls())


func show_store(b: Building) -> void:
	if building != b:
		building = b
		_choosing = false
	var n := b.count(b.inv)
	var is_storage := b.cls() == "storage"
	Kit.sync(_level, [b.id, n], func() -> void:
		if is_storage and not World.crushes(b):
			var line := Kit.row(14)
			var bar := Fill.new(Storage.fill(b))
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(bar)
			var each: bool = b.def["params"].get("each", false)
			line.add_child(Kit.label("%d each" % int(b.def["capacity"]) if each else "%d of %d" % [n, int(b.def["capacity"])], 26))
			_level.add_child(line)
		elif b.cls() == "hub":
			_level.add_child(Kit.label("Landing supplies" if n > 0 else "The landing supplies are used up.", 26, Kit.DIM)))
	var list: Array = Painter.top_items(b.inv, 99).map(func(k: String) -> Array: return [k, int(b.inv[k])])
	Kit.sync(_goods, [b.id, list], func() -> void:
		for e in list:
			var line := Kit.row(10)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(ItemIcon.new(e[0], 36))
			var what := Kit.label(Defs.item_name(e[0]), 26)
			what.clip_text = true
			what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(what)
			line.add_child(Kit.label(str(e[1]), 26, Kit.ACCENT))
			_goods.add_child(line))
	_goods.visible = not list.is_empty()
	_takes.visible = is_storage
	_users.visible = offers_users(b)
	if _users.visible:
		_refresh_users()
	if is_storage:
		_refresh_takes()


## Without a side for belts there is nothing to choose.
static func offers_users(b: Building) -> bool:
	return b.cls() == "storage" and not World.crushes(b) and (Storage.has_belts(b) or World.belts_only(b))


func _refresh_users() -> void:
	var only := World.belts_only(building)
	Kit.sync(_users, [building.id, only], func() -> void:
		_users.add_child(Kit.label("Who uses this store", 26, Kit.DIM))
		var row := Kit.row(10)
		for e in [["Crew and belts", false], ["Belts only", true]]:
			var button := Kit.button(e[0], choose_users.bind(e[1]), "Chosen" if only == e[1] else "")
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.custom_minimum_size.y = Kit.TAP
			row.add_child(button)
		_users.add_child(row))


func choose_users(belts_only: bool) -> void:
	World.set_belts_only(building, belts_only)
	hud.card.refresh()


func _refresh_takes() -> void:
	var b := building
	var chosen: Array = b.data.get("filter", [])
	Kit.sync(_takes, [b.id, chosen, _choosing, _offer], func() -> void:
		var line := Kit.row(12)
		line.add_child(Kit.label("Takes", 26, Kit.DIM))
		var names := Kit.flow()
		names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if chosen.is_empty():
			names.add_child(Kit.label("Gear for the crew" if b.def["params"].has("gear") else "Food and water" if b.def["params"].has("accept") else "Anything", 26))
		for k in chosen:
			names.add_child(Kit.chip(k, "" if chosen.size() > 2 else Defs.item_name(k)))
		line.add_child(names)
		line.add_child(Kit.label("Done" if _choosing else "Change", 26, Kit.ACCENT))
		var row := Kit.card_button(line, toggle_choosing, Vector2(0, Kit.TAP))
		row.name = "Takes"
		_takes.add_child(row)
		if _choosing:
			_fill_chooser(chosen))


func _fill_chooser(chosen: Array) -> void:
	var most := World.filter_size(building)
	_takes.add_child(Kit.label("Choose up to %d kinds." % most if not _offer.is_empty() else "There is nothing in the colony to choose yet.", 26, Kit.DIM, true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var any := Kit.button("Anything", choose_anything, "Chosen" if chosen.is_empty() else "")
	any.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(any)
	for k in _offer:
		var line := Kit.row(10)
		line.add_child(ItemIcon.new(k, 40))
		var what := Kit.label(Defs.item_name(k), 26, Kit.ACCENT if chosen.has(k) else Kit.TEXT)
		what.clip_text = true
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		var button := Kit.card_button(line, toggle_item.bind(k), Vector2(0, Kit.TAP), "Chosen" if chosen.has(k) else "")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(button)
	_takes.add_child(grid)


func toggle_choosing() -> void:
	_choosing = not _choosing
	if _choosing:
		_offer = offer(building)
	hud.card.refresh()


func choose_anything() -> void:
	World.set_filter(building, [])
	hud.card.refresh()


func toggle_item(item: String) -> void:
	var list: Array = building.data.get("filter", []).duplicate()
	if list.has(item):
		list.erase(item)
	elif list.size() >= World.filter_size(building):
		hud.notify("This one can be set to %d kinds at most." % World.filter_size(building))
		return
	else:
		list.append(item)
	World.set_filter(building, list)
	hud.card.refresh()


## Items a storage can be set to: what the colony has or makes, and what is chosen already.
static func offer(b: Building) -> Array:
	var found := {}
	for k in Sim.sys("storage").totals():
		found[k] = true
	for c in ["machine", "miner"]:
		for m in World.of_class(c):
			for k in m.outbuf:
				found[k] = true
			for k in Defs.recipes.get(m.recipe, {}).get("out", {}):
				found[k] = true
			if m.data.get("item", "") is String and Defs.items.has(m.data.get("item", "")):
				found[m.data["item"]] = true
	for k in b.data.get("filter", []):
		found[k] = true
	var allowed: Array = b.def["params"].get("accept", [])
	var out: Array = found.keys().filter(func(k: String) -> bool: return not World.is_fluid(k) and (allowed.is_empty() or allowed.has(k)))
	var order: Array = Defs.items.keys()
	out.sort_custom(func(x: String, y: String) -> bool: return order.find(x) < order.find(y))
	return out


class Fill extends Control:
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
			draw_style_box(Kit.box(Painter.fill_color(part), 9, 0), r)
