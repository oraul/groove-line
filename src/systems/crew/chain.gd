extends RefCounted
## Where drinking water and food come from, link by link, read from what stands on the map right now. The Crew sheet
## shows it as a row of pictures, the canteen's card and the coach take their words from it.
##
## water() and food() return {links: Array, text: String, state: String, missing: String}.
## A link is {id, piece or item or icon, count: String, state, cell: Vector2 or null, b: building id, build: definition id or "",
## say: what the link is, short: the same in one word}. `state` is "ok", "low" or "bad" (what to mend first), "off" for what
## cannot be had yet. `text` is one plain sentence about the first thing that is wrong, or that all is well;
## `missing` the definition to build next, or "".

const WATER := "drinking_water"
const MEAL := "meal"
const RATION := "ration"
const Words := preload("res://src/systems/production/words.gd")
## Bottles in storage for this many days are a pile.
const PILE_DAYS := 2.0

var crew: Node


func _init(owner: Node) -> void:
	crew = owner


# ---------------------------------------------------------------- finding the pieces

## Built machines that make an item, or that could and have nothing chosen yet.
static func makers(item: String) -> Array:
	return World.of_class("machine").filter(func(b: Building) -> bool:
		if b.recipe != "":
			return Defs.recipes.get(b.recipe, {}).get("out", {}).has(item)
		return _can_make(b.def, item))


static func _can_make(def: Dictionary, item: String) -> bool:
	for id in Defs.recipes_for(def.get("machine", "")):
		if Defs.recipes[id]["out"].has(item):
			return true
	return false


## The simplest recipe for an item: an unlocked one if there is any.
static func recipe_for(item: String) -> Dictionary:
	var first := {}
	for id in Defs.recipes:
		var r: Dictionary = Defs.recipes[id]
		if r["out"].has(item):
			if World.unlocked_recipes.has(id):
				return r
			if first.is_empty():
				first = r
	return first


## The definition to build for an item: an unlocked machine that can make it, else the first there is.
static func machine_for(item: String) -> String:
	return _first(func(d: Dictionary) -> bool: return d.get("class", "") == "machine" and _can_make(d, item))


static func extractor_for(item: String) -> String:
	return _first(func(d: Dictionary) -> bool: return d.get("class", "") == "miner" and d.get("needs_deposit", []).has(item))


static func of_kind(cls: String) -> String:
	return _first(func(d: Dictionary) -> bool: return d.get("class", "") == cls)


static func _first(test: Callable) -> String:
	var first := ""
	for id in Defs.buildings:
		if test.call(Defs.buildings[id]):
			if World.is_unlocked(id):
				return id
			if first == "":
				first = id
	return first


## Extractors that give an item. One that has not run yet is known by the deposit under it.
static func diggers(item: String) -> Array:
	return World.of_class("miner").filter(func(b: Building) -> bool:
		if b.data.get("item", "") != "":
			return b.data["item"] == item
		return b.def.get("needs_deposit", []).has(item) and b.cells().any(func(c: Vector2i) -> bool:
			return World.deposits.get(c, {}).get("item", "") == item))


static func _fluid_of(r: Dictionary) -> String:
	for item in r.get("in", {}):
		if World.is_fluid(item):
			return item
	return ""


## Buildings whose pipes lead to `b`, by the pipes system.
static func piped_to(b: Building) -> Array:
	var pipes := Sim.sys("pipes")
	return pipes.sources_of(b) if pipes != null and pipes.has_method("sources_of") else []


## A machine gets its water from a pump or tank through pipes.
static func _has_source(b: Building) -> bool:
	return not piped_to(b).is_empty()


static func working(b: Building) -> bool:
	if b.data.get("working", false) or b.data.get("busy", false):
		return true
	var machines := Sim.sys("machines")
	return machines != null and machines.has_method("state_of") and machines.state_of(b) == machines.State.WORKING


static func _blueprint_of(def_id: String) -> Building:
	if not Defs.buildings.has(def_id):
		return null
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if b.def_id == def_id and not b.built:
			return b
	return null


