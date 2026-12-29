extends Node
## System "machines": miners (class "miner") and recipe machines (class "machine").
##
## State kept in Building.data:
##   item, cell   miners: what is being dug and the deposit cell it comes from ("" when there is none)
##   prog         miners: fraction of the next item; machines: seconds of work done in this cycle
##   busy         machines: a cycle is running and its inputs have been consumed
##   idle         seconds since work last stopped, counted up to IDLE_SHOW
##   working      the visible state; World.building_changed is emitted when it flips
##   helped       seconds it still runs faster because the player tapped it, see production/help.gd
##   share, seen  part of the last minute it worked (0..1), and how many seconds of it have been watched
##
## Unpowered buildings (b.powered == false) run at LOW_POWER speed; the power system sets that flag.

const Words := preload("res://src/systems/production/words.gd")
const Marks := preload("res://src/systems/production/marks.gd")
const Help := preload("res://src/systems/production/help.gd")

## A cycle has just put `n` of `item` into the outputs of `b`. Do nothing heavy here and change nothing.
signal made(b: Building, item: String, n: int)
## A cycle has just taken `n` of `item` out of the inputs of `b`, and a miner has just dug `n` of `item`.
signal used(b: Building, item: String, n: int)
signal dug(b: Building, item: String, n: int)

enum State { WORKING, NO_RECIPE, STARVED, BLOCKED, NO_DEPOSIT }

const LOW_POWER := 0.3
const QUALITY_MULT := [0.5, 1.0, 2.0]
const QUALITY_WORD := ["poor", "normal", "rich"]
## A machine starts no new cycle once this many cycles of output are waiting.
const OUTPUT_CYCLES := 3
## A pause shorter than this many seconds is not shown, so a machine fed one item at a time does not flicker.
const IDLE_SHOW := 1.0
## Seconds the share of working time looks back.
const LOOK_BACK := 60.0
## Seconds watched before the share says anything.
const SHARE_AFTER := 10.0
const EPS := 1e-6

var _list: Array[Building] = []
var _known: Dictionary = {}
## Set after a reset or load: the list is rebuilt from the world the next time it is needed.
var _stale := true


func _ready() -> void:
	World.building_changed.connect(_on_changed)
	World.building_removed.connect(_on_removed)
	World.building_moved.connect(_on_moved)
	World.world_reset.connect(func() -> void: _stale = true)


func _on_changed(b: Building) -> void:
	if not _stale and b.built and not _known.has(b.id):
		_adopt(b)


func _on_removed(b: Building) -> void:
	if _known.erase(b.id):
		_list.erase(b)


## A turned miner keeps its deposit unless it no longer stands on that cell.
func _on_moved(b: Building) -> void:
	if b.built and b.cls() == "miner" and b.data.has("cell") and not b.cells().has(World.unpack(b.data["cell"])):
		_find_deposit(b)


func _refresh() -> void:
	_stale = false
	_list.clear()
	_known.clear()
	for id in World.buildings:
		if World.buildings[id].built:
			_adopt(World.buildings[id])


func _adopt(b: Building) -> void:
	var c := b.cls()
	if c != "miner" and c != "machine":
		return
	_known[b.id] = true
	_list.append(b)
	if c == "miner":
		if b.data.get("item", "") == "":
			_find_deposit(b)
		return
	if b.recipe != "" and not Defs.recipes.has(b.recipe):
		b.recipe = ""
		b.data.erase("busy")
	if b.recipe == "":
		var can := recipes_for(b)
		if can.size() == 1:
			b.recipe = can[0]


func _find_deposit(b: Building) -> void:
	var wanted: Array = b.def.get("needs_deposit", [])
	for c in b.cells():
		var d: Dictionary = World.deposits.get(c, {})
		if not d.is_empty() and d.get("found", false) and wanted.has(d["item"]):
			b.data["item"] = d["item"]
			b.data["cell"] = World.pack(c)
			return
	b.data["item"] = ""


