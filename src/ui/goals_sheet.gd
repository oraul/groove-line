extends "res://src/ui/sheet.gd"
## Milestones tier by tier, and the state of the space elevator.

const Words := preload("res://src/systems/production/words.gd")

var tier: int = -1
var elevator: bool = false
var _switch: HBoxContainer
var _tiers: HBoxContainer
var _tier_scroll: ScrollContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
## [cost box, cost, start button or null, note label or null, id, box for what storage has of the rest or null].
## The note under the collected one says when its parts go to building sites first.
var _open_cards: Array = []
## How many milestones were done at the last look: the collected one is reached while the sheet is open.
var _done: int = -1


func _init(h: Control) -> void:
	super(h, "Goals")
	_switch = Kit.row(8)
	body.add_child(_switch)
	_tiers = Kit.row(8)
	_tier_scroll = Kit.scroller(_tiers, true)
	_tier_scroll.custom_minimum_size.y = Kit.TAP
	body.add_child(_tier_scroll)
	_list = Kit.column(10)
	_scroll = Kit.scroller(_list)
	body.add_child(_scroll)


func _tier_open(t: int) -> bool:
	var progress := Sim.sys("progress")
	return progress == null or not progress.has_method("tier_open") or progress.tier_open(t)


static func milestones_of(t: int) -> Array:
	return Defs.milestone_order.filter(func(id: String) -> bool: return int(Defs.milestones[id]["tier"]) == t)


## The first open tier with something left to do.
func current_tier() -> int:
	var last := 0
	for t in Defs.tiers.size():
		if not _tier_open(t):
			continue
		last = t
		for id in milestones_of(t):
			if not World.milestones_done.has(id):
				return t
	return last


func show_tier(t: int) -> void:
	tier = t
	_scroll.scroll_vertical = 0
	refresh()


func show_elevator(on: bool) -> void:
	elevator = on
	_scroll.scroll_vertical = 0
	refresh()


## Id of the milestone whose parts are being brought to the hub, or "".
static func collecting() -> String:
	var progress := Sim.sys("progress")
	var id: Variant = progress.get("collecting") if progress != null else null
	return id if id is String else ""


func refresh() -> void:
	var progress := Sim.sys("progress")
	var now := collecting()
	var done := World.milestones_done.size()
	if tier < 0:
		tier = int(Defs.milestones[now]["tier"]) if now != "" else current_tier()
	elif _done >= 0 and _done != done and milestones_of(tier).all(func(m: String) -> bool: return World.milestones_done.has(m)):
		tier = current_tier()
	_done = done
	var lift: Dictionary = progress.elevator_status() if progress != null and progress.has_method("elevator_status") else {}
	_switch.visible = not lift.is_empty()
	if lift.is_empty():
		elevator = false
	Kit.sync(_switch, elevator, func() -> void:
		for e in [["Milestones", false], ["Space elevator", true]]:
			var b := Kit.button(e[0], show_elevator.bind(e[1]), "Chosen" if e[1] == elevator else "")
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_switch.add_child(b))
	_tier_scroll.visible = not elevator
	if elevator:
		_show_elevator(lift)
	else:
		_show_tier()
	var have: Dictionary = hud.stock_totals()
	for c in _open_cards:
		if c[4] != "" and c[4] == now:
			_fill_collected(c, progress, have)
			continue
		hud.fill_cost(c[0], c[1], have, true)
		if c[2] != null:
			c[2].disabled = not progress.can_collect(c[4]).get("ok", false)
			var r: Dictionary = progress.can_buy(c[4])
			c[3].text = str(r.get("reason", "")) if not r.get("ok", false) else ("" if c[1].is_empty() else "Storage has all of it.")
			c[3].visible = c[3].text != ""


## What has come to the hub of each part, and what storage has of those that are still missing.
func _fill_collected(c: Array, progress: Object, have: Dictionary) -> void:
	var got: Dictionary = progress.delivered(c[4])
	var left: Dictionary = progress.missing(c[4])
	var parts: Array = c[1].keys().map(func(k: String) -> Array:
		return [k, "%d/%d" % [int(got.get(k, 0)), int(c[1][k])], Kit.TEXT if left.has(k) else Kit.GOOD])
	var rest: Array = left.keys().map(func(k: String) -> Array: return [k, str(int(have.get(k, 0))), Kit.TEXT if int(have.get(k, 0)) > 0 else Kit.DIM])
	c[3].visible = progress.has_method("held_back") and progress.held_back()
	for e in [[c[0], parts], [c[5], rest]]:
		Kit.sync(e[0], e[1], func() -> void:
			for p in e[1]:
				e[0].add_child(Kit.chip(p[0], p[1], p[2])))


