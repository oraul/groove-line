extends Node
## Storage as the player deals with it: what the card of a storage building says and offers, how busy it is, what the
## colony holds altogether and whether that is growing, and the goods drawn on the map. What goes in where is decided
## by World (room_in, set_filter) and by the crew (crew/work.gd share); goods on the ground are World.drop_loose.

const Painter := preload("res://src/systems/storage/painter.gd")
const Words := preload("res://src/systems/coach/words.gd")
const MINUTE := 600
## Ticks between two counts of the stock, for the trend.
const COUNT_EVERY := 50
const GROUPS := [["raw", "Raw goods"], ["parts", "Parts"], ["instruments", "Instruments"], ["food", "Food and water"]]

var _painter := Painter.new()
## Building id -> ticks at which somebody came, the last minute only.
var _trips: Dictionary = {}
## Counts of the stock over the last minute, oldest first: [tick, totals].
var _history: Array = []


func _ready() -> void:
	World.world_reset.connect(_clear)
	World.building_removed.connect(func(b: Building) -> void: _trips.erase(b.id))
	World.world_loaded.connect(_after_load)


func _clear() -> void:
	_trips.clear()
	_history.clear()


func new_game() -> void:
	_clear()


## In colonies from before storage was built by hand, belts lead into the hub.
func _after_load() -> void:
	for hub in World.of_class("hub"):
		var at := belt_into(hub)
		if at != World.NOWHERE:
			World.say("stock", "Belts can no longer run into the hub. Lead them into storage.", at)
			return


func tick(_dt: float) -> void:
	if World.tick % COUNT_EVERY == 0:
		_history.append([World.tick, totals()])
		while _history.size() > 1 and World.tick - int(_history[0][0]) > MINUTE:
			_history.pop_front()
		for hub in World.of_class("hub"):
			if hub.data.get("clearing", false) and hub.inv.is_empty():
				hub.data.erase("clearing")
				World.building_changed.emit(hub)
	if World.tick % MINUTE == 0:
		for id in _trips.keys():
			if trips(id) == 0:
				_trips.erase(id)


# ---------------------------------------------------------------- what others may ask

## Somebody has brought something to a storage or fetched something from it.
func trip(b: Building) -> void:
	if not _trips.has(b.id):
		_trips[b.id] = []
	_trips[b.id].append(World.tick)


## How often somebody came in the last minute.
func trips(id: int) -> int:
	var list: Array = _trips.get(id, [])
	while not list.is_empty() and World.tick - int(list[0]) > MINUTE:
		list.pop_front()
	return list.size()


## Everything the colony holds: item -> number.
func totals() -> Dictionary:
	var out := {}
	for c in World.STORAGE_CLASSES:
		for b in World.of_class(c):
			for k in b.inv:
				out[k] = int(out.get(k, 0)) + int(b.inv[k])
	return out


## The stock sorted into GROUPS, the most of each first: [{id, name, items: [[item, number]]}], without empty groups.
func grouped(all: Dictionary) -> Array:
	var out: Array = []
	for g in GROUPS:
		var list: Array = []
		for k in all:
			if int(all[k]) > 0 and group_of(k) == g[0]:
				list.append([k, int(all[k])])
		list.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1] if x[1] != y[1] else x[0] < y[0])
		if not list.is_empty():
			out.append({"id": g[0], "name": g[1], "items": list})
	return out


static func group_of(item: String) -> String:
	if ["ration", "meal", "drinking_water", "crops"].has(item):
		return "food"
	if Art.is_instrument(item):
		return "instruments"
	if Defs.items.get(item, {}).get("shape", "") == "ore":
		return "raw"
	return "raw" if Defs.items.get(item, {}).has("scan") or item == "wood" else "parts"


## 1 when there is more of an item than a minute ago, -1 when there is less, 0 when it is about the same.
func trend(item: String) -> int:
	if _history.is_empty():
		return 0
	var before := int(_history[0][1].get(item, 0))
	var step := World.stock(item) - before
	return 0 if absi(step) <= before / 50 else signi(step)


## The building that holds most of an item, or null.
func fullest(item: String) -> Building:
	var best: Building = null
	for c in World.STORAGE_CLASSES:
		for b in World.of_class(c):
			if int(b.inv.get(item, 0)) > (int(best.inv.get(item, 0)) if best != null else 0):
				best = b
	return best


## How full a storage is, 0..1.
static func fill(b: Building) -> float:
	var cap := float(maxi(1, int(b.def.get("capacity", 0))))
	if b.def["params"].get("each", false):
		var most := 0
		for k in b.inv:
			most = maxi(most, int(b.inv[k]))
		return most / cap
	return b.count(b.inv) / cap


## Where a finished belt runs against a building that takes nothing from it, or NOWHERE.
static func belt_into(b: Building) -> Vector2i:
	for c in b.cells():
		for d in 4:
			var o := World.object_at(c - Iso.DIRS[d], b.level)
			if o != null and o.built and o.cls() == "belt" and o.facing == d:
				return o.cell
	return World.NOWHERE


# ---------------------------------------------------------------- the card