# ---------------------------------------------------------------- running

func tick(dt: float) -> void:
	if _stale:
		_refresh()
	for b in _list:
		var active := _run_miner(b, dt) if b.cls() == "miner" else _run_machine(b, dt)
		Help.pass_time(b, dt)
		_show(b, active, dt)


## Updates the visible working/idle state.
func _show(b: Building, active: bool, dt: float) -> void:
	var seen := minf(float(b.data.get("seen", 0.0)) + dt, LOOK_BACK)
	var share: float = b.data.get("share", 0.0)
	b.data["seen"] = seen
	b.data["share"] = share + ((1.0 if active else 0.0) - share) * dt / seen
	var shown: bool = b.data.get("working", false)
	if active:
		b.data["idle"] = 0.0
		if not shown:
			b.data["working"] = true
			World.building_changed.emit(b)
		return
	var idle: float = b.data.get("idle", 0.0)
	if idle < IDLE_SHOW:
		idle += dt
		b.data["idle"] = idle
	if shown and idle >= IDLE_SHOW - EPS:
		b.data["working"] = false
		World.building_changed.emit(b)


func _run_miner(b: Building, dt: float) -> bool:
	var item: String = b.data.get("item", "")
	if item == "":
		return false
	var room := _miner_capacity(b) - int(b.outbuf.get(item, 0))
	if room <= 0:
		return false
	var prog: float = float(b.data.get("prog", 0.0)) + miner_rate(b) * Help.factor(b) * dt
	var n := mini(int(prog + EPS), room)
	if n > 0:
		b.outbuf[item] = int(b.outbuf.get(item, 0)) + n
		dug.emit(b, item, n)
		prog = 0.0 if n == room else maxf(0.0, prog - n)
	b.data["prog"] = prog
	return true


func _run_machine(b: Building, dt: float) -> bool:
	if b.recipe == "":
		return false
	var r: Dictionary = Defs.recipes[b.recipe]
	if not b.data.get("busy", false):
		if not _start(b, r):
			return false
		b.data["prog"] = 0.0
	var prog: float = float(b.data["prog"]) + dt * speed_of(b) * Help.factor(b)
	var time := maxf(0.05, float(r["time"]))
	while prog >= time - EPS:
		for k in r["out"]:
			b.outbuf[k] = int(b.outbuf.get(k, 0)) + int(r["out"][k])
			made.emit(b, k, int(r["out"][k]))
		prog = maxf(0.0, prog - time)
		if not _start(b, r):
			b.data["busy"] = false
			prog = 0.0
			break
	b.data["prog"] = prog
	return true


## Consumes the inputs of one cycle if they are all there and the outputs have room.
func _start(b: Building, r: Dictionary) -> bool:
	if not _has_room(b, r) or not _has_inputs(b, r):
		return false
	for k in r["in"]:
		var left := int(b.inbuf[k]) - int(r["in"][k])
		if left > 0:
			b.inbuf[k] = left
		else:
			b.inbuf.erase(k)
		used.emit(b, k, int(r["in"][k]))
	b.data["busy"] = true
	return true


func _has_inputs(b: Building, r: Dictionary) -> bool:
	for k in r["in"]:
		if int(b.inbuf.get(k, 0)) < int(r["in"][k]):
			return false
	return true


func _has_room(b: Building, r: Dictionary) -> bool:
	for k in r["out"]:
		if int(b.outbuf.get(k, 0)) >= int(r["out"][k]) * OUTPUT_CYCLES:
			return false
	return true


func _miner_capacity(b: Building) -> int:
	return int(b.def.get("capacity", 10))


func _quality(b: Building) -> Dictionary:
	return World.deposits.get(World.unpack(b.data["cell"]), {}) if b.data.has("cell") else {}


