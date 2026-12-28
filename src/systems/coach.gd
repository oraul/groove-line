extends Node
## System "coach": always shows the next thing to do and why.
##
## About once a second it looks at the colony and picks, in this order: the worst problem (urgent.gd), then
## the next step (guide.gd, planner.gd). New things are explained once each (explainers.gd). The card is
## src/ui/coach_card.gd; this system adds it to the HUD and answers its buttons.
##
## For others: current() gives the step on show, explainer() the open explanation, show_me() does what the
## button does. Saved: explanations seen, whether the card is folded, how long optional steps were offered.

const Card := preload("res://src/ui/coach_card.gd")
const Facts := preload("res://src/systems/coach/facts.gd")
const Planner := preload("res://src/systems/coach/planner.gd")
const Guide := preload("res://src/systems/coach/guide.gd")
const Urgent := preload("res://src/systems/coach/urgent.gd")
const Cables := preload("res://src/systems/coach/cables.gd")
const Explainers := preload("res://src/systems/coach/explainers.gd")
const Pointer := preload("res://src/systems/coach/pointer.gd")
const Sides := preload("res://src/ui/sides.gd")
const Marks := preload("res://src/systems/production/marks.gd")

const NONE := Vector2i(-1, -1)
const EVERY := 0.7
const POINT_TIME := 8.0
## An explanation nobody taps away leaves after this long, and the next one waits a little.
const EXPLAIN_TIME := 40.0
const EXPLAIN_GAP := 12.0
## A problem stays on the card at least this long, unless one of the GRAVE ones comes up, the worst first.
const HOLD := 20.0
const GRAVE := ["all_dead", "collapsed", "no_water", "no_food"]
## Seconds before the card goes back to what there was to wait for just before.
const SETTLE := 20.0
## Problems that come and go within moments. They are held even when they have just passed.
const FLICKERS := ["unpowered", "low_water", "low_food", "low_mood", "no_water", "no_food"]

var collapsed: bool = false
## Explanations shown so far: id -> true.
var seen: Dictionary = {}
var card: Card = null

var _facts := Facts.new()
var _planner := Planner.new(_facts)
var _cables := Cables.new(_facts, _planner)
var _guide := Guide.new(_facts, _planner, _cables)
var _urgent := Urgent.new(_facts, _planner, _cables)
var _pointer := Pointer.new()
var _step: Dictionary = {}
var _explain: Dictionary = {}
var _explain_left: float = 0.0
var _explain_wait: float = 3.0
## Urgent id -> [Sim.time first shown, Sim.time from which it may show again].
var _patience: Dictionary = {}
## The problem on the card, kept for HOLD seconds so the title does not flip: {step, since}.
var _held: Dictionary = {}
## What there is to wait for on the card: {step, since, before = the title it had until then}.
var _waits: Dictionary = {}
var _since: float = 0.0
var _last_time: float = 0.0
var _nobody: bool = false
## The tool that was in hand last time, to notice a new one.
var _tool: Object = null


func _ready() -> void:
	_facts.connect_world()
	World.world_reset.connect(_soon)
	World.unlocks_changed.connect(_soon)
	World.building_added.connect(func(_b: Building) -> void: _soon())
	World.building_removed.connect(func(_b: Building) -> void: _soon())
	World.building_moved.connect(func(_b: Building) -> void: _planner.moved())
	World.world_loaded.connect(_soon)
	var explore := Sim.sys("explore")
	if explore != null and explore.has_signal("deposits_found"):
		explore.connect("deposits_found", func(_item: String, _cells: Array) -> void: _facts.forget_spots())
	_listen.call_deferred()


## Moments that pass before anybody could look: a meteor, a voice on the radio.
func _listen() -> void:
	var weather := Sim.sys("weather")
	if weather != null and weather.has_signal("meteor_fell"):
		weather.connect("meteor_fell", func(_cell: Vector2i, _item: String) -> void: _guide.did["meteor"] = true)
	var events := Sim.sys("events")
	if events != null and events.has_signal("logged"):
		events.connect("logged", func(line: Dictionary) -> void:
			if line["kind"] == "radio":
				_guide.did["radio"] = true)


func new_game() -> void:
	seen.clear()
	_guide.shown.clear()
	_guide.did.clear()
	_forget()


