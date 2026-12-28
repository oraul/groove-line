extends RefCounted
## Puts one piece in the place of another without tearing anything down: a splitter or merger into a belt, a
## better belt over a belt, a better miner over a miner, a junction box into a cable. What rides on it, the recipe, the direction and the
## contents stay. A swap is done at once, and storage pays the difference in cost.

const Words := preload("res://src/systems/production/words.gd")
const JUNCTIONS := ["splitter", "merger", "smart_splitter"]
const BOXES := ["pole", "switch"]


## Whether `def_id` can take the place of `old`. A reason comes back only when the player clearly meant a swap.
static func check(def_id: String, old: Building) -> Dictionary:
	var no := {"ok": false, "reason": ""}
	var def: Dictionary = Defs.buildings.get(def_id, {})
	if old == null or def.is_empty() or old.def_id == def_id or old.size() != def["size"]:
		return no
	var cls: String = def.get("class", "")
	var was := old.cls()
	if cls == "belt" and was == "belt" or cls == "miner" and was == "miner":
		var key := "speed" if cls == "belt" else "rate"
		if float(def["params"].get(key, 1.0)) <= float(old.def["params"].get(key, 1.0)):
			return {"ok": false, "reason": "The %s here is better." % Words.lower_first(old.def["name"])}
		if cls == "miner":
			var item: String = _dug(old)
			if item == "" or not def["needs_deposit"].has(item):
				return {"ok": false, "reason": "It cannot dig what is here."}
	elif JUNCTIONS.has(cls) and (was == "belt" or JUNCTIONS.has(was)):
		if cls != "merger" and was != "splitter" and was != "smart_splitter" and feeds(old).size() > 1:
			return {"ok": false, "reason": "Several belts join here. Pick a straight piece of belt."}
	elif BOXES.has(cls) and was == "cable":
		if World.object_at(old.cell) != null:
			return {"ok": false, "reason": "Something lies above the cable here. Pick an open piece of it."}
	elif not (BOXES.has(cls) and BOXES.has(was)):
		return no
	if old.remove_marked:
		return {"ok": false, "reason": "This one is being taken down."}
	return {"ok": true, "reason": ""}


static func _dug(b: Building) -> String:
	if b.data.get("item", "") != "":
		return b.data["item"]
	return String(World.deposits.get(b.cell, {}).get("item", ""))


## Map directions in which belts and machines send goods into a belt piece.
static func feeds(b: Building) -> Array:
	var belts := Sim.sys("belts")
	return belts.fed_from(b) if belts != null and belts.has_method("fed_from") else []


## The direction the new piece faces: as before. Only a splitter in a bend looks the way the goods arrive, as
## it takes them from behind; the old way on is then one of its sides.
static func facing(def_id: String, old: Building) -> int:
	if old.cls() == "belt" and Defs.buildings[def_id]["class"] in ["splitter", "smart_splitter"]:
		var from := feeds(old)
		if from.size() == 1:
			return from[0]
	return old.facing


## What storage pays for a list of swaps, [[def_id, old], ...]: {item: n}, less than nothing for what comes back.
## The place of a plan is taken by a plan, which the crew supplies as usual.
static func price(list: Array) -> Dictionary:
	var out := {}
	for s in list:
		if not s[1].built:
			continue
		var cost: Dictionary = Defs.buildings[s[0]]["cost"]
		for k in cost:
			out[k] = int(out.get(k, 0)) + int(cost[k])
		for k in s[1].def["cost"]:
			out[k] = int(out.get(k, 0)) - int(s[1].def["cost"][k])
	return out


## "It takes 3 more iron plates.", or "" when storage can pay.
static func short_of(list: Array) -> String:
	var parts: Array = []
	var cost := price(list)
	for k in cost:
		var left := int(cost[k]) - World.stock(k)
		if int(cost[k]) > 0 and left > 0:
			parts.append("%d more %s" % [left, Words.many(k)])
	return "" if parts.is_empty() else "It takes %s." % Words.list(parts)


## Swaps every pair of the list and pays for it. Returns the new buildings, none when storage cannot pay.
static func apply(list: Array) -> Array:
	if list.is_empty() or short_of(list) != "":
		return []
	var cost := price(list)
	var pay := {}
	for k in cost:
		if int(cost[k]) > 0:
			pay[k] = cost[k]
	World.stock_take(pay)
	var out: Array = []
	for s in list:
		var b := _one(s[0], s[1])
		if b != null:
			out.append(b)
	for k in cost:
		if int(cost[k]) < 0:
			World.refund(k, -int(cost[k]), list[0][1].cell)
	return out


static func _one(def_id: String, old: Building) -> Building:
	var way := facing(def_id, old)
	if old.cls() == "cable":
		# What it was joined to means nothing to a box.
		old.data = {}
	var keep := {"data": old.data, "inv": old.inv, "inbuf": old.inbuf, "outbuf": old.outbuf}
	var recipe := old.recipe
	# Taken out first, so that leaving gives nothing back.
	for k in keep:
		old.set(k, {})
	var given := old.delivered
	old.delivered = {}
	World.remove(old, false)
	var b := World.place(def_id, old.cell, way, old.level)
	for k in given:
		World.refund(k, int(given[k]), old.cell)
	if b == null:
		return null
	for k in keep:
		b.set(k, keep[k])
	b.recipe = recipe
	if old.built:
		World.finish(b)
	return b