static func called(def_id: String) -> String:
	return String(Defs.buildings.get(def_id, {}).get("name", "machine")).to_lower()


static func _a(def_id: String) -> String:
	var n := called(def_id)
	return ("an " if n.left(1) in ["a", "e", "i", "o"] else "a ") + n


## The name of the goal that brings a definition, or "".
static func _goal_of(def_id: String) -> String:
	var id: String = Defs.buildings.get(def_id, {}).get("unlock", "")
	return Defs.milestones.get(id, {}).get("name", "")


static func _where(list: Array) -> Variant:
	return list[0].centre() if not list.is_empty() else null


static func _link(id: String, picture: Dictionary, count: String, list: Array, build: String, say: String, short: String) -> Dictionary:
	return {"id": id, "short": short, "count": count, "state": "ok", "cell": _where(list), "b": list[0].id if not list.is_empty() else 0, "build": build if list.is_empty() else "", "say": say}.merged(picture)


## "Pump" for the water pump: the last word says what it is.
static func _short_name(def_id: String) -> String:
	var n: String = Defs.buildings.get(def_id, {}).get("name", "")
	return n.get_slice(" ", n.get_slice_count(" ") - 1).capitalize()


## A link for a kind of building, with "missing" filled in when there is none.
static func _piece(id: String, def_id: String, list: Array, count: String = "") -> Dictionary:
	var shown: String = list[0].def_id if not list.is_empty() else def_id
	var l := _link(id, {"piece": shown}, count if count != "" else str(list.size()), list, def_id, Defs.buildings.get(shown, {}).get("name", ""), _short_name(shown))
	if list.is_empty() and not World.is_unlocked(def_id):
		l["state"] = "off"
	return l


## What to say about a piece that is not there: it is being built, can be built, or comes with a goal.
func _absent(def_id: String, why: String) -> String:
	if _blueprint_of(def_id) != null:
		return "The %s is still being built." % called(def_id)
	if World.is_unlocked(def_id):
		return why
	var goal := _goal_of(def_id)
	return "Reach the goal %s to build %s." % [goal, _a(def_id)] if goal != "" else why


# ---------------------------------------------------------------- the two chains

class Report extends RefCounted:
	var links: Array = []
	var text: String = ""
	var state: String = "ok"
	var missing: String = ""

	func link(id: String) -> Dictionary:
		for l in links:
			if l["id"] == id:
				return l
		return {}

	## Notes the first thing that is wrong; what follows only colours its link.
	func blame(id: String, how: String, what: String) -> void:
		var l := link(id)
		if l["state"] != "off":
			l["state"] = how
		if text == "":
			text = what
			state = how
			if l["build"] != "" and World.is_unlocked(l["build"]):
				missing = l["build"]

	func out() -> Dictionary:
		return {"links": links, "text": text, "state": state, "missing": missing}


func water() -> Dictionary:
	var rep := Report.new()
	var recipe := recipe_for(WATER)
	var raw := _fluid_of(recipe)
	var made := makers(WATER)
	var pumps := diggers(raw) if raw != "" else []
	var pump := extractor_for(raw)
	var still := machine_for(WATER)
	var canteens := World.of_class("canteen")
	var stored := World.stock(WATER)
	var on_table := _count(canteens, [WATER])
	var fed := made.filter(func(b: Building) -> bool: return _has_source(b))
	var busy := made.filter(working)
	rep.links = [_piece("source", pump, pumps),
		_link("pipe", {"piece": "pipe"}, "Joined" if not fed.is_empty() else "None", fed if not fed.is_empty() else made, "", "Pipes", "Pipes"),
		_piece("maker", still, made),
		_link("stock", {"icon": "bottle"}, str(stored), _holders([WATER]), "", "Bottles in storage", "Bottles"),
		_piece("canteen", of_kind("canteen"), canteens, str(on_table) if not canteens.is_empty() else "0"),
		_link("crew", {"icon": "cup"}, "%d/day" % ceili(crew.needs.drinks_a_day()), [], "", "The crew drinks", "Drunk")]
	rep.links[1]["build"] = "pipe" if Defs.buildings.has("pipe") and fed.is_empty() else ""
	if made.is_empty():
		rep.links[1]["cell"] = null
	if made.is_empty() and pumps.is_empty():
		rep.links[1]["state"] = "off"
	_check_source(rep, "source", pump, pumps, "No water pump yet. Build one on the blue water marks.")
	if made.is_empty():
		rep.blame("maker", "bad", _absent(still, "Pumped water is not safe to drink. Build %s to bottle it." % _a(still)))
	if fed.is_empty() and not (pumps.is_empty() and made.is_empty()):
		if pumps.is_empty() or made.is_empty():
			rep.link("pipe")["state"] = "bad"
		else:
			rep.blame("pipe", "bad", "No pump is connected to the %s." % called(made[0].def_id))
	if not made.is_empty() and busy.is_empty() and not fed.is_empty():
		_idle(rep, "maker", fed[0], raw)
	_table(rep, "water", canteens, stored, on_table, "bottles")
	return rep.out()