func _forget() -> void:
	_planner.short.clear()
	_planner._waited.clear()
	_planner._ways.clear()
	_planner._routes.clear()
	_patience.clear()
	_held = {}
	_waits = {}
	_step = {}
	_explain = {}
	_explain_wait = 3.0
	_last_time = Sim.time
	_nobody = false
	_pointer.stop()
	_soon()


func _soon() -> void:
	_since = EVERY


# ---------------------------------------------------------------- deciding

## The step on show: { id, title, text, hint, target_cell, sheet, urgent, ... }, see planner.gd make().
## Worked out afresh, so it is right at any moment.
func current() -> Dictionary:
	_facts.refresh()
	_watch()
	_planner.claims.clear()
	var step := _guide.next()
	_planner.claims.clear()
	if step.is_empty():
		step = Planner.make("none", "Look around", "Drag to move the map and tap anything to learn what it does.", {"act": false})
	step = _settle(_hold(_urgent.list(step), step))
	step["tower"] = _guide.tower_line(step)
	_count_time(step)
	_step = _with_tool(step)
	return _step


## The open explanation {id, title, text}, or {}.
func explainer() -> Dictionary:
	return _explain


## The worst problem of the list or the ordinary step. A problem that is on show keeps its place for a while.
func _hold(list: Array, step: Dictionary) -> Dictionary:
	var top := {}
	var same := {}
	var held: String = _held["step"]["id"] if not _held.is_empty() else ""
	for u in list:
		if u["id"] == held:
			same = u
	var fresh: bool = held != "" and Sim.time >= float(_held["since"]) and Sim.time - float(_held["since"]) < HOLD
	for u in list:
		if fresh and u["id"] == held or _may_show(u["id"]):
			top = u
			break
	if fresh and top.get("id", "") != held and not _graver(top.get("id", ""), held):
		if not same.is_empty():
			top = same
		elif FLICKERS.has(held) and not _outdated(_held["step"]):
			top = _held["step"]
	if top.is_empty():
		_held = {}
		return step
	if top["id"] == held:
		if fresh:
			top["title"] = _held["step"]["title"]
		_held["step"] = top.duplicate()
	else:
		_held = {"step": top.duplicate(), "since": Sim.time}
	return top


## Two things to wait for at once take turns while parts trickle in: the card does not go straight back to the first.
func _settle(step: Dictionary) -> Dictionary:
	if step["act"] or step["urgent"]:
		_waits = {}
		return step
	if _waits.is_empty() or Sim.time < float(_waits["since"]):
		_waits = {"step": step.duplicate(), "since": Sim.time, "before": ""}
	elif step["title"] == _waits["step"]["title"]:
		_waits["step"] = step.duplicate()
	elif step["title"] == _waits["before"] and Sim.time - float(_waits["since"]) < SETTLE:
		return _waits["step"].duplicate()
	else:
		_waits = {"step": step.duplicate(), "since": Sim.time, "before": _waits["step"]["title"]}
	return step


## It asked for a piece on a spot that is taken by now, most likely by that piece.
static func _outdated(step: Dictionary) -> bool:
	return step["def_id"] != "" and step["target_cell"] != NONE and not World.can_place(step["def_id"], step["target_cell"])["ok"]


static func _graver(id: String, than: String) -> bool:
	return GRAVE.has(id) and (not GRAVE.has(than) or GRAVE.find(id) < GRAVE.find(than))


## Mild problems step aside after a while.
func _may_show(id: String) -> bool:
	if not Urgent.PATIENCE.has(id):
		return true
	var limit: Array = Urgent.PATIENCE[id]
	var p: Array = _patience.get(id, [])
	if p.is_empty() or Sim.time >= float(p[1]) or Sim.time < float(p[0]):
		_patience[id] = [Sim.time, Sim.time + float(limit[0]) + float(limit[1])]
		return true
	return Sim.time - float(p[0]) < float(limit[0])


func _count_time(step: Dictionary) -> void:
	var passed := maxf(0.0, Sim.time - _last_time)
	_last_time = Sim.time
	if step["cap"] > 0.0 and step["id"] == _step.get("id", ""):
		_guide.shown[step["id"]] = float(_guide.shown.get(step["id"], 0.0)) + passed


## Things that happen and pass: a scan, a relief ship.
func _watch() -> void:
	var explore := Sim.sys("explore")
	if explore != null and explore.get("pings") is Array and not explore.pings.is_empty():
		_guide.did["scan"] = true
	var people := Facts.crew_list()
	if not people.is_empty():
		var alive := Facts.living()
		if _nobody and alive > 0:
			_guide.did["relief"] = true
		_nobody = alive == 0