## Items per second a miner digs right now, ignoring a full buffer.
func miner_rate(b: Building) -> float:
	var rate := float(b.def["params"].get("rate", 0.5)) * (1.0 if b.powered else LOW_POWER)
	if not b.def["params"].get("per_cell", false):
		return rate * _richness(_quality(b))
	var sum := 0.0
	for d in _cells_dug(b):
		sum += _richness(d)
	return rate * sum


static func _richness(deposit: Dictionary) -> float:
	return QUALITY_MULT[clampi(int(deposit.get("quality", 1)), 0, 2)]


## The deposit cells of the dug item under a large miner. With params.per_cell each of them adds to its speed.
func _cells_dug(b: Building) -> Array:
	var item: String = b.data.get("item", "")
	return b.cells().map(func(c: Vector2i) -> Dictionary: return World.deposits.get(c, {})).filter(
		func(d: Dictionary) -> bool: return d.get("item", "") == item)


## How fast a machine runs: 1 means a recipe takes exactly its listed time.
func speed_of(b: Building) -> float:
	var s: float = float(b.def["params"].get("speed", 1.0))
	return s if b.powered else s * LOW_POWER


# ---------------------------------------------------------------- a hand from the player

## Whether tapping would do anything: only what is at work can be helped.
func can_help(b: Building) -> bool:
	if not b.built or b.remove_marked or not (b.cls() == "miner" or b.cls() == "machine"):
		return false
	# A machine fed one item at a time rests between two cycles.
	return state_of(b) == State.WORKING or (b.cls() == "machine" and b.data.get("working", false))


## One tap: the building runs faster for a moment. Returns false when there is nothing to help with.
func help(b: Building) -> bool:
	if not can_help(b):
		return false
	Help.add(b)
	return true


# ---------------------------------------------------------------- state

## What a building is doing this moment (a State).
func state_of(b: Building) -> int:
	if b.cls() == "miner":
		var item: String = b.data.get("item", "")
		if item == "":
			return State.NO_DEPOSIT
		return State.BLOCKED if int(b.outbuf.get(item, 0)) >= _miner_capacity(b) else State.WORKING
	if b.recipe == "":
		return State.NO_RECIPE
	if b.data.get("busy", false):
		return State.WORKING
	var r: Dictionary = Defs.recipes[b.recipe]
	if not _has_room(b, r):
		return State.BLOCKED
	return State.WORKING if _has_inputs(b, r) else State.STARVED


## Power the building asks for right now: 0 while it has nothing to do. Read by the power system.
func draw_of(b: Building) -> float:
	if state_of(b) != State.WORKING:
		return 0.0
	return float(b.def.get("power", 0.0))


func _missing(b: Building) -> Array:
	var out: Array = []
	var need: Dictionary = Defs.recipes[b.recipe]["in"]
	for k in need:
		if int(b.inbuf.get(k, 0)) < int(need[k]):
			out.append(k)
	return out


func _main_output(recipe_id: String) -> String:
	var out: Dictionary = Defs.recipes[recipe_id]["out"]
	return "" if out.is_empty() else out.keys()[0]


# ---------------------------------------------------------------- recipes

## Unlocked recipe ids this building can run.
func recipes_for(b: Building) -> Array:
	if b.cls() != "machine":
		return []
	return Defs.recipes_for(b.def.get("machine", "")).filter(func(id: String) -> bool: return World.unlocked_recipes.has(id))


## Chooses what a machine makes. Solids in its buffers, and the inputs of an unfinished cycle, go back
## to colony storage; fluids are lost. Returns false when the machine cannot run the recipe.
func set_recipe(b: Building, recipe_id: String) -> bool:
	if not recipes_for(b).has(recipe_id):
		return false
	if b.recipe == recipe_id:
		return true
	var back: Array = [b.inbuf, b.outbuf]
	if b.data.get("busy", false) and Defs.recipes.has(b.recipe):
		back.append(Defs.recipes[b.recipe]["in"])
	for buf in back:
		for k in buf:
			World.refund(k, int(buf[k]), b.cell)
	b.inbuf = {}
	b.outbuf = {}
	b.data["busy"] = false
	b.data["prog"] = 0.0
	b.data.erase("seen")
	b.data.erase("share")
	b.recipe = recipe_id
	World.building_changed.emit(b)
	return true