func _show_tier() -> void:
	var progress := Sim.sys("progress")
	var open: Array = []
	for t in Defs.tiers.size():
		open.append(_tier_open(t))
	Kit.sync(_tiers, [tier, open], func() -> void:
		for t in open.size():
			var line := Kit.row(8)
			line.alignment = BoxContainer.ALIGNMENT_CENTER
			if not open[t]:
				line.add_child(Kit.Icon.new("lock", 28, Kit.DIM))
			var text := "%d %s" % [t, Defs.tiers[t]["name"]]
			line.add_child(Kit.label(text, Kit.BODY, Kit.ACCENT if t == tier else (Kit.TEXT if open[t] else Kit.DIM)))
			var wide := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.BODY).x
			var b := Kit.card_button(line, show_tier.bind(t), Vector2(wide + 40 + (0 if open[t] else 36), Kit.TAP), "Chosen" if t == tier else "")
			_tiers.add_child(b)
			if t == tier:
				_show_tab.call_deferred(b))
	var ids := milestones_of(tier)
	var now := collecting()
	if ids.has(now):
		ids.erase(now)
		ids.push_front(now)
	var can: Array = progress.available() if progress != null and progress.has_method("available") else []
	var states: Array = []
	for id in ids:
		states.append("done" if World.milestones_done.has(id) else "now" if id == now else ("open" if can.has(id) else ("view" if progress == null else "later")))
	Kit.sync(_list, ["tier", ids, states], func() -> void:
		_open_cards.clear()
		if tier < Defs.tiers.size() and not open[tier]:
			var sections := int(Defs.tiers[tier].get("sections", 0))
			_list.add_child(Kit.label("Opens when tier 0 is complete." if sections == 0 else
				"Opens when elevator section %d is built and its first shipment is sent." % sections, Kit.BODY, Kit.ACCENT, true))
		if ids.is_empty():
			empty_note(_list, "No milestones here yet.")
		for i in ids.size():
			_milestone_card(ids[i], states[i]))


func _show_tab(b: Control) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(b) and b.is_inside_tree():
		_tier_scroll.ensure_control_visible(b)


func _milestone_card(id: String, state: String) -> void:
	var m: Dictionary = Defs.milestones[id]
	var p := Kit.panel(Kit.CARD, 18, 16)
	var col := Kit.column(8)
	p.add_child(col)
	var top := Kit.row(10)
	top.add_child(Kit.label(id, 28, Kit.ACCENT if state in ["open", "now"] else Kit.DIM))
	top.add_child(Kit.label(m["name"], 28, Kit.TEXT, true))
	if state == "done":
		top.add_child(Kit.Icon.new("check", 40, Kit.GOOD))
	elif state == "now":
		top.add_child(Kit.label("Collecting", 26, Kit.ACCENT))
	elif state == "later":
		top.add_child(Kit.Icon.new("lock", 32, Kit.FAINT))
	col.add_child(top)
	_list.add_child(p)
	if state == "done":
		return
	if m.get("desc", "") != "":
		col.add_child(Kit.label(m["desc"], 26, Kit.DIM, true))
	var names: Array = []
	for b in m.get("buildings", []):
		names.append(Defs.buildings.get(b, {}).get("name", b))
	for r in m.get("recipes", []):
		var n: String = Defs.recipes.get(r, {}).get("name", r)
		if not names.has(n):
			names.append(n)
	if not names.is_empty():
		col.add_child(Kit.label("Unlocks " + ", ".join(names), 26, Kit.TEXT, true))
	if state == "now":
		_collected_card(col, id, m.get("cost", {}))
		return
	var line := Kit.row(12)
	var cost := Kit.flow()
	cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(cost)
	col.add_child(line)
	var buy: Button = null
	var why: Label = null
	if state == "open":
		buy = Kit.button("Start", _start.bind(id), "Primary")
		buy.custom_minimum_size.x = 170
		line.add_child(buy)
		why = Kit.label("", 26, Kit.DIM, true)
		col.add_child(why)
	_open_cards.append([cost, m.get("cost", {}), buy, why, id, null])


