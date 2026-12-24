extends Node
## System "events": things that happen while the player builds. Definitions and texts are in
## src/data/stories.gd, conditions in events/checks.gd and what choices do in events/effects.gd.
##
## CARDS: every GAP_MIN to GAP_MAX seconds one event whose conditions hold is picked and waits in `current`
## for choose(). Nothing happens in the first QUIET seconds, and nothing that can ruin a colony. When nobody
## answers for PATIENCE seconds, or there is no interface, the first choice that is possible is taken: it never
## costs anything. The clock stands still while something else covers the card and its badge.
##
## RADIO: the station answers every section_built and shipment_sent, and chats now and then. Messages wait in
## `radio` until the banner has shown them.
##
## For others: log(text, kind) adds a line to the log everybody can read, trigger(id) starts an event,
## say_radio(who, text) sends a message, work_factor() is how fast everyone works just now,
## `mood_boosts` is the shared list kept by the finds system. Saved: everything but the radio queue.

const Stories := preload("res://src/data/stories.gd")
const Checks := preload("res://src/systems/events/checks.gd")
const Effects := preload("res://src/systems/events/effects.gd")
const Troubles := preload("res://src/systems/events/troubles.gd")
const Drops := preload("res://src/systems/events/drops.gd")
const Painter := preload("res://src/systems/events/painter.gd")
const Progress := preload("res://src/systems/progress.gd")
const Layer := preload("res://src/ui/story/layer.gd")

signal event_started(event: Dictionary)
signal event_resolved(id: String, choice: int)
signal logged(line: Dictionary)

const QUIET := 480.0
const GAP_MIN := 240.0
const GAP_MAX := 360.0
const PATIENCE := 150.0
const CHAT_MIN := 200.0
const CHAT_MAX := 340.0
const LOG_LINES := 200
const RADIO_WAITING := 6
## Ticks between looks at what could happen.
const LOOK_EVERY := 10

## The event on show, or {}: {id, names: {a, b, d, m}, building, born, waited: seconds it could be answered}.
var current: Dictionary = {}
## Orbit waiting for a delivery, or {}: {item, n, until, reward}.
var request: Dictionary = {}
## [{t: float (Sim.time), kind: String, text: String}], oldest first.
var lines: Array = []
## [{who, text}] still to be shown.
var radio: Array = []
## Event id -> Sim.time it last started.
var history: Dictionary = {}
## Event id -> Sim.time before which it does not come back.
var not_before: Dictionary = {}
## [{factor: float, until: float}]
var work_boosts: Array = []
## {cell: "x,y", until: float}: a belt that squeaks, or {}.
var squeak: Dictionary = {}
var mood_boosts: Array:
	get:
		var finds := Sim.sys("finds")
		return finds.mood_boosts if finds != null else []

var drops := Drops.new(self)
var troubles := Troubles.new(self)
var _effects := Effects.new(self)
var _painter := Painter.new(self)
var _defs: Dictionary = {}
var _order: Array = []
var _chat: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _next: float = QUIET
var _next_chat: float = QUIET
var _last: float = -1e9
var _ready_said: bool = false


func _init() -> void:
	for e in Stories.events():
		_defs[e["id"]] = e
		_order.append(e["id"])


func _ready() -> void:
	World.world_reset.connect(_clear)
	_clear()
	_listen.call_deferred()


func _listen() -> void:
	var to := {
		"progress": {"milestone_bought": _on_milestone, "section_built": _on_section, "shipment_sent": _on_shipment, "game_won": _on_won},
		"crew": {"astronaut_died": _on_died, "astronaut_arrived": _on_arrived},
		"finds": {"site_done": _on_site},
		"weather": {"storm_ended": _on_storm_over, "meteor_fell": _on_meteor},
	}
	for sys_name in to:
		var s := Sim.sys(sys_name)
		for sig in to[sys_name]:
			if s != null and s.has_signal(sig):
				s.connect(sig, to[sys_name][sig])


func _clear() -> void:
	current = {}
	request = {}
	lines.clear()
	radio.clear()
	history.clear()
	not_before.clear()
	work_boosts.clear()
	squeak = {}
	drops.list.clear()
	troubles.list.clear()
	_rng.seed = hash([World.seed_value, "events"])
	_next = QUIET + _rng.randf_range(0.0, 60.0)
	_next_chat = QUIET + _rng.randf_range(60.0, 180.0)
	_last = -1e9
	_ready_said = false


