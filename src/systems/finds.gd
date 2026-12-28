extends Node
## System "finds": things in the shadow worth walking to. What they are and what they say is in
## src/data/stories.gd, where they go is decided in finds/placer.gd and finds/painter.gd draws them.
##
## A SITE is a dictionary: id, type, variant, cell (the middle of its 3 by 3 patch), stand (where a visitor
## goes), state, title, line (one sentence for lists), text (the whole story), found ({item: n}).
## States: "hidden"  nobody has seen it
##         "spotted" its cell is out of the shadow, or a beacon gave it away
##         "choice"  somebody was there and the player decides: options() and decide()
##         "waiting" someone was found and needs a free bed
##         "done"
## investigate() sends an astronaut; they look around for LOOK_TIME seconds and then the site gives what it has,
## once. Rewards go to storage.
##
## For others: sites, site_at(cell), investigate(site_id, astronaut), site_spotted(site), site_done(site),
## journal() and `mood_boosts`: [{reason, amount (0..1 scale), until (Sim.time), who ("" = everyone)}] with
## mood_for(name) for the sum that counts for one astronaut.

const Stories := preload("res://src/data/stories.gd")
const Placer := preload("res://src/systems/finds/placer.gd")
const Painter := preload("res://src/systems/finds/painter.gd")
const Effects := preload("res://src/systems/events/effects.gd")
const Checks := preload("res://src/systems/events/checks.gd")
const Progress := preload("res://src/systems/progress.gd")
const Layer := preload("res://src/ui/story/layer.gd")

signal site_spotted(site: Dictionary)
signal site_done(site: Dictionary)

const LOOK_TIME := 4.0
const NEAR := 2.7
const RETRY := 5.0
const TRIES := 5
const VISTA_VIEW := 30.0
const SCOUT_VIEW := 45.0
const BEACON_NEAR := 42.0
const BEACON_FAR := 80.0
## Cells a second an astronaut covers on a real path, roughly, for guessing how thirsty a walk makes them.
const TRAVEL := 2.2
const NONE := Vector2i(-1, -1)

var sites: Array = []
var mood_boosts: Array = []
## Pages of the earlier crew found so far.
var pages: int = 0
## Where the harp stands once it has been brought home.
var harp: Vector2i = NONE
## Ids of sites whose result nobody has looked at yet, for the interface.
var fresh: Array = []
## Site id -> {who: String, left: float, retry: float, tries: int, order: the crew's job for it}
var walks: Dictionary = {}

var _painter := Painter.new(self)
var _by_cell: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _loaded: bool = false


func _ready() -> void:
	World.world_reset.connect(_clear)
	World.revealed.connect(_on_revealed)
	World.building_added.connect(_on_added)
	World.world_loaded.connect(_on_loaded)
	_clear()


func _clear() -> void:
	sites = []
	mood_boosts = []
	pages = 0
	harp = NONE
	fresh.clear()
	walks.clear()
	_by_cell.clear()
	_loaded = false
	_rng.seed = hash([World.seed_value, "finds"])


func new_game() -> void:
	_clear()
	_place()


func _place() -> void:
	for s in Placer.new().place_all(_rng):
		s["state"] = "hidden"
		s["title"] = Stories.TYPES[s["type"]]["hint"]
		s["line"] = ""
		s["text"] = ""
		s["found"] = {}
		_add(s)


func _add(s: Dictionary) -> void:
	sites.append(s)
	for y in range(-1, 2):
		for x in range(-1, 2):
			_by_cell[s["cell"] + Vector2i(x, y)] = s


# ---------------------------------------------------------------- what others may ask

func site(id: int) -> Dictionary:
	for s in sites:
		if s["id"] == id:
			return s
	return {}


## The site a cell belongs to, if the player knows about it, or {}.
func site_at(cell: Vector2i) -> Dictionary:
	var s: Dictionary = _by_cell.get(cell, {})
	return s if not s.is_empty() and s["state"] != "hidden" and World.is_seen(s["cell"]) else {}


## Everything the player knows about: what still waits first, then what was found, newest first.
func journal() -> Array:
	var open: Array = []
	var done: Array = []
	for s in sites:
		if s["state"] == "done":
			done.append(s)
		elif s["state"] != "hidden":
			open.append(s)
	done.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("when", 0.0)) > float(b.get("when", 0.0)))
	return open + done