func food() -> Dictionary:
	var rep := Report.new()
	var recipe := recipe_for(MEAL)
	var crop := ""
	for item in recipe.get("in", {}):
		if not World.is_fluid(item) and item != WATER:
			crop = item
			break
	var kitchens := makers(MEAL)
	var domes := makers(crop) if crop != "" else []
	var dome := machine_for(crop)
	var kitchen := machine_for(MEAL)
	var canteens := World.of_class("canteen")
	var stored := World.stock(MEAL)
	var on_table := _count(canteens, [MEAL, RATION])
	var rations := World.stock(RATION)
	rep.links = [_link("rations", {"item": RATION}, str(rations), _holders([RATION]), "", "Rations left", "Rations"),
		_piece("source", dome, domes), _piece("maker", kitchen, kitchens),
		_link("stock", {"item": MEAL}, str(stored), _holders([MEAL]), "", "Meals in storage", "Meals"),
		_piece("canteen", of_kind("canteen"), canteens, str(on_table) if not canteens.is_empty() else "0"),
		_link("crew", {"icon": "bowl"}, "%d/day" % ceili(crew.needs.meals_a_day()), [], "", "The crew eats", "Eaten")]
	# While there are enough rations a missing kitchen is no emergency.
	var pressing := "low" if crew.needs.scarce("food") == 0 else "bad"
	if rations <= 0:
		rep.links[0]["state"] = "low"
	var left: String = crew.needs.lasts((rations + _count(canteens, [RATION])) * crew.RATION_FOOD, crew.needs.meals_a_day())
	if domes.is_empty() or kitchens.is_empty():
		var first := dome if domes.is_empty() else kitchen
		if not World.is_unlocked(first) and crew.needs.scarce("food") == 0:
			rep.text = "Packed rations last %s. The goal %s brings fresh food." % [left, _goal_of(first)] if _goal_of(first) != "" else "Packed rations last %s." % left
	if domes.is_empty():
		rep.blame("source", pressing, _absent(dome, "Rations run out one day. Build %s to grow food." % _a(dome)))
	elif not domes.any(working):
		_idle(rep, "source", domes[0], _fluid_of(Defs.recipes.get(domes[0].recipe, recipe_for(crop))))
	if kitchens.is_empty():
		rep.blame("maker", pressing, _absent(kitchen, "Nobody eats raw crops. Build %s to cook them." % _a(kitchen)))
	elif not kitchens.any(working):
		_idle(rep, "maker", kitchens[0], _fluid_of(Defs.recipes.get(kitchens[0].recipe, recipe)))
	_table(rep, "food", canteens, stored + rations, on_table, "meals")
	return rep.out()


func _check_source(rep: Report, id: String, def_id: String, list: Array, why: String) -> void:
	if list.is_empty():
		rep.blame(id, "bad", _absent(def_id, why))