# ---------------------------------------------------------------- words for the HUD

func describe(b: Building) -> String:
	if not b.built or not (b.cls() == "miner" or b.cls() == "machine"):
		return ""
	var s := ""
	match state_of(b):
		State.NO_DEPOSIT: s = "No deposit here."
		State.NO_RECIPE: s = "No recipe chosen."
		State.BLOCKED: s = "Output is full."
		State.STARVED: s = "Waiting for %s." % Words.list(_missing(b).map(Words.many))
		State.WORKING: s = _describe_miner(b) if b.cls() == "miner" else _describe_work(b)
	if not b.powered:
		s += "\nLow power: running slowly."
	return s


func _describe_miner(b: Building) -> String:
	var item: String = b.data["item"]
	var verb := "Pumping" if Defs.items.get(item, {}).get("fluid", false) else "Digging"
	var dep := _quality(b)
	var from := ""
	if dep.get("quality_known", false):
		from = " from a %s deposit" % QUALITY_WORD[clampi(int(dep.get("quality", 1)), 0, 2)]
	var out := "%s %s%s." % [verb, Words.many(item), from]
	if b.def["params"].get("per_cell", false):
		out += " %d of its %d cells are on it." % [_cells_dug(b).size(), b.cells().size()]
	return out


func _describe_work(b: Building) -> String:
	var pct := int(100.0 * float(b.data.get("prog", 0.0)) / maxf(0.05, float(Defs.recipes[b.recipe]["time"])) + EPS)
	return "Making %s. %d%% done." % [Words.many(_main_output(b.recipe)), clampi(pct, 0, 99)]


## Output at the current speed, such as "30 per minute". "" when nothing is chosen.
func rate_text(b: Building) -> String:
	var n := per_minute(b)
	return "" if n <= 0.0 else Words.number(n) + " per minute"


## Units a minute at the current speed when nothing holds it up.
func per_minute(b: Building) -> float:
	if b.cls() == "miner" and b.data.get("item", "") != "":
		return miner_rate(b) * 60.0
	if b.cls() == "machine" and b.recipe != "":
		return amount_a_minute(b, b.recipe, "out", _main_output(b.recipe))
	return 0.0


## Units of one input ("in") or output ("out") a minute if the machine ran a recipe without a break.
func amount_a_minute(b: Building, recipe_id: String, io: String, item: String) -> float:
	var r: Dictionary = Defs.recipes[recipe_id]
	return float(r[io].get(item, 0)) * 60.0 * speed_of(b) / maxf(0.05, float(r["time"]))


## What it really made lately: "15 a minute, could be 30. Working 50% of the last minute." "" too early to say.
func work_text(b: Building) -> String:
	var now := per_minute(b)
	if now <= 0.0 or float(b.data.get("seen", 0.0)) < SHARE_AFTER:
		return ""
	var share: float = b.data.get("share", 0.0)
	var could := now if b.powered else now / LOW_POWER
	var real := now * share
	if real >= could * 0.97:
		return "%s a minute. Working all the time." % Words.number(roundf(could))
	return "%s a minute, could be %s. Working %d%% of the last minute." % [Words.number(roundf(real)), Words.number(roundf(could)), roundi(share * 100.0)]


