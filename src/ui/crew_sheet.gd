extends "res://src/ui/sheet.gd"
## Everyone in the colony, those in trouble first, and below them those it has lost.

const Parts := preload("res://src/ui/crew/parts.gd")
const Conditions := preload("res://src/data/conditions.gd")
const Portrait := preload("res://src/ui/crew/portrait.gd")
const ChainStrip := preload("res://src/ui/crew/chain_strip.gd")
const HatIcon := preload("res://src/ui/crew/hat_icon.gd")
const Roles := preload("res://src/systems/crew/roles.gd")
const Remembered := preload("res://src/ui/crew/remembered.gd")
const TROUBLE := {"collapsed": 0, "thirsty": 1, "hungry": 2, "fine": 3, "dead": 4}
const STATE_TEXT := {"fine": "Fine", "hungry": "Hungry", "thirsty": "Thirsty", "collapsed": "Collapsed", "dead": "Lost"}

var _summary: HFlowContainer
var _list: VBoxContainer
var _waiting: VBoxContainer
var _anyone: VBoxContainer
var _remembered: Remembered
var _water: ChainStrip
var _food: ChainStrip
var _rows: Array = []
var _scroll: ScrollContainer


func _init(h: Control) -> void:
	super(h, "Crew")
	_summary = Kit.flow()
	_summary.add_theme_constant_override("h_separation", 24)
	body.add_child(_summary)
	_waiting = Kit.column(0)
	body.add_child(_waiting)
	_list = Kit.column(10)
	var all := Kit.column(10)
	_water = ChainStrip.new(h, "Water", "cup")
	_food = ChainStrip.new(h, "Food", "bowl")
	all.add_child(_list)
	all.add_child(_water)
	all.add_child(_food)
	_anyone = Kit.column(0)
	all.add_child(_anyone)
	_remembered = Remembered.new()
	all.add_child(_remembered)
	_scroll = Kit.scroller(all)
	body.add_child(_scroll)


## Scrolls down to the way of water or food.
func show_supplies(water: bool) -> void:
	refresh()
	# The rows need a moment to take their places.
	await get_tree().process_frame
	if is_inside_tree():
		_scroll.ensure_control_visible(_water if water else _food)


static func state_color(state: String) -> Color:
	match state:
		"fine": return Kit.GOOD
		"hungry", "thirsty": return Kit.ACCENT
		"dead": return Kit.FAINT
	return Kit.BAD


func refresh() -> void:
	var crew := Sim.sys("crew")
	var people: Array = crew.get("astronauts") if crew != null and crew.get("astronauts") != null else []
	var have: Dictionary = hud.stock_totals()
	var alive := 0
	for a in people:
		if a.alive:
			alive += 1
	var beds: int = crew.beds() if crew != null and crew.has_method("beds") else 0
	var chain: Object = crew.get("chain") if crew != null else null
	# The two chains tell it better.
	var supplies: Array = []
	var fed := int(have.get("ration", 0)) + int(have.get("meal", 0)) > 0
	for i in (["ration", "meal", "drinking_water"] if chain == null else []):
		# One kind of food is enough; the other is only listed while there is some.
		if Defs.items.has(i) and (int(have.get(i, 0)) > 0 or i == "drinking_water" or not fed):
			supplies.append([i, int(have.get(i, 0))])
	var roles: Object = crew.get("roles") if crew != null else null
	var jobs: String = roles.count_text() if roles != null else ""
	Kit.sync(_summary, [alive, beds, supplies, crew != null, jobs], func() -> void:
		if crew != null:
			_summary.add_child(Kit.label("%d crew, %s" % [alive, Kit.count(beds, "bed")], Kit.BODY, Kit.DIM))
		if roles != null and alive > 0:
			_summary.add_child(Kit.label(jobs if jobs != "" else "Tap a hat to give someone a role", Kit.BODY, Kit.TEXT if jobs != "" else Kit.ACCENT))
		for s in supplies:
			_summary.add_child(Kit.chip(s[0], "%s %d" % [Defs.item_name(s[0]), s[1]], Kit.TEXT if s[1] > 0 else Kit.BAD)))
	_water.visible = chain != null
	_food.visible = chain != null
	if chain != null:
		_water.show_chain(chain.water())
		_food.show_chain(chain.food())
	_remembered.refresh(people)
	var order := people.filter(func(a: Object) -> bool: return a.alive)
	# Sorting is not stable in the engine, so the original place breaks ties.
	order.sort_custom(func(x: Object, y: Object) -> bool:
		var rx: float = TROUBLE.get(x.state, 3) - (0.5 if unwell(x) != "" else 0.0)
		var ry: float = TROUBLE.get(y.state, 3) - (0.5 if unwell(y) != "" else 0.0)
		return rx < ry if rx != ry else people.find(x) < people.find(y))
	var key: Array = []
	for a in order:
		key.append(a.get_instance_id())
	Kit.sync(_list, key, func() -> void:
		_rows.clear()
		if order.is_empty():
			empty_note(_list, "No crew yet." if people.is_empty() else "Nobody is left. A relief ship is on its way.")
		for a in order:
			_add_row(a))
	for r in _rows:
		_update(r)
	_arrivals(crew)


