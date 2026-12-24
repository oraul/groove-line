extends Control
## Everything discoveries and events put on the screen: the journal button and its neighbours at the lower
## left, the card above the bottom bar, the radio banner between the two columns of buttons, and arrows to
## what was just spotted. The systems "finds" and "events" call ensure(); it is built once, inside the HUD's
## column, below the HUD's own panels. Only one card is open at a time and the HUD's always wins.

const Kit := preload("res://src/ui/kit.gd")
const StoryIcon := preload("res://src/ui/story/story_icon.gd")
const Card := preload("res://src/ui/story/story_card.gd")
const Banner := preload("res://src/ui/story/banner.gd")
const Journal := preload("res://src/ui/story/journal_sheet.gd")
const Catcher := preload("res://src/ui/story/tap_catcher.gd")
const Gestures := preload("res://src/ui/gestures.gd")
const REFRESH := 0.25
const POINT_TIME := 10.0

var hud: Control
var card: Card
var banner: Banner
## What the card shows: "" | "site" | "event" | "request".
var page: String = ""
var site_id: int = -1

var _left: VBoxContainer
var _journal: Button
var _dot: Control
var _event: Button
var _request: Button
var _arrows: Control
var _since: float = 0.0
## The event the player has put aside, by the time it began.
var _folded_event: float = -1.0
var _unread: int = 0
## Site id -> seconds an arrow still points at it.
var _pointing: Dictionary = {}


## The layer of the running game, made when it is missing. Null without an interface.
static func ensure() -> Control:
	var h: Variant = Sim.main.get("hud") if Sim.main != null else null
	if h == null or not h.is_inside_tree() or h.get("alerts") == null:
		return null
	if not h.has_meta("story"):
		var layer: Control = load("res://src/ui/story/layer.gd").new(h)
		h.set_meta("story", layer)
		var column: Control = h.alerts.get_parent()
		column.add_child(layer)
		column.move_child(layer, 0)
		for c in h.get_children():
			if c is Gestures:
				h.add_child(Catcher.new(h, c))
				h.move_child(h.get_child(-1), c.get_index() + 1)
				break
	return h.get_meta("story")