func new_game() -> void:
	_clear()
	self.log("We landed. Everyone is well.", "crew")


# ---------------------------------------------------------------- the clock

func tick(dt: float) -> void:
	drops.tick(dt)
	if not troubles.list.is_empty():
		troubles.tick(dt)
	if World.tick % LOOK_EVERY != 0:
		return
	work_boosts = work_boosts.filter(func(w: Dictionary) -> bool: return Sim.time < float(w["until"]))
	if not squeak.is_empty() and Sim.time > float(squeak["until"]):
		squeak = {}
	_watch_request()
	if not current.is_empty():
		if not _out_of_reach():
			current["waited"] = float(current.get("waited", 0.0)) + Sim.TICK * LOOK_EVERY
		if float(current.get("waited", 0.0)) >= PATIENCE or _nobody_there():
			choose(_first_possible())
	elif Sim.time >= _next and not _show_on():
		_start_something()
	if Sim.time >= _next_chat:
		_chatter()


func _nobody_there() -> bool:
	return Sim.main == null or Sim.main.get("hud") == null


## A panel or a show is in the way, so the player can neither read nor answer.
func _out_of_reach() -> bool:
	if _nobody_there():
		return false
	var layer := Layer.ensure()
	return layer != null and not layer.can_answer()


func _show_on() -> bool:
	var fx := Sim.sys("fx")
	return fx != null and fx.has_method("busy") and fx.busy()


func _start_something() -> void:
	var best := _pick(true)
	if best == "":
		best = _pick(false)
	if best == "":
		# Nothing fits now; look again in a while.
		_next = Sim.time + 20.0
		return
	trigger(best)


func _pick(first: bool) -> String:
	var fit: Array = []
	var total := 0.0
	for id in _order:
		var e: Dictionary = _defs[id]
		if e.get("first", false) == first and can_happen(id):
			var w := float(e.get("weight", 1.0))
			fit.append([id, w])
			total += w
	var roll_at := _rng.randf() * total
	for f in fit:
		roll_at -= f[1]
		if roll_at <= 0.0:
			return f[0]
	return "" if fit.is_empty() else fit[-1][0]


## Whether an event could come up now, leaving aside how long ago the last one was.
func can_happen(id: String) -> bool:
	var e: Dictionary = _defs[id]
	if Sim.time < float(not_before.get(id, 0.0)):
		return false
	if history.has(id) and (not e.has("again") or Sim.time - float(history[id]) < float(e["again"])) and not not_before.has(id):
		return false
	if not request.is_empty() and id.begins_with("r_"):
		return false
	return Checks.ok(e["when"])


## A whole number from this system's own dice, so other systems stay as they were.
func roll() -> int:
	return _rng.randi() & 0xffff


# ---------------------------------------------------------------- cards

func ids() -> Array:
	return _order


func definition(id: String) -> Dictionary:
	return _defs.get(id, {})


## Shows an event now. Returns false when another one is open.
func trigger(id: String) -> bool:
	if not current.is_empty() or not _defs.has(id):
		return false
	var e: Dictionary = _defs[id]
	not_before.erase(id)
	history[id] = Sim.time
	_last = Sim.time
	_next = Sim.time + _rng.randf_range(GAP_MIN, GAP_MAX)
	current = {"id": id, "names": _names(), "building": 0, "born": Sim.time, "waited": 0.0}
	_effects.run(e.get("start", []), current)
	_sound("event")
	event_started.emit(current)
	return true


func _names() -> Dictionary:
	var people := Checks.living()
	var out := {"a": "someone", "b": "someone else", "m": "machine", "d": "a friend"}
	if not people.is_empty():
		var i := _rng.randi() % people.size()
		out["a"] = people[i].name
		if people.size() > 1:
			out["b"] = people[(i + 1 + _rng.randi() % (people.size() - 1)) % people.size()].name
	var lost := Checks.lost()
	if not lost.is_empty():
		out["d"] = lost[-1].name
	return out


## The open event ready to be shown: {id, title, text, choices: [{label, note, ok, reason}]}, or {}.
func card() -> Dictionary:
	if current.is_empty():
		return {}
	var e: Dictionary = _defs[current["id"]]
	var out := {"id": e["id"], "title": _say(e["title"]), "text": _say(e["text"]), "choices": []}
	for i in e["choices"].size():
		var c: Dictionary = e["choices"][i]
		var can := can_choose(i)
		out["choices"].append({"label": _say(c["label"]), "note": _say(c["note"]), "ok": can["ok"], "reason": can["reason"]})
	return out