## A row on top while candidates wait, and the setting to let anyone come at the bottom.
func _arrivals(crew: Object) -> void:
	var list: Variant = crew.get("candidates") if crew != null else null
	_waiting.visible = list is Array and not list.is_empty()
	_anyone.visible = list is Array
	if not list is Array:
		return
	Kit.sync(_waiting, _waiting.visible, func() -> void:
		var line := Kit.row(14)
		line.add_child(Kit.Icon.new("good", 48, Kit.ACCENT))
		var l := Kit.label("New arrival waiting", 28)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(l)
		line.add_child(Kit.label("Choose", 26, Kit.ACCENT))
		line.add_child(Kit.Icon.new("right", 34, Kit.ACCENT))
		_waiting.add_child(Kit.card_button(line, hud.open_sheet.bind("arrival"), Vector2(0, Kit.TAP), "Chosen")))
	Kit.sync(_anyone, crew.auto_choose, func() -> void:
		var line := Kit.row(14)
		var l := Kit.label("Let anyone come, without asking me", 26)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(l)
		line.add_child(Kit.label("On" if crew.auto_choose else "Off", 26, Kit.GOOD if crew.auto_choose else Kit.DIM))
		_anyone.add_child(Kit.card_button(line, _toggle_anyone, Vector2(0, Kit.TAP))))


func _toggle_anyone() -> void:
	var crew := Sim.sys("crew")
	crew.auto_choose = not crew.auto_choose
	refresh()


func _add_row(a: Object) -> void:
	var line := Kit.row(14)
	var face := Portrait.new(a, 80.0)
	line.add_child(face)
	var text := Kit.column(2)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Kit.row(12)
	var who := Kit.label(a.name, 28)
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(who)
	var state := Kit.label("", 26)
	top.add_child(state)
	text.add_child(top)
	# What they are doing may take two lines.
	var job := Kit.label("", 24, Kit.DIM, true)
	job.max_lines_visible = 2
	job.custom_minimum_size.y = 72
	job.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(job)
	line.add_child(text)
	var bars := GridContainer.new()
	bars.columns = 2
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var meters := {}
	for m in [["health", Parts.HEALTH], ["food", Kit.ACCENT], ["mood", Parts.MOOD], ["water", Kit.BLUE]]:
		if a.get(m[0]) != null:
			meters[m[0]] = Meter.new(m[0], m[1], 118 if a.get("role") == null else 88)
			bars.add_child(meters[m[0]])
	line.add_child(bars)
	var card := Kit.card_button(line, _open.bind(a), Vector2(0, 136))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var both := Kit.row(8)
	both.add_child(card)
	_list.add_child(both)
	var hat: HatIcon = null
	var what: Label = null
	if a.get("role") != null:
		# The hat beside the row gives them the next role.
		var col := Kit.column(0)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		hat = HatIcon.new(a.role, 64)
		hat.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(hat)
		what = Kit.label("", 24, Kit.DIM)
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(what)
		both.add_child(Kit.card_button(col, _next_role.bind(a), Vector2(112, 136)))
	_rows.append([a, face, state, job, meters, hat, what])


func _next_role(a: Object) -> void:
	Sim.sys("crew").roles.next(a)
	refresh()


func _update(r: Array) -> void:
	var a: Object = r[0]
	var col := state_color(a.state)
	var hurt := unwell(a)
	r[1].hurt = hurt != ""
	r[2].text = STATE_TEXT.get(a.state, str(a.state).capitalize())
	if hurt != "" and a.state == "fine":
		col = Kit.BAD
		r[2].text = hurt
	r[1].color = Kit.BAD if hurt != "" else col
	r[2].add_theme_color_override("font_color", col)
	r[3].text = a.job_text
	if r[5] != null:
		r[1].refresh()
		r[5].role = a.role
		r[6].text = Roles.NAMES[a.role]
	for m in r[4]:
		r[4][m].value = a.get(m)


## "Hurt" or "Sick" for a living astronaut with a condition, "Weak" for low health, else "".
static func unwell(a: Object) -> String:
	if not a.alive or a.get("conditions") == null:
		return ""
	if not a.conditions.is_empty():
		return "Sick" if Conditions.ALL[a.conditions[0]["id"]]["sick"] else "Hurt"
	return "Weak" if a.health < 0.5 else ""


func _open(a: Object) -> void:
	hud.close_sheet()
	hud.select_astronaut(a)
	hud.go_to(a.pos)


## A small labelled level bar.
class Meter extends Control:
	var icon: String
	var color: Color
	var value: float = 0.0:
		set(v):
			if absf(v - value) > 0.004:
				value = v
				queue_redraw()

	func _init(icon_name: String, tint: Color, wide: float) -> void:
		icon = icon_name
		color = tint
		custom_minimum_size = Vector2(wide, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Kit.Icon.paint(self, icon, Vector2(15, size.y * 0.5), 30, color)
		var r := Rect2(40, size.y * 0.5 - 7, size.x - 40, 14)
		draw_style_box(Kit.box(Color(0, 0, 0, 0.45), 7, 0), r)
		var v := clampf(value, 0.0, 1.0)
		if v > 0.01:
			r.size.x = maxf(14.0, r.size.x * v)
			draw_style_box(Kit.box(Kit.BAD if v < 0.25 else color, 7, 0), r)