## What the player reads before anybody has been there.
func guess(s: Dictionary) -> String:
	return Stories.TYPES[s["type"]]["guess"]


static func steps_to(from: Vector2, s: Dictionary) -> int:
	return roundi(from.distance_to(Vector2(s["cell"])))


# ---------------------------------------------------------------- mood

func add_mood(reason: String, amount: float, days: float, who: String = "") -> void:
	mood_boosts.append({"reason": reason, "amount": amount, "until": Sim.time + days * Sim.DAY, "who": who})


func mood_for(who: String) -> float:
	var sum := 0.0
	for m in mood_boosts:
		if (m["who"] == "" or m["who"] == who) and Sim.time < float(m["until"]):
			sum += float(m["amount"])
	return clampf(sum, -0.3, 0.4)


# ---------------------------------------------------------------- spotting

func _on_revealed(_cells: Array) -> void:
	var now: Array = []
	for s in sites:
		if s["state"] == "hidden" and World.is_seen(s["cell"]):
			now.append(s)
	for s in now:
		s["state"] = "spotted"
		s["seen_at"] = Sim.time
		site_spotted.emit(s)
	if now.size() > 2:
		World.say("info", "%d things stand out in the new land. They are in your discoveries." % now.size(), now[0]["cell"])
	else:
		for s in now:
			World.say("info", _spot_text(s), s["cell"])
	if not now.is_empty():
		_sound("discover")


func _spot_text(s: Dictionary) -> String:
	return Stories.TYPES[s["type"]]["spot"] % direction(World.start_cell, s["cell"])


## "north-west" and so on as the map lies on the screen right now: up is north, however the view is turned.
static func direction(from: Vector2i, to: Vector2i) -> String:
	var view: WorldView = Sim.main.get("view") if Sim.main != null else null
	var d := Iso.to_screen(Vector2(to - from), view.rot if view != null else 0) * Vector2(1.0, 2.0)
	var i := posmod(roundi(d.angle() / (TAU / 8.0)), 8)
	return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][i]


# ---------------------------------------------------------------- going there

## The best astronaut to send: near, on their feet and not too thirsty for the walk. Null when nobody can go.
func best_for(s: Dictionary) -> Object:
	var best: Object = null
	var best_cost := 1e12
	for a in Checks.living():
		if a.state == "collapsed" or _busy_with(a.name):
			continue
		var cost: float = a.pos.distance_to(Vector2(s["cell"]))
		if not has_water_for(a, s):
			cost += 200.0
		# This is what scouts are for.
		if a.get("role") == "scout":
			cost -= 80.0
		if cost < best_cost:
			best = a
			best_cost = cost
	return best


## Whether what they drank last lasts for the way there and most of the way back.
static func has_water_for(a: Object, s: Dictionary) -> bool:
	return a.water - a.pos.distance_to(Vector2(s["cell"])) * 1.8 / TRAVEL / Sim.DAY > 0.05


func _busy_with(who: String) -> bool:
	for id in walks:
		if walks[id]["who"] == who:
			return true
	return false


## Sends an astronaut to look at a site. Returns false when they cannot go or there is nothing to do there.
func investigate(site_id: int, astronaut: Object) -> bool:
	var s := site(site_id)
	var crew := Sim.sys("crew")
	if s.is_empty() or s["state"] != "spotted" or astronaut == null or crew == null or not astronaut.alive or astronaut.state == "collapsed":
		return false
	for id in walks.keys():
		if walks[id]["who"] == astronaut.name:
			walks.erase(id)
	walks[site_id] = {"who": astronaut.name, "left": LOOK_TIME, "retry": RETRY, "tries": 0}
	_send(walks[site_id], astronaut, s)
	return true


func _send(w: Dictionary, a: Object, s: Dictionary) -> void:
	Sim.sys("crew").send_to(a, s["stand"])
	w["order"] = a.get("job")


## Name of whoever is on the way to a site, or "".
func visitor(site_id: int) -> String:
	return walks.get(site_id, {}).get("who", "")


func tick(dt: float) -> void:
	for id in walks.keys():
		_walk(id, walks[id], dt)
	if World.tick % 50 == 0:
		mood_boosts = mood_boosts.filter(func(m: Dictionary) -> bool: return Sim.time < float(m["until"]))
		for s in sites:
			if s["state"] == "waiting":
				_welcome(s)