## With the right piece in hand, the step says how to place it.
func _with_tool(step: Dictionary) -> Dictionary:
	var tool: Object = _hud().tool if _hud() != null else null
	step["in_hand"] = tool != null and step["def_id"] != "" and tool.def_id == step["def_id"]
	if not step["in_hand"]:
		if tool != null and not tool.placed.is_empty() and step["id"].begins_with("build:"):
			step["title"] = "Placed. Tap Cancel when you are done"
		return step
	step["sheet"] = ""
	step["act"] = true
	if tool.mode == "route":
		var ends: Array = step["ends"]
		if tool.is_cable() and tool.to == NONE:
			var i := 0 if tool.from == NONE else 1
			step["text"] = ("Tap the %s where the arrow points. The cable starts there." if i == 0 else "Now tap the %s where the arrow points. The cable ends there.") % _name_at(ends, i)
			step["target_cell"] = NONE if ends.is_empty() else ends[i]
		elif tool.from == NONE:
			step["text"] = "Tap the %s where the arrow points. The line starts at its orange side, where goods come out." % _name_at(ends, 0)
			step["target_cell"] = NONE if ends.is_empty() else ends[0]
		elif tool.to == NONE:
			step["text"] = "Now tap the %s where the arrow points. The line ends at its blue side, where goods go in." % _name_at(ends, 1)
			step["target_cell"] = NONE if ends.is_empty() else ends[1]
		else:
			step["text"] = "Tap Confirm to place the line, or tap another end."
			step["target_cell"] = NONE
	elif not tool.swaps.is_empty() and step["target_cell"] == tool.cell:
		step["text"] = "The outline takes the place of the marked piece. Tap Confirm."
	elif step["target_cell"] != NONE:
		step["text"] = "Drag the outline to the marked spot. When it is green, tap Confirm."
	else:
		step["text"] = "Drag the outline to where you want it. When it is green, tap Confirm."
	if tool.mode == "piece" and tool.def.get("class", "") == "machine" and not tool.def["ports"].is_empty():
		step["text"] += " " + Sides.LEGEND
	return step


static func _name_at(ends: Array, i: int) -> String:
	var b := World.object_at(ends[i]) if ends.size() > i else null
	if b == null and ends.size() > i:
		b = World.buried_at(ends[i])
	return Planner.Words.thing(b.def_id) if b != null else "place"


# ---------------------------------------------------------------- explanations

func _explain_next(delta: float) -> void:
	if not _explain.is_empty():
		if card != null and card.explaining():
			_explain_left -= delta
			if _explain_left <= 0.0:
				dismiss()
		return
	_explain_wait -= delta
	if _explain_wait > 0.0:
		return
	_explain_wait = 1.0
	var due := Explainers.due(_facts, seen, _guide.did)
	if not due.is_empty():
		_explain = due[0]
		_explain_left = EXPLAIN_TIME


## Puts the open explanation away for good.
func dismiss() -> void:
	if _explain.is_empty():
		return
	for id in _explain.get("ids", [_explain["id"]]):
		seen[id] = true
	_explain = {}
	_explain_wait = EXPLAIN_GAP
	_refresh_card()


# ---------------------------------------------------------------- on the screen

func _hud() -> Control:
	var main := Sim.main
	return main.get("hud") if main != null else null


func _process(delta: float) -> void:
	var hud := _hud()
	if hud == null or not hud.is_inside_tree():
		return
	if Sim.sys("coach") != self:
		# Some tests run without systems; leave the screen alone then.
		if card != null:
			card.leave()
		return
	if card == null:
		card = Card.new(self, hud)
		hud.alerts.get_parent().add_child(card)
		# Below the panels, so an open one is never covered.
		hud.alerts.get_parent().move_child(card, 0)
	if hud.tool != _tool:
		_since = EVERY
	_since += delta
	if _since >= EVERY:
		_since = 0.0
		current()
		_new_tool(hud)
		_point_with_tool(hud)
		_refresh_card()
	_explain_next(delta)
	_pointer.run(delta)


func _refresh_card() -> void:
	if card != null:
		card.show_step(_step, _explain)


func fold(on: bool) -> void:
	collapsed = on
	_refresh_card()


