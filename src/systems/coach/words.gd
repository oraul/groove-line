extends RefCounted
## Short sentences about items, machines and milestones.

const Words := preload("res://src/systems/production/words.gd")
const NUMBERS := ["no", "one", "two", "three", "four"]


## "iron plates", "drinking water"
static func many(item: String) -> String:
	return Words.many(item)


## "3 iron plates", "1 bell", "10 iron ore"
static func amount(item: String, n: int) -> String:
	return "%d %s" % [n, Words.lower_first(Defs.item_name(item)) if n == 1 else many(item)]


static func amounts(d: Dictionary, most: int = 3) -> String:
	var parts: Array = []
	for k in d:
		parts.append(amount(k, int(d[k])))
	return shorten(parts, most)


static func shorten(parts: Array, most: int = 3) -> String:
	if parts.size() > most:
		return ", ".join(parts.slice(0, most)) + " and more"
	return Words.list(parts)


static func cap(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


## A building's name inside a sentence: "smelter".
static func thing(def_id: String) -> String:
	return Words.lower_first(Defs.buildings.get(def_id, {}).get("name", def_id))


## "a smelter", "an assembler"
static func a_thing(def_id: String) -> String:
	var n := thing(def_id)
	return ("an " if "aeiou".contains(n.left(1)) else "a ") + n


## Whether the name from many() needs "are".
static func _plural(item: String) -> bool:
	return many(item).ends_with("s")


static func is_are(item: String) -> String:
	return "are" if _plural(item) else "is"


static func them(item: String) -> String:
	return "them" if _plural(item) else "it"


static func what_comes(item: String) -> String:
	return "%s %s" % [cap(many(item)), "come" if _plural(item) else "comes"]


## "Iron ingots are made in the smelter from iron ore."
static func made(recipe_id: String, item: String) -> String:
	var r: Dictionary = Defs.recipes[recipe_id]
	var where := ""
	for id in Defs.buildings:
		if Defs.buildings[id].get("machine", "") == r["machine"] and (where == "" or World.is_unlocked(id) and not World.is_unlocked(where)):
			where = id
	return "%s %s made in the %s from %s." % [cap(many(item)), is_are(item), thing(where), Words.list(r["in"].keys().map(many))]


static func milestone(id: String) -> String:
	return Defs.milestones.get(id, {}).get("name", id)


## What a milestone brings: "the miner and smelter".
static func brings(id: String, most: int = 3) -> String:
	var m: Dictionary = Defs.milestones.get(id, {})
	var parts: Array = []
	for b in m.get("buildings", []):
		parts.append(thing(b))
	if parts.is_empty():
		for r in m.get("recipes", []):
			for item in Defs.recipes.get(r, {}).get("out", {}):
				if not parts.has(many(item)):
					parts.append(many(item))
		return shorten(parts, most)
	return "" if parts.is_empty() else "the " + shorten(parts, most)