func _walk(id: int, w: Dictionary, dt: float) -> void:
	var s := site(id)
	var a: Object = null
	for o in Checks.living():
		if o.name == w["who"]:
			a = o
	if a == null or a.state == "collapsed" or s.is_empty() or s["state"] != "spotted":
		walks.erase(id)
		return
	if a.pos.distance_to(Vector2(s["cell"])) <= NEAR:
		w["left"] = float(w["left"]) - dt
		if float(w["left"]) <= 0.0:
			walks.erase(id)
			_found(s, a)
		return
	w["retry"] = float(w["retry"]) - dt
	if float(w["retry"]) > 0.0:
		return
	w["retry"] = RETRY
	if _called_away(w, a, s):
		walks.erase(id)
	elif _heading(a) == NONE and a.state == "fine":
		w["tries"] = int(w["tries"]) + 1
		if int(w["tries"]) > TRIES:
			walks.erase(id)
			World.say("info", "%s could not find a way there." % a.name, s["cell"])
		else:
			_send(w, a, s)


## The player asked for something else in the meantime.
static func _called_away(w: Dictionary, a: Object, s: Dictionary) -> bool:
	var job: Variant = a.get("job")
	if not job is Dictionary or job.get("kind", "") != "order":
		return false
	if w.get("order") is Dictionary:
		return not is_same(job, w["order"])
	# After loading only the place they are heading for tells.
	var goal := _heading(a)
	return goal != NONE and (goal - s["cell"]).length_squared() > 100


## Where the player's order leads, or NONE when they are doing something of their own.
static func _heading(a: Object) -> Vector2i:
	var job: Variant = a.get("job")
	if job is Dictionary and job.get("kind", "") == "order":
		for step in job["steps"]:
			if step.has("node"):
				var i := int(step["node"]) % (World.W * World.H)
				return Vector2i(i % World.W, i / World.W)
	return NONE


# ---------------------------------------------------------------- what is there

func _found(s: Dictionary, a: Object) -> void:
	var t: String = s["type"]
	s["title"] = Stories.TYPES[t]["name"]
	s["who"] = a.name
	match t:
		"lander":
			var l: Dictionary = Stories.LANDERS[s["variant"] % Stories.LANDERS.size()]
			_finish(s, l["text"], _give(l["items"]))
		"probe", "rover":
			s["text"] = _old_machine(s)["text"]
			s["line"] = "%s is there and could use a decision." % a.name
			s["state"] = "choice"
			_show(s)
		"ruin":
			_page(s)
		"cave":
			_cave(s, a)
		"beacon":
			_stranded(s)
		_:
			_vista(s, a)


func _finish(s: Dictionary, text: String, found: Dictionary, line: String = "") -> void:
	s["state"] = "done"
	s["text"] = text
	s["found"] = found
	s["when"] = Sim.time
	s["line"] = line if line != "" else ("Found %s." % Progress.list_items(found) if not found.is_empty() else "Visited.")
	_show(s)
	site_done.emit(s)


func _show(s: Dictionary) -> void:
	fresh.erase(s["id"])
	fresh.append(s["id"])
	_sound("discover")
	# The card opens by itself, unless the player is in the middle of something.
	var layer := Layer.ensure()
	if layer == null or layer.hud_busy():
		World.say("good", "%s: %s" % [s["title"], s["line"]], s["cell"])


func _give(items: Dictionary) -> Dictionary:
	var out := {}
	for item in items:
		if Defs.items.has(item):
			World.refund(item, int(items[item]))
			out[item] = int(items[item])
	return out


static func _old_machine(s: Dictionary) -> Dictionary:
	var list: Array = Stories.PROBES if s["type"] == "probe" else Stories.ROVERS
	return list[s["variant"] % list.size()]


## What the player can decide at a site: [{id, label, note, ok}].
func options(s: Dictionary) -> Array:
	if s.get("state", "") != "choice":
		return []
	var m := _old_machine(s)
	var cost: Dictionary = m["cost"]
	return [
		{"id": "repair", "label": "Repair it", "note": "Uses %s. It scouts a large area for us." % Progress.list_items(cost), "ok": World.has_stock(cost)},
		{"id": "salvage", "label": "Take it apart", "note": "Gives %s." % Progress.list_items(m["salvage"]), "ok": true},
	]