## The milestone being collected: what is at the hub, what storage has of the rest, and a way to stop.
func _collected_card(col: Control, id: String, cost: Dictionary) -> void:
	var boxes: Array = []
	for text in ["At the hub", "In storage"]:
		var line := Kit.row(12)
		var l := Kit.label(text, 26, Kit.DIM)
		l.custom_minimum_size.x = 140
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		line.add_child(l)
		boxes.append(Kit.flow())
		line.add_child(boxes[-1])
		col.add_child(line)
	var note := Kit.label("Building sites come first.", 26, Kit.ACCENT, true)
	note.visible = false
	col.add_child(note)
	var last := Kit.row(12)
	last.add_child(Kit.label("The crew carries the parts to the hub. If you stop or start another one, they go back to storage.", 26, Kit.DIM, true))
	var stop := Kit.button("Stop", _stop)
	stop.custom_minimum_size.x = 170
	stop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	last.add_child(stop)
	col.add_child(last)
	_open_cards.append([boxes[0], cost, null, note, id, boxes[1]])


func _start(id: String) -> void:
	var progress := Sim.sys("progress")
	if progress != null and progress.collect(id):
		hud.forget_stock()
		_scroll.scroll_vertical = 0
	refresh()


func _stop() -> void:
	var progress := Sim.sys("progress")
	if progress != null:
		progress.stop_collecting()
		hud.forget_stock()
	refresh()


func _show_elevator(s: Dictionary) -> void:
	var stage: String = s.get("stage", "")
	var progress := Sim.sys("progress")
	var orbit: Dictionary = progress.orbit_status() if progress.has_method("orbit_status") else {}
	Kit.sync(_list, ["elevator", s.get("section", 0), s.get("name", ""), stage, s.get("cabin", 1), s.get("wants", {}).keys(), orbit.get("item", "")], func() -> void:
		_open_cards.clear()
		var p := Kit.panel(Kit.CARD, 18, 16)
		var col := Kit.column(10)
		p.add_child(col)
		var top := Kit.row(12)
		top.add_child(Kit.Icon.new("tower", 56, Kit.ACCENT))
		var title: String = s.get("name", "")
		top.add_child(Kit.label(title if stage != "done" else "The elevator is complete", 30, Kit.TEXT, true))
		col.add_child(top)
		var steps := {"site": "Place the elevator site from the Build menu to begin.", "build": "Bring these parts to the elevator to build this section.",
			"ship": "Send this shipment up the elevator.", "done": "Every shipment has gone up."}
		if stage != "done":
			# The last entries only ship something: they add no section to the tower.
			var at := int(s.get("section", 0))
			var last: int = Defs.elevator.map(func(e: Dictionary) -> bool: return not e["cost"].is_empty()).rfind(true) + 1
			var left := Defs.elevator.size() - at
			col.add_child(Kit.label("Section %d of %d" % [at + 1, last] if at < last else ("The last shipment" if left == 1 else "The tower stands. %d shipments left" % left), 26, Kit.DIM))
		if stage == "ship" and int(s.get("cabins", 1)) > 1:
			col.add_child(Kit.label("Cabin %d of %d" % [int(s["cabin"]), int(s["cabins"])], 28, Kit.TEXT))
			steps["ship"] = "Fill the cabin and it goes up with its part of the music." if s["cabin"] < s["cabins"] else "The last cabin plays the whole phrase."
		col.add_child(Kit.label(steps.get(stage, ""), 26, Kit.DIM, true))
		if not s.get("wants", {}).is_empty():
			var names: Array = s["wants"].keys().map(func(k: String) -> String: return Words.lower_first(Defs.item_name(k)))
			col.add_child(Kit.label("Needed: %s." % ", ".join(names), 26, Kit.TEXT, true))
			var cost := Kit.flow()
			col.add_child(cost)
			_open_cards.append([cost, s.get("wants", {}), null, null, "", null])
		_list.add_child(p)
		if not orbit.is_empty():
			_orbit_card(orbit))
	# The main order comes first in _open_cards when it wants anything, then the request from orbit.
	var at := 0
	if not s.get("wants", {}).is_empty():
		_open_cards[0][1] = s["wants"]
		at = 1
	if not orbit.is_empty() and _open_cards.size() > at:
		_open_cards[at][1] = {orbit["item"]: orbit["left"]}


## The small request beside the order of the tower.
func _orbit_card(orbit: Dictionary) -> void:
	var p := Kit.panel(Kit.CARD, 18, 16)
	var col := Kit.column(10)
	p.add_child(col)
	col.add_child(Kit.label("Request from orbit", 30, Kit.TEXT, true))
	col.add_child(Kit.label("A few pieces go up in a small cabin that plays its own notes. It never holds up the tower.", 26, Kit.DIM, true))
	var cost := Kit.flow()
	col.add_child(cost)
	_open_cards.append([cost, {orbit["item"]: orbit["left"]}, null, null, "", null])
	_list.add_child(p)