func _say(text: String) -> String:
	return text.format(current["names"])


## {ok: bool, reason: String}
func can_choose(i: int) -> Dictionary:
	if current.is_empty() or i < 0 or i >= _defs[current["id"]]["choices"].size():
		return {"ok": false, "reason": ""}
	var c: Dictionary = _defs[current["id"]]["choices"][i]
	if not World.has_stock(c.get("cost", {})):
		var missing := {}
		for k in c["cost"]:
			if World.stock(k) < int(c["cost"][k]):
				missing[k] = int(c["cost"][k]) - World.stock(k)
		return {"ok": false, "reason": "Still needs %s." % list_items(missing)}
	if c.get("needs", "") == "bed" and not Checks.free_bed():
		return {"ok": false, "reason": "There is no free bed."}
	return {"ok": true, "reason": ""}


func _first_possible() -> int:
	for i in _defs[current["id"]]["choices"].size():
		if can_choose(i)["ok"]:
			return i
	return -1


## Takes a choice of the open event. -1 lets it pass.
func choose(i: int) -> bool:
	if current.is_empty() or (i >= 0 and not can_choose(i)["ok"]):
		return false
	var ctx := current
	var e: Dictionary = _defs[ctx["id"]]
	if i >= 0:
		var c: Dictionary = e["choices"][i]
		World.stock_take(c.get("cost", {}))
		self.log("%s. %s." % [_say(e["title"]), _say(c["label"])], "event")
		if c.has("after"):
			self.log(_say(c["after"]), "event")
		current = {}
		_effects.run(c["do"], ctx)
	current = {}
	event_resolved.emit(ctx["id"], i)
	return true


# ---------------------------------------------------------------- requests from orbit

func open_request(item: String, n: int, seconds: float, reward: Array) -> void:
	request = {"item": item, "n": n, "until": Sim.time + seconds, "reward": reward}
	_ready_said = false


func can_send_request() -> bool:
	return not request.is_empty() and World.stock(request["item"]) >= int(request["n"])


## Hands the goods over. Returns false when there are not enough.
func send_request() -> bool:
	if not can_send_request():
		return false
	var r := request
	World.stock_take({r["item"]: int(r["n"])})
	request = {}
	self.log("We sent %s to Lantern station." % list_items({r["item"]: int(r["n"])}), "good")
	_effects.run(r["reward"], {"id": "", "names": _names(), "building": 0})
	_send(Stories.RADIO["request_done"])
	return true


func _watch_request() -> void:
	if request.is_empty():
		return
	if Sim.time >= float(request["until"]):
		var what := list_items({request["item"]: int(request["n"])})
		request = {}
		self.log("The capsule left without %s. They understand." % what, "info")
		World.say("info", "The time for %s has passed. Orbit says thank you for trying." % what)
	elif can_send_request() and _nobody_there():
		send_request()
	elif can_send_request() != _ready_said:
		_ready_said = not _ready_said
		if _ready_said:
			World.say("good", "What orbit asked for is ready to send.")


# ---------------------------------------------------------------- radio

func say_radio(who: String, text: String) -> void:
	radio.append({"who": who, "text": text})
	while radio.size() > RADIO_WAITING:
		radio.pop_front()
	self.log("%s: %s" % [who.get_slice(",", 0), text], "radio")
	_sound("radio")


func _send(pages: Array) -> void:
	for p in pages:
		say_radio(p[0], p[1])


func _chatter() -> void:
	_next_chat = Sim.time + _rng.randf_range(CHAT_MIN, CHAT_MAX)
	var fit: Array = []
	for c in Stories.CHATTER:
		if not history.has(c["id"]) and Checks.ok(c["when"]):
			fit.append(c)
	if not fit.is_empty():
		var c: Dictionary = fit[_rng.randi() % fit.size()]
		history[c["id"]] = Sim.time
		_send(c["say"])


func _answer(key: String) -> void:
	if Stories.RADIO.has(key):
		_send(Stories.RADIO[key])
		# Leave the moment some room.
		_next_chat = maxf(_next_chat, Sim.time + CHAT_MIN * 0.5)


func _on_section(i: int) -> void:
	self.log("Elevator section finished: %s." % _part(i), "tower")
	_answer("section:%d" % i)


