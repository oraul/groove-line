extends RefCounted
## What happened to each astronaut: a short personal log (`a.story`), the entry they are proudest of
## (`a.proud`), birthdays, and what is remembered of those who died.
##
## Others may add to it with crew.remember(astronaut, text, weight). Notable lines also go to the shared log
## of the events system when there is one, and very few of them become an alert.

const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Life := preload("res://src/systems/crew/life.gd")
const Chatter := preload("res://src/data/chatter.gd")
const Conditions := preload("res://src/data/conditions.gd")

const KEEP := 20
## Buildings that take this long to put together count as something big, as do sites with this many parts.
const BIG_TIME := 8.0
const BIG_COST := 60
## Cells from the elevator within which a shipment is watched, not just heard.
const WATCH := 16.0
## Cells from a new deposit within which somebody found it.
const FOUND := 18.0
## Seconds of play between two alerts from here.
const ALERT_GAP := 480.0

var crew: Node
## The day looked at last, and who has a birthday on it.
var day: int = 0
var stars: Array = []
var _next_alert: float = 0.0


func _init(owner: Node) -> void:
	crew = owner


func clear() -> void:
	day = Life.today()
	stars.clear()
	_next_alert = 0.0


# ---------------------------------------------------------------- writing

## Adds an entry from Chatter.STORY. `weight` 0 is private and never something to be proud of.
func note(a: Astronaut, key: String, words: Dictionary = {}, weight: int = 1, public: bool = true) -> void:
	var t: Dictionary = Chatter.STORY[key]
	var list: Array = t["own"]
	write(a, String(list[crew.fun.randi() % list.size()]).format(words), weight)
	if public and t["all"] != "":
		share(String(t["all"]).format(words.merged({"name": a.name})))


func write(a: Astronaut, text: String, weight: int = 1) -> void:
	var now := Life.today()
	# The same thing again on the same day is not news.
	if a.story.any(func(e: Array) -> bool: return e[0] == now and e[1] == text):
		return
	var entry := [now, text, weight]
	a.story.append(entry)
	if a.story.size() > KEEP:
		a.story.pop_front()
	if weight > 0 and (a.proud.is_empty() or weight >= int(a.proud[2])):
		a.proud = entry.duplicate()


static func share(text: String) -> void:
	var events := Sim.sys("events")
	if events != null and events.has_method("log"):
		events.call("log", text, "crew")


## An alert, unless there was one not long ago.
func announce(text: String, cell: Vector2i) -> void:
	if Sim.time < _next_alert:
		return
	_next_alert = Sim.time + ALERT_GAP
	World.say("good", text, cell)


# ---------------------------------------------------------------- what happens

func landed(a: Astronaut) -> void:
	if a.arrived > 0:
		return
	a.arrived = Life.today()
	a.land_tick = World.tick
	a.lands = [World.biome_at(a.cell())]
	note(a, "landed")


## `a` put the last touch to a building.
func built(a: Astronaut, b: Building) -> void:
	a.builds += 1
	var words := {"thing": thing(b)}
	if float(b.def.get("build_time", 0.0)) >= BIG_TIME and _first_of_kind(b):
		note(a, "built_big", words, 4)
	elif a.builds == 1:
		note(a, "first_built", words, 3)


func _first_of_kind(b: Building) -> bool:
	for id in World.buildings:
		var o: Building = World.buildings[id]
		if o != b and o.built and o.def_id == b.def_id:
			return false
	return true


static func thing(b: Building) -> String:
	return String(b.def["name"]).to_lower()


## `a` brought `item`, the last thing a site or the elevator was waiting for.
func last_part(a: Astronaut, b: Building, item: String) -> void:
	var what := "the " + thing(b)
	if b.built:
		if b.cls() != "elevator":
			return
		var progress := Sim.sys("progress")
		if progress != null and progress.has_method("elevator_status"):
			var s: Dictionary = progress.elevator_status()
			what = "the " + String(s["name"]).to_lower()
			if s["stage"] == "ship":
				what = "shipment %d" % (int(s["section"]) + 1)
	elif b.cls() != "elevator":
		var parts := 0
		for k in b.def["cost"]:
			parts += int(b.def["cost"][k])
		if parts < BIG_COST:
			return
	var words := {"item": Defs.item_name(item).to_lower(), "thing": what}
	note(a, "last_of" if Defs.items.get(item, {}).get("mass", false) else "last_part", words, 6)