func _init(h: Control) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrows = Control.new()
	_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrows.draw.connect(_draw_arrows)
	add_child(_arrows)
	_left = Kit.column(10)
	_left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_left.offset_left = hud.EDGE
	_left.offset_right = hud.EDGE + Kit.TAP
	add_child(_left)
	_event = _button("event", _unfold)
	_left.add_child(_event)
	_request = _button("", open_request)
	_left.add_child(_request)
	_journal = _button("book", open_journal)
	_left.add_child(_journal)
	_dot = Control.new()
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_dot.draw.connect(func() -> void:
		if _unread > 0:
			_dot.draw_circle(Vector2(-14, 14), 13, Kit.ACCENT, true, -1.0, true)
			var t := str(mini(_unread, 9))
			_dot.draw_string(get_theme_default_font(), Vector2(-14, 21) - Vector2(6, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Kit.ON_ACCENT))
	_journal.add_child(_dot)
	banner = Banner.new()
	banner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	banner.offset_left = hud.EDGE + Kit.TAP + 10
	banner.offset_right = -(hud.EDGE + Kit.TAP + 10)
	add_child(banner)
	card = Card.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_left = 8
	card.offset_right = -8
	card.offset_bottom = -hud.BAR_H - 8
	card.offset_top = card.offset_bottom
	card.on_close = close
	add_child(card)


func _ready() -> void:
	World.world_reset.connect(_forget)
	var finds := Sim.sys("finds")
	if finds != null:
		finds.site_spotted.connect(func(s: Dictionary) -> void:
			_unread += 1
			_pointing[s["id"]] = POINT_TIME)


func _forget() -> void:
	close()
	banner.clear()
	_pointing.clear()
	_unread = 0
	_folded_event = -1.0


func _button(icon: String, action: Callable) -> Button:
	var hold := Kit.row(0)
	hold.alignment = BoxContainer.ALIGNMENT_CENTER
	if icon != "":
		hold.add_child(StoryIcon.new(icon, 46, Kit.ACCENT if icon == "event" else Kit.TEXT))
	var b := Kit.card_button(hold, action, Vector2(Kit.TAP, Kit.TAP))
	hold.offset_left = 0
	hold.offset_right = 0
	b.set_meta("hold", hold)
	for s in [["normal", Kit.PANEL], ["hover", Kit.PANEL], ["pressed", Kit.BUTTON_DOWN]]:
		b.add_theme_stylebox_override(s[0], Kit.box(s[1], 22, 10))
	return b


# ---------------------------------------------------------------- opening and closing

func open_site(id: int) -> void:
	hud.close_sheet()
	hud.end_tool()
	hud.clear_selection()
	_fold_event()
	page = "site"
	site_id = id
	var finds := Sim.sys("finds")
	if finds != null:
		finds.fresh.erase(id)
	refresh()


## From the journal: the camera goes there and the card opens.
func go_to_site(id: int) -> void:
	var finds := Sim.sys("finds")
	var s: Dictionary = finds.site(id) if finds != null else {}
	if s.is_empty():
		return
	open_site(id)
	# The place ends up in the free part of the screen, above the card.
	hud.go_to(Vector2(s["cell"]) + Iso.to_cell(Vector2(0, 110.0 / hud.view.zoom), hud.view.rot))


func open_request() -> void:
	hud.close_sheet()
	hud.end_tool()
	hud.clear_selection()
	_fold_event()
	page = "request"
	refresh()


func open_journal(tab: String = "finds") -> void:
	if hud.sheet_name == "journal":
		hud.close_sheet()
		return
	hud.end_tool()
	hud.close_sheet()
	hud.clear_selection()
	close()
	var s := Journal.new(hud, self, tab)
	s.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	s.offset_left = 8
	s.offset_right = -8
	s.offset_bottom = -hud.BAR_H - 8
	s.anchor_top = 0.27
	s.offset_top = 0
	hud.sheet = s
	hud.sheet_name = "journal"
	hud.alerts.get_parent().add_child(s)
	_unread = 0
	_dot.queue_redraw()
	hud.refresh()


## Puts the open card away. An event stays as a badge until it is answered.
func close() -> void:
	if page == "event":
		_fold_event()
	page = ""
	card.leave()


func _fold_event() -> void:
	var events := Sim.sys("events")
	if events != null and not events.current.is_empty() and page == "event":
		_folded_event = float(events.current["born"])


func _unfold() -> void:
	_folded_event = -1.0
	hud.close_sheet()
	hud.end_tool()
	hud.clear_selection()
	page = "event"
	refresh()


# ---------------------------------------------------------------- every frame

## The open event, or its badge, is on the screen for the player to answer.
func can_answer() -> bool:
	return card.is_visible_in_tree() if page == "event" else _left.is_visible_in_tree()


func hud_busy() -> bool:
	return hud.sheet != null or hud.tool != null or hud.card.visible


func _process(delta: float) -> void:
	var finds := Sim.sys("finds")
	var events := Sim.sys("events")
	visible = finds != null or events != null
	if not visible:
		return
	if hud_busy() and page != "":
		close()
	_since += delta
	if _since >= REFRESH:
		_since = 0.0
		refresh()
	_place(delta)
	_run_banner(delta, events)
	for id in _pointing.keys():
		_pointing[id] -= delta
		if _pointing[id] <= 0.0:
			_pointing.erase(id)
	if not _pointing.is_empty() or _arrows.has_meta("drawn"):
		_arrows.queue_redraw()


## Keeps the buttons on both sides just above whatever card is open.
func _place(_delta: float) -> void:
	var corner: Variant = hud.get("_corner")
	var lift: float = hud.BAR_H + hud.EDGE
	if card.visible:
		lift += card.size.y + 8.0
		if corner is Control:
			corner.offset_bottom = -lift
			corner.offset_top = -lift
			corner.visible = card.size.y <= hud.size.y * 0.55
	elif corner is Control:
		lift = -corner.offset_bottom
	# On a crowded screen the messages go before the buttons.
	var said: float = hud.alerts.offset_top + (hud.alerts.size.y if hud.alerts.get_child_count() > 0 else 0.0)
	if corner is Control and corner.visible and size.y - lift - corner.size.y < said:
		corner.visible = false
	_left.offset_bottom = -lift
	_left.offset_top = -lift
	_left.visible = hud.sheet == null and (not corner is Control or corner.visible)
	banner.offset_bottom = -lift
	banner.offset_top = -lift


func _run_banner(delta: float, events: Object) -> void:
	if events == null:
		return
	if not banner.busy and not events.radio.is_empty() and not hud.dialog.visible:
		var m: Dictionary = events.radio.pop_front()
		banner.say(m["who"], m["text"])
	banner.visible = banner.busy and _left.visible and not hud.dialog.visible
	if banner.visible:
		banner.run(delta)


func refresh() -> void:
	var finds := Sim.sys("finds")
	var events := Sim.sys("events")
	var open: Dictionary = events.card() if events != null else {}
	if not hud_busy() and not hud.dialog.visible:
		if page == "" and finds != null and not finds.fresh.is_empty():
			open_site(finds.fresh[0])
			return
		if page == "" and not open.is_empty() and float(events.current["born"]) != _folded_event:
			page = "event"
	match page:
		"site": _show_site(finds)
		"event":
			if open.is_empty():
				page = ""
				card.leave()
			else:
				_show_event(events, open)
		"request": _show_request(events)
	_event.visible = not open.is_empty() and page != "event"
	var wanted: Dictionary = events.request if events != null else {}
	_request.visible = not wanted.is_empty() and page != "request"
	if not wanted.is_empty():
		var hold: Control = _request.get_meta("hold")
		var ready: bool = events.can_send_request()
		var left := maxi(0, int(float(wanted["until"]) - Sim.time))
		Kit.sync(hold, [wanted["item"], left / 60, ready], func() -> void:
			var col := VBoxContainer.new()
			col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.alignment = BoxContainer.ALIGNMENT_CENTER
			col.add_theme_constant_override("separation", 0)
			var i := ItemIcon.new(wanted["item"], 46)
			i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			col.add_child(i)
			var l := Kit.label("Send" if ready else ("%d min" % (left / 60 + 1)), 22, Kit.GOOD if ready else Kit.ACCENT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(l)
			hold.add_child(col))
	_dot.queue_redraw()


# ---------------------------------------------------------------- pages

func _show_event(events: Object, e: Dictionary) -> void:
	var choices: Array = []
	for i in e["choices"].size():
		var c: Dictionary = e["choices"][i]
		choices.append({"label": c["label"], "note": c["note"] if c["ok"] else "%s %s" % [c["note"], c["reason"]], "ok": c["ok"],
			"action": func() -> void:
				page = ""
				card.leave()
				events.choose(i)
				hud.forget_stock()})
	card.show_page({"key": "event%s%s" % [e["id"], events.current["born"]], "icon": "event", "title": e["title"], "text": e["text"], "choices": choices, "fold": true})


func _show_request(events: Object) -> void:
	if events == null or events.request.is_empty():
		page = ""
		card.leave()
		return
	var r: Dictionary = events.request
	var left := maxi(0, int(float(r["until"]) - Sim.time))
	var have := mini(World.stock(r["item"]), int(r["n"]))
	card.show_page({"key": "request", "icon": "radio", "title": "For Lantern station", "sub": "%d:%02d left" % [left / 60, left % 60],
		"text": "They are hoping for %s. Storage holds %d of %d." % [events.list_items({r["item"]: int(r["n"])}), have, int(r["n"])],
		"choices": [{"label": "Send now", "note": "" if have >= int(r["n"]) else "Not enough yet.", "ok": have >= int(r["n"]), "kind": "Primary",
			"action": func() -> void:
				if events.send_request():
					hud.forget_stock()
				close()}]})


func _show_site(finds: Object) -> void:
	var s: Dictionary = finds.site(site_id) if finds != null else {}
	if s.is_empty():
		close()
		return
	var p := {"key": "site%d%s" % [site_id, s["state"]], "site": s, "title": s["title"], "text": s["text"], "choices": [], "notes": []}
	match s["state"]:
		"spotted":
			p["text"] = finds.guess(s)
			p["sub"] = "%d steps %s of the hub" % [finds.steps_to(Vector2(World.start_cell), s), finds.direction(World.start_cell, s["cell"])]
			_offer_visit(finds, s, p)
		"choice":
			for o in finds.options(s):
				p["choices"].append({"label": o["label"], "note": o["note"] if o["ok"] else o["note"] + " Not enough parts yet.", "ok": o["ok"],
					"action": func() -> void:
						finds.decide(site_id, o["id"])
						finds.fresh.erase(site_id)
						hud.forget_stock()
						refresh()})
		"waiting":
			p["sub"] = "Waiting for a free bed"
		"done":
			p["items"] = s["found"]
			if s["found"].is_empty():
				p["notes"] = [[s["line"], Kit.GOOD]]
			if s.has("page"):
				p["sub"] = "Page %d of %d" % [s["page"], finds.Stories.PAGES.size()]
			elif s.has("region"):
				p["sub"] = finds.Stories.TYPES[s["type"]]["name"]
	card.show_page(p)


func _offer_visit(finds: Object, s: Dictionary, p: Dictionary) -> void:
	var who: String = finds.visitor(s["id"])
	if who != "":
		p["notes"].append(["%s is on the way." % who, Kit.GOOD])
		p["choices"].append({"label": "Show %s" % who, "note": "", "action": _follow.bind(who)})
		return
	var a: Object = finds.best_for(s)
	if a == null:
		p["choices"].append({"label": "Send someone", "note": "Nobody can go right now.", "ok": false, "action": Callable()})
		return
	if not finds.has_water_for(a, s):
		p["notes"].append(["It is a long walk, and %s should drink first." % a.name, Kit.BAD])
	p["choices"].append({"label": "Send someone", "note": "%s is the best choice, %d steps away." % [a.name, finds.steps_to(a.pos, s)], "kind": "Primary",
		"action": func() -> void:
			finds.investigate(s["id"], a)
			refresh()})


func _follow(who: String) -> void:
	var crew := Sim.sys("crew")
	close()
	for a in crew.astronauts:
		if a.name == who and a.alive:
			hud.select_astronaut(a)
			hud.go_to(a.pos)


# ---------------------------------------------------------------- arrows

## Arrows at the edge of the map towards what was just spotted.
func _draw_arrows() -> void:
	if _pointing.is_empty() or hud_busy() or page != "":
		_arrows.remove_meta("drawn")
		return
	_arrows.set_meta("drawn", true)
	var finds := Sim.sys("finds")
	var top: float = hud.alerts.offset_top + hud.alerts.size.y + 50.0
	var base: float = size.y + _left.offset_bottom - (_left.size.y + 60.0)
	if banner.visible:
		base = minf(base, banner.position.y - 50.0)
	var free := Rect2(50, top, size.x - 100, maxf(60.0, base - top))
	var mid := free.get_center()
	for id in _pointing:
		var s: Dictionary = finds.site(id)
		if s.is_empty() or s["state"] == "done":
			continue
		var at: Vector2 = hud.view.cell_to_screen(Vector2(s["cell"])) - global_position
		if free.has_point(at):
			continue
		var d := at - mid
		var p := mid + d * minf(free.size.x * 0.5 / maxf(absf(d.x), 0.01), free.size.y * 0.5 / maxf(absf(d.y), 0.01))
		var alpha := clampf(_pointing[id], 0.0, 1.0)
		var dir := d.normalized()
		var side := dir.orthogonal()
		_arrows.draw_circle(p, 30, Color(Kit.PANEL, 0.9 * alpha), true, -1.0, true)
		_arrows.draw_colored_polygon(PackedVector2Array([p + dir * 46, p + dir * 31 + side * 13, p + dir * 31 - side * 13]), Color(Kit.ACCENT, alpha))
		_arrows.draw_string(get_theme_default_font(), p + Vector2(-8, 12), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(Kit.ACCENT, alpha))
