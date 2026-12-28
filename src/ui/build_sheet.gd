extends "res://src/ui/sheet.gd"
## Pick something to build: category tabs and a grid of cards.

const Words := preload("res://src/systems/production/words.gd")

var category: String = ""
var _tabs: HBoxContainer
var _tab_scroll: ScrollContainer
var _grid: GridContainer
var _by_id: Dictionary = {}
## The piece someone asked to see.
var _pointed: String = ""
var _scroll: ScrollContainer
## [cost box, cost, card content]
var _cards: Array = []


func _init(h: Control) -> void:
	super(h, "Build")
	_tabs = Kit.row(8)
	_tab_scroll = Kit.scroller(_tabs, true)
	_tab_scroll.custom_minimum_size.y = Kit.TAP
	body.add_child(_tab_scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll = Kit.scroller(_grid)
	body.add_child(_scroll)


## Unlocked building ids of one category. The hub and elevator are offered only while missing.
static func choices(cat: String) -> Array:
	var out: Array = []
	for id in Defs.buildings:
		var def: Dictionary = Defs.buildings[id]
		if def["category"] != cat or not World.is_unlocked(id):
			continue
		if ["hub", "elevator"].has(def.get("class", "")) and not World.of_class(def["class"], false).is_empty():
			continue
		out.append(id)
	return out


func show_category(cat: String) -> void:
	category = cat
	_scroll.scroll_vertical = 0
	refresh()


## Shows one piece among the others, with a frame round its card.
func point_at(id: String) -> void:
	_pointed = id
	show_category(Defs.buildings[id]["category"])
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree() and card_of(id) != null:
		_scroll.ensure_control_visible(card_of(id))


func refresh() -> void:
	var cats: Array = []
	for c in Defs.CATEGORIES:
		if not choices(c).is_empty():
			cats.append(c)
	if not cats.has(category):
		category = cats[0] if not cats.is_empty() else ""
	Kit.sync(_tabs, [cats, category], func() -> void:
		for c in cats:
			var b := Kit.button(Defs.CATEGORIES[c], show_category.bind(c), "Chosen" if c == category else "")
			_tabs.add_child(b)
			if c == category:
				_show_tab.call_deferred(b))
	var ids := choices(category)
	Kit.sync(_grid, [category, ids, _pointed], _fill.bind(ids))
	var have: Dictionary = hud.stock_totals()
	for c in _cards:
		hud.fill_cost(c[0], c[1], have)
		c[2].modulate.a = 1.0 if hud.affordable(c[1], have) else 0.5


## The card of a building definition in the open category, or null.
func card_of(id: String) -> Control:
	var b: Variant = _by_id.get(id)
	return b if is_instance_valid(b) else null


func _show_tab(b: Control) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(b) and b.is_inside_tree():
		_tab_scroll.ensure_control_visible(b)


## "Uses 6 W" or "Makes 40 W", from the time power is in use.
static func watts(def: Dictionary) -> String:
	if not World.flags.get("power_grid", false):
		return ""
	if float(def.get("gen", 0.0)) > 0.0:
		return "Makes %s" % Words.watts(def["gen"])
	return "Uses %s" % Words.watts(def["power"]) if float(def.get("power", 0.0)) > 0.0 else ""


func _fill(ids: Array) -> void:
	_cards.clear()
	_by_id.clear()
	if ids.is_empty():
		empty_note(_grid, "Nothing to build yet. Look at Goals.")
	for id in ids:
		var def: Dictionary = Defs.buildings[id]
		var line := Kit.row(10)
		var pic := Kit.Icon.Piece.new(def, Vector2(92, 104))
		line.add_child(pic)
		var text := Kit.column(6)
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_label := Kit.label(def["name"], 26, Kit.TEXT, true)
		name_label.max_lines_visible = 2
		text.add_child(name_label)
		if watts(def) != "":
			text.add_child(Kit.label(watts(def), 26, Kit.BLUE))
		var cost := Kit.flow()
		cost.add_theme_constant_override("h_separation", 10)
		cost.add_theme_constant_override("v_separation", 2)
		text.add_child(cost)
		line.add_child(text)
		var b := Kit.card_button(line, hud.start_tool.bind(id), Vector2(0, (156 if def["cost"].size() <= 2 else 176) + (30 if watts(def) != "" else 0)), "Chosen" if id == _pointed else "")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(b)
		_cards.append([cost, def["cost"], pic])
		_by_id[id] = b