func decide(site_id: int, option: String) -> bool:
	var s := site(site_id)
	for o in options(s):
		if o["id"] == option and o["ok"]:
			var m := _old_machine(s)
			if option == "salvage":
				_finish(s, "%s It comes home with us, one crate at a time." % m["text"], _give(m["salvage"]))
			else:
				World.stock_take(m["cost"])
				# Beyond the site, seen from home, there is more to learn.
				var out := Vector2(s["cell"] - World.start_cell).normalized() * 18.0
				World.reveal(s["cell"] + Vector2i(out.round()), SCOUT_VIEW)
				var said := "The dish swung round and the map filled in." if s["type"] == "probe" else "It blinked, turned once on the spot and drove off to look around."
				_finish(s, "%s %s" % [m["text"], said], {}, "Repaired. It showed us a large part of the map.")
			return true
	return false


func _page(s: Dictionary) -> void:
	var n := mini(pages, Stories.PAGES.size() - 1)
	pages += 1
	s["page"] = n + 1
	s["title"] = Stories.RUIN_NAMES[s["variant"] % Stories.RUIN_NAMES.size()]
	var found := _give(Stories.RUIN_ITEMS[n])
	var line := "Page %d of %d of an old log." % [n + 1, Stories.PAGES.size()]
	if n < Stories.PAGES.size() - 1:
		_finish(s, Stories.PAGES[n], found, line)
		return
	harp = _harp_spot()
	mood_boosts.append({"reason": Stories.HARP["reason"], "amount": Stories.HARP["amount"], "until": 1e12, "who": ""})
	_finish(s, "%s\n%s" % [Stories.PAGES[n], Stories.HARP["text"]], found, "The last page, and the harp.")


## A free place close to the hub.
func _harp_spot() -> Vector2i:
	for r in range(3, 14):
		for i in 20:
			var c := World.start_cell + Vector2i((Vector2.from_angle(TAU * (i + 9) / 20.0) * r).round())
			if World.is_seen(c) and World.walk(c) == World.Walk.FREE and World.object_at(c) == null and World.object_at(c, 1) == null and not World.deposits.has(c):
				return c
	return World.start_cell


## The harp makes room for whatever is built on its spot.
func _on_added(b: Building) -> void:
	if harp != NONE and b.level == 0 and not ["floor", "buried"].has(b.def["height"]) and b.cells().has(harp):
		harp = _harp_spot()


func _cave(s: Dictionary, a: Object) -> void:
	var biome := World.biome_at(s["cell"])
	var c: Dictionary = Stories.CAVES[biome % Stories.CAVES.size()]
	var item: String = c["item"]
	var cells: Array = []
	# The rich ground lies just outside the mouth, where a miner can stand on it.
	for r in range(2, 6):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var at: Vector2i = s["cell"] + Vector2i(x, y)
				if cells.size() < 7 and maxi(absi(x), absi(y)) == r and x + y > 0 and World.walk(at) <= World.Walk.SLOW \
						and World.object_at(at) == null and not World.deposits.has(at) and (cells.is_empty() or _touches(cells, at)):
					cells.append(at)
	for at in cells:
		World.deposits[at] = {"item": item, "quality": 2, "found": true, "quality_known": true}
	World.reveal(s["cell"], 9.0)
	if Sim.main != null and Sim.main.view != null:
		Sim.main.view.things_changed(cells)
	var explore := Sim.sys("explore")
	if explore != null and explore.has_signal("deposits_found") and not cells.is_empty():
		explore.emit_signal("deposits_found", item, cells)
	_finish(s, c["text"].format({"who": a.name}), {}, "A rich deposit of %s." % Defs.item_name(item).to_lower())


static func _touches(cells: Array, at: Vector2i) -> bool:
	return cells.any(func(c: Vector2i) -> bool: return maxi(absi(c.x - at.x), absi(c.y - at.y)) == 1)