## A new tool for the piece the coach asked for starts with its outline on the suggested spot.
func _new_tool(hud: Control) -> void:
	if hud.tool == _tool:
		return
	_tool = hud.tool
	if not _step.get("in_hand", false) or _step["target_cell"] == NONE:
		return
	var at := Vector2(_step["target_cell"])
	if hud.tool.mode == "piece":
		at = Iso.centre(_step["target_cell"], Defs.buildings[hud.tool.def_id]["size"], 0)
		hud.tool_move(at)
	hud.go_to(at)


func _point_with_tool(hud: Control) -> void:
	var marked := _marks(hud)
	if (_step.get("in_hand", false) or marked) and _step["target_cell"] != NONE:
		var b := World.object_at(_step["target_cell"]) if marked else null
		var up := Marks.top_of(b, hud.view.rot) if b != null and b.def["height"] == "tall" else 0.0
		_pointer.point(hud.view, _middle_of_target(), up, 2.0)
	elif hud.tool == null and _pointer.by_tool:
		_pointer.stop()
	_pointer.by_tool = _step.get("in_hand", false) or marked


## The first lessons mark their place on the map for as long as they can be read.
func _marks(hud: Control) -> bool:
	return _step.get("mark", false) and hud.tool == null and hud.open_panel() == null and hud.sheet == null \
		and not hud.dialog.visible and not collapsed and (card == null or not card.explaining_now())


func _middle_of_target() -> Vector2:
	var id: String = _step["def_id"]
	if id != "" and _step["ends"].is_empty() and Defs.buildings.has(id):
		return Iso.centre(_step["target_cell"], Defs.buildings[id]["size"], 0)
	return Vector2(_step["target_cell"])


## What the "Show me" button does: opens the right panel, or moves the camera to the place and marks it.
func show_me() -> void:
	var hud := _hud()
	if hud == null or _step.is_empty():
		return
	if _step.get("lift", false) and World.buildings.has(_step["building"]) and hud.tool == null:
		# The outline is there already: it only has to be confirmed.
		hud.start_move(World.buildings[_step["building"]])
		if hud.tool != null:
			hud.tool.facing = 0
			hud.tool_move(_middle_of_target())
			hud.go_to(_middle_of_target())
		return
	if _step["sheet"] == "build" and hud.tool == null and Defs.buildings.has(_step["def_id"]) and World.is_unlocked(_step["def_id"]):
		hud.show_piece(_step["def_id"])
		return
	if _step["sheet"] != "" and hud.tool == null:
		hud.open_sheet(_step["sheet"])
		match _step["sheet"]:
			"crew":
				if _step["id"].ends_with("_water") or _step["id"].ends_with("_food"):
					hud.sheet.show_supplies(_step["id"].ends_with("_water"))
			"goals":
				if _step["elevator"]:
					hud.sheet.show_elevator(true)
				elif _step["tier"] >= 0:
					hud.sheet.show_tier(_step["tier"])
		return
	if _step["target_cell"] == NONE:
		return
	var at := _middle_of_target()
	var up := 0.0
	var b := World.object_at(_step["target_cell"])
	if b != null:
		at = b.centre()
		up = Marks.top_of(b, hud.view.rot) if b.def["height"] == "tall" else 0.0
	if World.buildings.has(_step["building"]) and hud.tool == null:
		hud.select_building(World.buildings[_step["building"]])
		if _step["id"].begins_with("recipe:") or _step["id"] == "no_recipe":
			hud.card.show_recipes()
	hud.go_to(at)
	_pointer.point(hud.view, at, up, POINT_TIME)


func can_show() -> bool:
	var hud := _hud()
	return not _step.is_empty() and hud != null and (_step["target_cell"] != NONE or (_step["sheet"] != "" and hud.tool == null))


func _exit_tree() -> void:
	_pointer.stop()


# ---------------------------------------------------------------- saving

func save_state() -> Dictionary:
	return {"seen": seen.keys(), "collapsed": collapsed, "did": _guide.did.keys(), "shown": _guide.shown.duplicate()}


func load_state(d: Dictionary) -> void:
	seen.clear()
	_guide.did.clear()
	_guide.shown.clear()
	for id in d.get("seen", []):
		seen[id] = true
	for id in d.get("did", []):
		_guide.did[id] = true
	for id in d.get("shown", {}):
		_guide.shown[id] = float(d["shown"][id])
	collapsed = bool(d.get("collapsed", false))
	_forget()