## The state for the card: {text, kind: "good" | "bad" | "wait" | "choose", why, cause: Building or null, sheet, label}.
## `cause` is where the trouble comes from, or `sheet` the panel that shows it, and `label` what a button that goes there
## says. {} for what this system does not run.
func status(b: Building) -> Dictionary:
	if not b.built or not (b.cls() == "miner" or b.cls() == "machine"):
		return {}
	var out := {"text": "Working", "kind": "good", "why": "", "cause": null, "sheet": "", "label": ""}
	match state_of(b):
		State.NO_DEPOSIT:
			out.merge({"text": "No deposit here", "kind": "bad", "why": "It only works on a deposit it can dig."}, true)
		State.NO_RECIPE:
			out.merge({"text": "No recipe chosen", "kind": "choose"}, true)
		State.BLOCKED:
			out.merge({"text": "Stopped: output is full", "kind": "bad"}, true)
			_why_blocked(b, out)
		State.STARVED:
			out.merge({"text": "Waiting for %s" % Words.list(_missing(b).map(Words.many)), "kind": "wait"}, true)
			_why_starved(b, out)
		State.WORKING:
			if not b.powered:
				out.merge({"text": "Working slowly: no power", "kind": "bad"}, true)
	if not b.powered and out["text"] != "Working slowly: no power":
		out["why"] = (out["why"] + " It has no power either.").strip_edges()
	return out


func _why_blocked(b: Building, out: Dictionary) -> void:
	var item := ""
	for k in b.outbuf:
		if item == "" or int(b.outbuf[k]) > int(b.outbuf[item]):
			item = k
	if item == "":
		return
	var many := Words.many(item)
	if World.is_fluid(item):
		out["why"] = "Nothing uses the %s fast enough. Connect a tank or another machine with pipes." % many
		return
	var belts := Sim.sys("belts")
	var end: Building = null
	var connected := false
	if belts != null and belts.has_method("leads_to"):
		var ports: Array = b.ports()
		for i in ports.size():
			if ports[i]["io"] == "out" and ports[i]["kind"] == "belt" and belts.port_connected(b, i):
				connected = true
				end = belts.leads_to(b, i)
				break
	if connected:
		if end == null:
			out["why"] = "The belt ends in the open. Lead it to storage or to a machine that uses %s." % many
		elif not World.accepts(end, item):
			out["why"] = _refusal(end, item)
			_point_at(end, out)
		else:
			out["why"] = "The belt is full of %s." % many
		return
	var crew := Sim.sys("crew")
	var work: Object = crew.get("work") if crew != null else null
	if work == null:
		out["why"] = "A belt can take the %s to storage." % many
	elif World.stock_free(item) >= work.share(item):
		# The same order as the crew: enough is stored, then no room.
		out["why"] = "The colony holds %d %s, and the crew keeps room for other goods. It goes on when some are used, or when a belt takes them to a store." % [World.stock_free(item), many]
		var storage := Sim.sys("storage")
		var most: Building = storage.fullest(item) if storage != null else null
		if most != null:
			_point_at(most, out)
	elif work.store_for(item, b.centre()) == null:
		out.merge({"why": "No store has room for the %s. Build another one, or choose %s on the card of a store with room." % [many, many], "sheet": "stock", "label": "Open Stock"}, true)
	else:
		out["why"] = "The crew will carry the %s away. A belt does it without them." % many


## Why the building at the end of a belt lets nothing more in.
static func _refusal(end: Building, item: String) -> String:
	var name := Words.lower_first(end.def["name"])
	var many := Words.many(item)
	if end.cls() == "hub":
		return "The belt ends at the hub, and belts cannot run into it. Lead it into storage."
	if end.data.get("clearing", false):
		return "The belt is full, because the %s is being emptied." % name
	var only: Array = World.filter_of(end) if end.cls() == "storage" else []
	if not only.is_empty() and not only.has(item):
		return "The belt is full, because the %s only takes %s." % [name, Words.list(only.map(Words.many))]
	return "The belt is full, because the %s takes no more %s." % [name, many]


static func _point_at(b: Building, out: Dictionary) -> void:
	out["cause"] = b
	out["label"] = "Show the %s" % Words.lower_first(b.def["name"])