func hurt(a: Astronaut, id: String) -> void:
	note(a, "hurt", {"what": Conditions.ALL[id]["has"]})


func well(a: Astronaut, id: String) -> void:
	note(a, "well", {"what": Conditions.ALL[id]["has"]}, 2)


func rescued(helper: Astronaut, a: Astronaut) -> void:
	note(a, "rescued", {"other": helper.name}, 0)
	note(helper, "rescuer", {"other": a.name}, 7)
	crew.bonds.add(helper, a, crew.bonds.RESCUE)


func befriended(a: Astronaut, b: Astronaut) -> void:
	note(a, "friend", {"other": b.name}, 2)
	note(b, "friend", {"other": a.name}, 2, false)
	announce("%s and %s have become friends." % [a.name, b.name], a.cell())


## Deposits were uncovered: whoever stands nearest found them.
func found(item: String, cells: Array) -> void:
	if cells.is_empty():
		return
	var who: Astronaut = crew.astronaut_near(Vector2(cells[0]), FOUND)
	if who == null or not who.able():
		return
	var fresh := {}
	for c in cells:
		fresh[c] = true
	var first := true
	for c in World.deposits:
		if World.deposits[c]["item"] == item and World.deposits[c].get("found", false) and not fresh.has(c):
			first = false
			break
	note(who, "found_first" if first else "found", {"item": Defs.item_name(item).to_lower()}, 4 if first else 1)


## A place of interest was visited: a dictionary from the finds system.
func visited(site: Dictionary) -> void:
	for a in crew.astronauts:
		if a.alive and a.name == site.get("who", ""):
			if site.get("type", "") == "beacon":
				note(a, "beacon", {"other": site.get("name", "someone")}, 6)
				continue
			var what: String = site.get("title", "a strange place")
			# Places that were given a name keep their capitals.
			note(a, "site", {"thing": what if site.has("region") else what.to_lower()}, 4)


func shipped(index: int) -> void:
	var towers: Array = World.of_class("elevator")
	for a in crew.astronauts:
		if a.able():
			var near: bool = not towers.is_empty() and a.pos.distance_to(towers[0].centre()) <= WATCH
			note(a, "shipment" if near else "shipment_far", {"n": index + 1}, 3 if near else 1)


# ---------------------------------------------------------------- days and places

## About once a second.
func tick() -> void:
	var now := Life.today()
	if now != day:
		day = now
		_birthdays()
	for a in crew.astronauts:
		if a.able():
			_look_around(a)


func _look_around(a: Astronaut) -> void:
	var land := World.biome_at(a.cell())
	if a.lands.has(land):
		return
	a.lands.append(land)
	a.land_tick = World.tick
	note(a, "land", {"land": String(Defs.biomes[land]["name"]).to_lower()}, 2)


## Fills `stars` without celebrating again, for after loading.
func look_up_stars() -> void:
	day = Life.today()
	stars = crew.astronauts.filter(func(a: Astronaut) -> bool:
		return a.alive and a.born > 0 and posmod(day - a.born, Life.YEAR) == 0).map(func(a: Astronaut) -> String: return a.name)


func _birthdays() -> void:
	look_up_stars()
	for a in crew.astronauts:
		if a.alive and stars.has(a.name):
			note(a, "birthday")
			announce("Today is the birthday of %s." % a.name, a.cell())


# ---------------------------------------------------------------- remembering

## Keeps what is needed for the memorial. Call while the dead one's friends are still their friends.
func died(a: Astronaut) -> void:
	a.died = Life.today()
	if a.cause == "":
		a.cause = Chatter.CAUSES[""]
	crew.bonds.lost(a)
	open_memorial()


## Why someone collapses, in plain words.
static func why(a: Astronaut) -> String:
	if a.water <= 0.0:
		return Chatter.CAUSES["water"]
	if a.food <= 0.0:
		return Chatter.CAUSES["food"]
	var worst := {}
	for c in a.conditions:
		if worst.is_empty() or float(c["severity"]) > float(worst["severity"]):
			worst = c
	return Chatter.CAUSES.get(worst.get("id", ""), Chatter.CAUSES[""])


## The memorial can be built once there is someone to remember, if the game has one.
func open_memorial() -> void:
	if Defs.buildings.has("memorial") and not World.is_unlocked("memorial"):
		World.unlock_building("memorial")