## Why a machine that stands does nothing. A full one is no trouble.
func _idle(rep: Report, id: String, b: Building, fluid: String) -> void:
	var n := called(b.def_id)
	var machines := Sim.sys("machines")
	var state: int = machines.state_of(b) if machines != null and machines.has_method("state_of") else -1
	if b.recipe == "":
		rep.blame(id, "bad", "The %s does not know what to make. Tap it to choose." % n)
	elif machines != null and state == machines.State.BLOCKED:
		# It has made more than fits: only a worry when the crew runs short all the same.
		var short: int = maxi(crew.needs.scarce("water"), crew.needs.scarce("food"))
		rep.link(id)["state"] = "ok" if short == 0 else "low"
	elif fluid != "" and int(b.inbuf.get(fluid, 0)) <= 0 and not _has_source(b):
		rep.blame(id, "bad", "No pump is connected to the %s." % n)
	else:
		var missing: Array = []
		for item in Defs.recipes[b.recipe]["in"]:
			if int(b.inbuf.get(item, 0)) < int(Defs.recipes[b.recipe]["in"][item]):
				missing.append(Words.many(item))
		rep.blame(id, "low", "The %s is waiting for %s." % [n, Words.list(missing)] if not missing.is_empty() else "The %s stands still." % n)


## The end of both chains: what is in storage, the canteen, and how long it lasts.
func _table(rep: Report, of: String, canteens: Array, stored: int, on_table: int, what: String) -> void:
	var item := WATER if of == "water" else MEAL
	var short: int = crew.needs.scarce(of)
	var a_day: float = crew.needs.drinks_a_day() if of == "water" else crew.needs.meals_a_day()
	if short == 2:
		rep.blame("stock", "bad", "Nothing to %s anywhere." % ("drink" if of == "water" else "eat"))
	elif short == 1:
		rep.link("stock")["state"] = "low"
	if canteens.is_empty():
		var id := of_kind("canteen")
		var pile: bool = a_day > 0.0 and stored > a_day * PILE_DAYS
		var making := not rep.links.any(func(l: Dictionary) -> bool: return l["id"] == "maker" and l["state"] == "bad")
		var why := "There is no canteen yet: the crew %s %s." % ["drinks" if of == "water" else "eats", _at()]
		if pile and World.is_unlocked(id):
			why = "%s are piling up in storage: build a canteen near where people work." % ("Bottles" if of == "water" else what.capitalize())
		elif making and of == "water" and stored > 0:
			why = "There is water but nobody has built a canteen yet: the crew drinks %s." % _at()
		if _blueprint_of(id) != null:
			why = "The canteen is still being built."
		rep.blame("canteen", "low", why)
	elif on_table == 0:
		rep.blame("canteen", "bad" if stored == 0 else "low",
			"The canteen is empty. Astronauts bring %s from storage soon." % what if stored > 0 else "The canteen is empty and so is storage.")
	if rep.text == "":
		var have: float = crew.supply(item) if of == "water" else crew.supply(MEAL) + crew.supply(RATION) * crew.RATION_FOOD
		var how: String = crew.needs.lasts(have, a_day)
		if short == 1:
			rep.state = "low"
			rep.text = "%s left: %s." % ["Water" if of == "water" else "Food", how]
		else:
			rep.text = "All is well. %s last %s." % ["Bottles" if of == "water" else "Supplies", how] if how != "" else "Nobody is here to %s." % ("drink" if of == "water" else "eat")


## Where they go without a canteen.
func _at() -> String:
	return "at the hub" if crew.needs.table() == "hub" else "from storage"


## Whatever holds some of these goods, the fullest first; the hub when nothing does.
static func _holders(items: Array) -> Array:
	var out: Array = []
	for c in World.STORAGE_CLASSES:
		for b in World.of_class(c):
			if _count([b], items) > 0:
				out.append(b)
	out.sort_custom(func(x: Building, y: Building) -> bool: return _count([x], items) > _count([y], items))
	return out if not out.is_empty() else World.of_class("hub")


static func _count(places: Array, items: Array) -> int:
	var n := 0
	for b in places:
		for i in items:
			n += int(b.inv.get(i, 0))
	return n