func _why_starved(b: Building, out: Dictionary) -> void:
	var item: String = _missing(b)[0]
	var makers: Array = _list.filter(func(m: Building) -> bool:
		return m != b and (m.data.get("item", "") == item if m.cls() == "miner" else Defs.recipes.get(m.recipe, {}).get("out", {}).has(item)))
	if makers.is_empty():
		out["why"] = "Nothing makes %s yet." % Words.many(item) if World.stock(item) <= 0 else "The crew brings %s from storage." % Words.many(item)
		return
	var near := _nearest(b, makers)
	out.merge({"why": "They come from the %s." % Words.lower_first(near.def["name"]) if Words.many(item).ends_with("s") else "It comes from the %s." % Words.lower_first(near.def["name"])}, true)
	_point_at(near, out)


static func _nearest(b: Building, list: Array) -> Building:
	var best: Building = list[0]
	for x: Building in list:
		if (x.centre() - b.centre()).length_squared() < (best.centre() - b.centre()).length_squared():
			best = x
	return best


## One action per recipe ("recipe:ID"; the chosen one also has current = true).
func actions(b: Building) -> Array:
	var out: Array = []
	if b.cls() != "machine":
		return out
	var ids := recipes_for(b)
	var products := ids.map(_main_output)
	for id in ids:
		var item := _main_output(id)
		var label := "Make " + Words.many(item)
		if products.count(item) > 1:
			label += " from " + Words.list(Defs.recipes[id]["in"].keys().map(Words.many))
		out.append({"id": "recipe:" + id, "label": label, "current": id == b.recipe})
	return out


func do_action(b: Building, id: String) -> void:
	if id.begins_with("recipe:"):
		set_recipe(b, id.trim_prefix("recipe:"))


# ---------------------------------------------------------------- drawing

func collect_draw(view: WorldView, out: Array) -> void:
	var signs: Array = []
	for b in view.visible_buildings:
		if not b.built or not (b.cls() == "miner" or b.cls() == "machine"):
			continue
		var st := state_of(b)
		var busy: bool = b.data.get("working", false)
		if not busy and st != State.WORKING or not b.powered:
			signs.append(b)
		if busy and view.zoom > 0.45:
			view.add_custom(out, b.centre(), float(b.level), _paint_work.bind(view, b), 0.4)
	if not signs.is_empty():
		view.add_sign(_paint_signs.bind(view, signs))


## The item being made, bobbing gently over the building.
func _paint_work(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var item: String = b.data.get("item", "") if b.cls() == "miner" else (_main_output(b.recipe) if b.recipe != "" else "")
	if item == "":
		return
	var p := view.cell_pos(b.centre(), float(b.level)) + Vector2(0, Marks.top_of(b, view.rot) - 10.0)
	p.y += sin(view.clock * 3.0 + b.id * 1.7) * 4.0
	# Beside the smoke of a picture that gives some off, not in it.
	if Art.frames(b.def.get("sprite", "")) > 0:
		p += Vector2(30.0, 8.0)
	Art.draw_item(ci, item, p, 24.0)


func _paint_signs(ci: CanvasItem, view: WorldView, list: Array) -> void:
	var s := Marks.scale_for(view.zoom)
	var pulse := 0.5 + 0.5 * sin(view.clock * 4.0)
	for b in list:
		var p := view.cell_pos(b.centre(), float(b.level)) + Vector2(0, Marks.top_of(b, view.rot) - 24.0 * s)
		var side := 0.0
		if not b.data.get("working", false):
			side = 28.0 * s
			match state_of(b):
				State.NO_RECIPE, State.NO_DEPOSIT: Marks.question(ci, p, s, pulse)
				State.BLOCKED: Marks.blocked(ci, p, s, pulse)
				State.STARVED: Marks.starved(ci, p, s, _missing(b)[0], pulse)
				_: side = 0.0
		elif view.zoom > 0.45:
			side = 28.0 * s
		if not b.powered:
			Marks.bolt(ci, p + Vector2(side, 6.0 * s), s, pulse)