func describe(b: Building) -> String:
	if not b.built:
		return ""
	match b.cls():
		"hub": return _describe_hub(b)
		"storage": return _describe_storage(b)
	return ""


func _describe_hub(b: Building) -> String:
	var out: Array = []
	if belt_into(b) != World.NOWHERE:
		out.append("A belt ends here, but belts cannot run into the hub. Lead it into storage.")
	if b.data.get("clearing", false):
		out.append(_moving(b))
	return "\n".join(out)


func _describe_storage(b: Building) -> String:
	var out: Array = []
	if World.crushes(b):
		var n := int(b.data.get("crushed", 0))
		out.append("Lead a belt into it. The crew never brings anything here.")
		out.append("Nothing crushed yet." if n == 0 else "1 item crushed so far." if n == 1 else "%d items crushed so far." % n)
		var tickets := Sim.sys("tickets")
		if tickets != null:
			out.append("%d%% of the way to the next ticket." % int(tickets.progress() * 100.0))
		if not b.data.get("filter", []).is_empty():
			out.append("It takes only what you chose; other goods stop on the belt.")
		return "\n".join(out)
	var crew := Sim.sys("crew")
	var work: Object = crew.get("work") if crew != null else null
	if b.data.get("clearing", false):
		out.append(_moving(b) if not b.inv.is_empty() else "Empty and closed. Remove it, or let goods in again.")
	elif not World.brings_to(b) and not World.hauled(b):
		out.append("The crew leaves this store alone, except to eat and drink; only belts use it.")
	elif not World.brings_to(b):
		out.append("The crew only takes goods from here. Belts can still fill it.")
	elif not World.hauled(b):
		out.append("The crew only brings goods here, and takes food and water. Belts can still take them.")
	elif World.on_belt(b) and b.data.get("filter", []).is_empty():
		out.append("Belts use this one, so the crew brings nothing. Choose items below to let them.")
	if not World.strays(b).is_empty() and not b.data.get("clearing", false):
		var stuck: bool = work != null and World.strays(b).any(func(k: String) -> bool: return work.homeless().has(k))
		out.append("No other store has room for what you did not choose. Build more storage." if stuck else "The crew is taking out what you did not choose.")
	if fill(b) >= 1.0 and not b.data.get("clearing", false):
		var top: String = Painter.top_items(b.inv, 1)[0]
		out.append("Full of %s. Build more storage or use %s." % [Words.many(top), Words.them(top)])
	elif work != null and not b.data.get("clearing", false):
		var names: Array = work.plenty().filter(func(k: String) -> bool: return b.inv.has(k)).map(Words.many)
		if not names.is_empty():
			out.append("The crew brings no more %s for now, to keep room for other goods." % Words.shorten(names))
	var n := trips(b.id)
	out.append("%s in the last minute." % ("No trips" if n == 0 else "1 trip" if n == 1 else "%d trips" % n))
	return "\n".join(out)


func _moving(b: Building) -> String:
	var crew := Sim.sys("crew")
	if crew != null and b.inv.keys().any(func(k: String) -> bool: return crew.work.homeless().has(k)):
		return "Nothing else has room for the rest. Build more storage."
	return "The crew is taking everything out."


func actions(b: Building) -> Array:
	if not b.built or b.remove_marked or b.cls() not in ["storage", "hub"]:
		return []
	if b.cls() == "storage" and World.crushes(b):
		return [{"id": "tickets", "label": "Tickets"}] if Sim.sys("tickets") != null else []
	if b.data.get("clearing", false):
		return [{"id": "clear", "label": "Let goods in again" if b.cls() == "storage" else "Leave the rest here"}]
	var out: Array = [] if b.inv.is_empty() else [{"id": "clear", "label": "Take everything out"}]
	if b.cls() == "storage":
		out.append({"id": "bring", "label": "Crew brings in: %s" % ("yes" if World.brings_to(b) else "no")})
		out.append({"id": "take", "label": "Crew takes out: %s" % ("yes" if World.hauled(b) else "no")})
	return out


func do_action(b: Building, id: String) -> void:
	if b.cls() not in ["storage", "hub"]:
		return
	if id == "tickets":
		if Sim.main != null and Sim.main.get("hud") != null:
			Sim.main.hud.open_sheet("tickets")
		return
	if (id == "bring" or id == "take") and b.cls() == "storage":
		var brings: bool = World.brings_to(b) != (id == "bring")
		var takes: bool = not (b.data.get("no_take", false) or b.data.get("no_haul", false)) != (id == "take")
		for k in ["no_haul", "take_only", "no_take"]:
			b.data.erase(k)
		if not brings:
			b.data["take_only"] = true
		if not takes:
			b.data["no_take"] = true
		World.building_changed.emit(b)
		return
	if id != "clear":
		return
	if b.data.get("clearing", false):
		b.data.erase("clearing")
	else:
		b.data["clearing"] = true
	World.building_changed.emit(b)


# ---------------------------------------------------------------- the map

func collect_draw(view: WorldView, out: Array) -> void:
	_painter.collect(view, out)
