extends "res://src/ui/sheet.gd"
## Everyone in the colony, those in trouble first.

const TROUBLE := {"collapsed": 0, "thirsty": 1, "hungry": 2, "fine": 3, "dead": 4}
const STATE_TEXT := {"fine": "Fine", "hungry": "Hungry", "thirsty": "Thirsty", "collapsed": "Collapsed", "dead": "Lost"}

var _summary: HFlowContainer
var _list: VBoxContainer
var _rows: Array = []


func _init(h: Control) -> void:
	super(h, "Crew")
	_summary = Kit.flow()
	_summary.add_theme_constant_override("h_separation", 24)
	body.add_child(_summary)
	_list = Kit.column(10)
	body.add_child(Kit.scroller(_list))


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
	var supplies: Array = []
	var fed := int(have.get("ration", 0)) + int(have.get("meal", 0)) > 0
	for i in ["ration", "meal", "drinking_water"]:
		# One kind of food is enough; the other is only listed while there is some.
		if Defs.items.has(i) and (int(have.get(i, 0)) > 0 or i == "drinking_water" or not fed):
			supplies.append([i, int(have.get(i, 0))])
	Kit.sync(_summary, [alive, beds, supplies, crew != null], func() -> void:
		if crew != null:
			_summary.add_child(Kit.label("%d crew, %s" % [alive, Kit.count(beds, "bed")], Kit.BODY, Kit.DIM))
		for s in supplies:
			_summary.add_child(Kit.chip(s[0], "%s %d" % [Defs.item_name(s[0]), s[1]], Kit.TEXT if s[1] > 0 else Kit.BAD)))
	var order := people.duplicate()
	# Sorting is not stable in the engine, so the original place breaks ties.
	order.sort_custom(func(x: Object, y: Object) -> bool:
		var rx: int = TROUBLE.get(x.state, 3)
		var ry: int = TROUBLE.get(y.state, 3)
		return rx < ry if rx != ry else people.find(x) < people.find(y))
	var key: Array = []
	for a in order:
		key.append(a.get_instance_id())
	Kit.sync(_list, key, func() -> void:
		_rows.clear()
		if order.is_empty():
			empty_note(_list, "No crew yet.")
		for a in order:
			_add_row(a))
	for r in _rows:
		_update(r)


func _add_row(a: Object) -> void:
	var line := Kit.row(14)
	var face := Kit.Icon.new("crew", 60.0)
	line.add_child(face)
	var text := Kit.column(2)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Kit.row(12)
	var who := Kit.label(a.name, 28)
	who.clip_text = true
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(who)
	var state := Kit.label("", 26)
	top.add_child(state)
	text.add_child(top)
	var job := Kit.label("", 26, Kit.DIM)
	job.clip_text = true
	job.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(job)
	line.add_child(text)
	var bars := Kit.column(10)
	bars.size_flags_horizontal = Control.SIZE_SHRINK_END
	bars.alignment = BoxContainer.ALIGNMENT_CENTER
	var food := Meter.new("food", Kit.ACCENT, 170)
	var water := Meter.new("water", Kit.BLUE, 170)
	bars.add_child(food)
	bars.add_child(water)
	line.add_child(bars)
	_list.add_child(Kit.card_button(line, _open.bind(a), Vector2(0, 112)))
	_rows.append([a, face, state, job, food, water])


func _update(r: Array) -> void:
	var a: Object = r[0]
	var col := state_color(a.state)
	r[1].color = col
	r[2].text = STATE_TEXT.get(a.state, str(a.state).capitalize())
	r[2].add_theme_color_override("font_color", col)
	r[3].text = a.job_text if a.alive else "Remembered here."
	r[4].value = a.food
	r[5].value = a.water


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