func _on_shipment(i: int) -> void:
	self.log("Shipment %d went up." % (i + 1), "tower")
	_answer("shipment:%d" % i)


static func _part(i: int) -> String:
	return String(Defs.elevator[i]["name"]).to_lower() if i < Defs.elevator.size() else "the next part"


func _on_won() -> void:
	self.log("The full orchestra is in orbit.", "tower")


# ---------------------------------------------------------------- the log

## Adds a line to the log. kind: "event", "radio", "crew", "tower", "find", "stock", "good" or "info".
func log(text: String, kind: String = "info") -> void:
	var line := {"t": Sim.time, "kind": kind, "text": text}
	lines.append(line)
	if lines.size() > LOG_LINES:
		lines = lines.slice(lines.size() - LOG_LINES)
	logged.emit(line)


func _on_milestone(id: String) -> void:
	self.log("Milestone reached: %s." % Defs.milestones.get(id, {}).get("name", id), "good")


func _on_arrived(a: Object) -> void:
	self.log("%s joined the crew." % a.name, "crew")


func _on_died(a: Object) -> void:
	self.log("%s died. There is a stone where it happened." % a.name, "crew")
	if can_happen("f_death"):
		# The goodbye comes soon, but still not on the heels of another event.
		_next = clampf(_last + GAP_MIN, Sim.time + 10.0, maxf(_next, Sim.time + 10.0))


func _on_site(site: Dictionary) -> void:
	self.log("%s: %s" % [site["title"], site["line"]], "find")


func _on_storm_over() -> void:
	self.log("A dust storm passed.", "info")


func _on_meteor(cell: Vector2i, item: String) -> void:
	if World.is_seen(cell):
		self.log("A meteor fell and left %s." % Defs.item_name(item).to_lower(), "find")
	else:
		self.log("A meteor fell, out in the dark.", "find")


static func list_items(d: Dictionary) -> String:
	return Progress.list_items(d)


# ---------------------------------------------------------------- what others may ask

## How fast everyone works because of what happened lately: 1 is normal.
func work_factor() -> float:
	var f := 1.0
	for w in work_boosts:
		f *= float(w["factor"])
	return clampf(f, 0.6, 1.3)


func describe(b: Building) -> String:
	var t: Dictionary = troubles.list.get(b.id, {})
	if t.is_empty():
		return ""
	var what := "Jammed." if float(t["speed"]) <= 0.0 else "Running at half speed for now."
	return what + (" %s is coming to help." % t["who"] if t["who"] != "" else "")


func actions(b: Building) -> Array:
	var t: Dictionary = troubles.list.get(b.id, {})
	return [{"id": "event_fix", "label": "Send someone to fix it"}] if not t.is_empty() and t["who"] == "" else []


func do_action(b: Building, id: String) -> void:
	if id == "event_fix":
		troubles.send(b.id, "someone")


func _sound(what: String) -> void:
	var audio := Sim.sys("audio")
	if audio != null and audio.has_method("sfx"):
		audio.sfx(what)


func collect_draw(view: WorldView, out: Array) -> void:
	_painter.collect(view, out)


func _process(_delta: float) -> void:
	Layer.ensure()


# ---------------------------------------------------------------- saving

func save_state() -> Dictionary:
	return {"current": current.duplicate(true), "request": request.duplicate(true), "lines": lines.duplicate(true), "history": history.duplicate(),
		"not_before": not_before.duplicate(), "work": work_boosts.duplicate(true), "squeak": squeak.duplicate(), "drops": drops.save(),
		"troubles": troubles.save(), "rng": str(_rng.state), "next": _next, "next_chat": _next_chat, "last": _last}


func load_state(d: Dictionary) -> void:
	_clear()
	current = d.get("current", {})
	if not current.is_empty():
		current["building"] = int(current["building"])
		if not _defs.has(current["id"]):
			current = {}
	request = d.get("request", {})
	if not request.is_empty():
		request["n"] = int(request["n"])
	lines = d.get("lines", [])
	history = d.get("history", {})
	not_before = d.get("not_before", {})
	work_boosts = d.get("work", [])
	squeak = d.get("squeak", {})
	drops.restore(d.get("drops", []))
	troubles.restore(d.get("troubles", []))
	_rng.state = int(d["rng"])
	_next = float(d["next"])
	_next_chat = float(d["next_chat"])
	_last = float(d["last"])