func _vista(s: Dictionary, a: Object) -> void:
	var names: Array = Stories.REGIONS[World.biome_at(s["cell"]) % Stories.REGIONS.size()]
	var region: String = names[_rng.randi() % names.size()]
	s["region"] = region
	s["title"] = region
	World.reveal(s["cell"], VISTA_VIEW)
	var m: Dictionary = Stories.VISTA_MOOD
	add_mood(m["reason"] % (region[0].to_lower() + region.substr(1) if region.begins_with("The ") else region), m["amount"], m["days"])
	_finish(s, Stories.VISTA_TEXTS[s["type"]].format({"who": a.name}), {}, "%s named it. Everyone feels better for a day." % a.name)


# ---------------------------------------------------------------- beacons

## Marks a far place where somebody is waiting for help. Returns false when there is no such place.
func add_beacon() -> bool:
	var taken: Array = sites.map(func(s: Dictionary) -> Vector2i: return s["cell"])
	var cell := Placer.new().place_one(_rng, taken, BEACON_NEAR, BEACON_FAR)
	if cell == NONE:
		return false
	var id := 100
	for s in sites:
		id = maxi(id, int(s["id"]) + 1)
	var s := {"id": id, "type": "beacon", "variant": 0, "cell": cell, "stand": cell + Placer.AROUND[0], "state": "spotted",
		"title": Stories.TYPES["beacon"]["hint"], "line": "", "text": "", "found": {}, "seen_at": Sim.time}
	_add(s)
	site_spotted.emit(s)
	World.say("crew", _spot_text(s), cell)
	return true


func _stranded(s: Dictionary) -> void:
	s["name"] = _new_name()
	s["title"] = "Someone alive"
	_welcome(s)
	if s["state"] != "done":
		s["state"] = "waiting"
		s["text"] = Stories.STRANDED_WAIT.format({"name": s["name"]})
		s["line"] = "%s is waiting for a free bed." % s["name"]
		_show(s)


func _welcome(s: Dictionary) -> void:
	if not Checks.free_bed():
		return
	var a := Effects.land(s["stand"], false, s["name"], "Found at a distress beacon.")
	if a == null:
		return
	_finish(s, Stories.STRANDED.format({"name": a.name}), {}, "%s has joined the crew." % a.name)


func _new_name() -> String:
	var used := {}
	for a in Checks.living() + Checks.lost():
		used[a.name] = true
	var all: Variant = Sim.sys("crew").get("NAMES")
	var free: Array = all.filter(func(n: String) -> bool: return not used.has(n)) if all is Array else []
	return free[_rng.randi() % free.size()] if not free.is_empty() else "Robin"


func _sound(what: String) -> void:
	var audio := Sim.sys("audio")
	if audio != null and audio.has_method("sfx"):
		audio.sfx(what)


# ---------------------------------------------------------------- drawing and saving

func collect_draw(view: WorldView, out: Array) -> void:
	_painter.collect(view, out)


func _process(_delta: float) -> void:
	Layer.ensure()


func save_state() -> Dictionary:
	var list: Array = []
	for s in sites:
		var e: Dictionary = s.duplicate(true)
		e["cell"] = World.pack(s["cell"])
		e["stand"] = World.pack(s["stand"])
		list.append(e)
	var going: Array = []
	for id in walks:
		going.append([id, walks[id]["who"], walks[id]["left"]])
	return {"sites": list, "moods": mood_boosts.duplicate(true), "pages": pages, "harp": World.pack(harp), "walks": going, "rng": str(_rng.state)}


func load_state(d: Dictionary) -> void:
	_clear()
	_loaded = true
	for e in d.get("sites", []):
		var s: Dictionary = e.duplicate(true)
		if not Stories.TYPES.has(s["type"]):
			continue
		s["cell"] = World.unpack(e["cell"])
		s["stand"] = World.unpack(e["stand"])
		for k in ["id", "variant", "page"]:
			if s.has(k):
				s[k] = int(s[k])
		for k in s["found"]:
			s["found"][k] = int(s["found"][k])
		_add(s)
	mood_boosts = d.get("moods", [])
	pages = int(d.get("pages", 0))
	harp = World.unpack(d["harp"]) if d.has("harp") else NONE
	for w in d.get("walks", []):
		# The crew keeps the order itself.
		walks[int(w[0])] = {"who": w[1], "left": float(w[2]), "retry": RETRY, "tries": 0}
	if d.has("rng"):
		_rng.state = int(d["rng"])


## A colony saved before there was anything to discover gets its sites in what is still dark.
func _on_loaded() -> void:
	if not _loaded:
		_place()
