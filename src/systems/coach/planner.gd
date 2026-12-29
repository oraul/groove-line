extends RefCounted
## Works out the one thing to do next to get an item, a building or a milestone. It follows the recipes
## from what is wanted down to the first link that is missing, so nothing here names an item or a machine.
##
## Every function returns a step (see make) or {} when nothing needs doing: the goods are on their way.

const Words := preload("res://src/systems/coach/words.gd")
const Facts := preload("res://src/systems/coach/facts.gd")
const Move := preload("res://src/systems/logistics/move.gd")
const NONE := Vector2i(-1, -1)
## Seconds a goal waits for one item before the advice is to make more of it.
const SHORT_FOR := 75.0
## The part of its time a machine must work for another one like it to be of use.
const BUSY := 0.6
## Seconds something has to be out of reach before that is a problem, and between two attempts at a belt.
const FAR_FOR := 30.0
const MOVE_AGAIN := 60.0
const TRIED := 120.0
## So many pieces in a machine are worth a store of their own.
const WAITING := 4
## How much further behind another part must be before the advice turns to it.
const STICK := 0.25
## More machines for one item than this are left to the player.
const MOST := 6

var f: Facts
## Items that a goal looked at in this round still needs -> how many are missing. A machine making one of them is
## not switched over, and no large part of them goes into more machines.
var claims: Dictionary = {}
## What has been holding up a goal: item -> [seconds, Sim.time last seen, how many make it].
var short: Dictionary = {}

## Building id -> [whether a belt can reach storage, Sim.time of the check].
var _ways: Dictionary = {}
## Goal -> the item it waited for last.
var _waited: Dictionary = {}
var _in_more: bool = false
var _in_bring: bool = false
## "building item" -> Sim.time since when the crew cannot carry it there, and when a belt for it was last tried.
var _far: Dictionary = {}
var _laid: Dictionary = {}
var _moved_at: float = -1e9
## Building id -> Sim.time since when its belt has been stuck.
var _stuck: Dictionary = {}
## "building item" -> id of the store beside it that a belt brings the item to.
var _ends: Dictionary = {}
## The same key -> when that belt was last asked for: one that brings nothing for long is given up.
var _lead: Dictionary = {}
## Lines looked for lately: "piece from to" -> [route, Sim.time, how many buildings stood].
var _routes: Dictionary = {}


func _init(facts: Facts) -> void:
	f = facts


## A step:
##   id, title, text, hint      what the card shows; id is "kind:thing", stable while the step lasts
##   target_cell                where to look on the map, or (-1, -1)
##   sheet                      the panel "Show me" opens: "build", "goals", "scan", "crew" or ""
##   def_id                     the piece to pick in the Build panel
##   building                   id of a building whose card "Show me" opens, 0 for none
##   item                       what the machine should be set to make, or what to scan for
##   ends                       belts and pipes: [cell of the first building, cell of the last]
##   tier, elevator             which page of Goals
##   act                        the player can do this now; false when it only takes time
##   blocked                    not possible at present, only an explanation
##   stuck                      blocked for good: what is needed for it needs itself, so something has to be given up
##   cap                        seconds after which an optional step gives up, 0 for never
static func make(id: String, title: String, text: String, more: Dictionary = {}) -> Dictionary:
	var s := {"id": id, "title": title, "text": text, "hint": "", "target_cell": NONE, "sheet": "", "def_id": "", "building": 0, "item": "",
		"ends": [], "tier": -1, "elevator": false, "act": true, "blocked": false, "stuck": false, "cap": 0.0, "urgent": false}
	s.merge(more, true)
	return s


static func usable(s: Dictionary) -> bool:
	return not s.is_empty() and not s["blocked"]


# ---------------------------------------------------------------- goals

## The next step towards having all of `cost` in storage. `why` names what it is for.
## `brought`: what is there already apart from storage, for the count in the hint.
func gather(cost: Dictionary, why: String, seen: Dictionary = {}, brought: Dictionary = {}) -> Dictionary:
	var least := 2.0
	var wait := {}
	var stuck := {}
	var queued := {}
	for item in cost:
		if f.have(item) < int(cost[item]):
			claims[item] = maxi(int(claims.get(item, 0)), int(cost[item]) - f.have(item))
	for item in cost:
		var need := int(cost[item])
		var got := f.have(item)
		if got >= need:
			continue
		var hint := "%s for %s: %d of %d" % [Words.cap(Words.many(item)), why, got + int(brought.get(item, 0)), need + int(brought.get(item, 0))]
		var s := source(item, need, seen)
		if usable(s):
			if s["hint"] == "":
				s["hint"] = hint
			return s
		if not s.is_empty():
			if stuck.is_empty() or s["stuck"]:
				stuck = s
		elif not f.is_supplied(item):
			queued = _wait_for(item, hint)
		else:
			var before := int(brought.get(item, 0))
			# The one it waited for last keeps its place unless another is clearly further behind.
			var share := float(got + before) / (need + before) - (STICK if item == _waited.get(why, "") else 0.0)
			if share < least:
				least = share
				wait = _wait_for(item, hint)
	if not wait.is_empty() and not stuck.get("stuck", false):
		_waited[why] = wait["id"].trim_prefix("wait:")
		var more := _more(wait["id"].trim_prefix("wait:"), wait["hint"])
		if usable(more):
			return more
	# Parts that will never come are more pressing than those that are being made.
	for w in ([stuck, wait, queued] if stuck.get("stuck", false) else [wait, stuck, queued]):
		if not w.is_empty():
			return w
	return {}


## When a goal has waited long for the same item: build another machine or miner for it.
func _more(item: String, hint: String) -> Dictionary:
	# Parts for the advice below are gathered through here again: once is enough.
	if _in_more:
		return {}
	_in_more = true
	var step := _more_of(_narrowest(item, 0), hint)
	_in_more = false
	return step


func _more_of(item: String, hint: String) -> Dictionary:
	var n: int = f.makers(item).size() + f.diggers(item).size()
	var s: Array = short.get(item, [0.0, Sim.time, n])
	var passed := Sim.time - float(s[1])
	if s[2] != n or passed < 0.0 or passed > 30.0:
		s = [0.0, Sim.time, n]
	short[item] = [float(s[0]) + (passed if s[2] == n and passed <= 30.0 else 0.0), Sim.time, n]
	if short[item][0] < SHORT_FOR or n == 0 or n >= MOST:
		return {}
	# Another machine does not help while the parts do not reach those there are.
	if f.makers(item).any(func(b: Building) -> bool: return Defs.recipes[b.recipe]["in"].keys().any(func(k: String) -> bool:
			return int(b.inbuf.get(k, 0)) < int(Defs.recipes[b.recipe]["in"][k]) and _apart(b, k))):
		return {}
	var clogged := _clogged(item)
	if clogged != null:
		# It is the carrying that is slow, and another machine would not change that.
		var away := _carry_off(clogged, item)
		if away.is_empty() or not away["act"]:
			return {}
		away["hint"] = hint
		return away
	var def_id := ""
	var spot := NONE
	if not f.makers(item).is_empty():
		var rid := f.recipe_for(item)
		var group: String = Defs.recipes[rid]["machine"] if rid != "" else f.makers(item)[0].def["machine"]
		var idle := func(b: Building) -> bool: return b.def.get("machine", "") == group and b.recipe == ""
		if f.site_where(idle) != null or f.built("machine").any(idle):
			return {}
		def_id = cheapest(Facts.machines_for(group)) if not Facts.machines_for(group).is_empty() else ""
		if def_id != "":
			spot = f.fed_spot(def_id, Vector2i(f.makers(item)[0].centre()), rid, Defs.recipes.get(rid, {}).get("in", {}).keys())
	else:
		if f.site_where(func(b: Building) -> bool: return b.cls() == "miner" and Facts.deposit_under(b) == item) != null:
			return {}
		for id in Facts.extractors_for(item):
			if f.can_order(Defs.buildings[id]["cost"]) and (def_id == "" or _rate(id) > _rate(def_id)):
				def_id = id
		if def_id != "":
			spot = f.deposit_spot(def_id, item)
	if def_id == "" or spot == NONE or not f.can_order(Defs.buildings[def_id]["cost"]):
		return {}
	# It must not set the goal back, or the advice goes round in circles.
	for part in Defs.buildings[def_id]["cost"]:
		if claims.has(part) and int(Defs.buildings[def_id]["cost"][part]) * 4 > int(claims[part]):
			return {}
	var step := place(def_id, "There %s not enough %s to go round." % [Words.is_are(item), Words.many(item)], spot, {}, "Build another " + Words.thing(def_id))
	step["hint"] = hint
	return step


## A machine or miner that has stopped because nobody takes its goods away, or null.
func _clogged(item: String) -> Building:
	for b in f.makers(item) + f.diggers(item):
		if not b.data.get("working", false) and int(b.outbuf.get(item, 0)) > 0 and Facts.open_port(b, "out", "belt") >= 0:
			return b
	return null


## A belt from there into storage, if one can be laid.
func _carry_off(b: Building, item: String) -> Dictionary:
	var belts := Facts.unlocked("belt")
	var router := Sim.sys("belts")
	if belts.is_empty() or router == null:
		return {}
	var why := "The crew cannot carry the %s fast enough." % Words.many(item)
	var to := f.belt_store(item, b.centre())
	if to == null:
		return belt_end(b, item, why)
	var s := link(belts[0], b, to, "Connect the %s and the %s" % [Words.thing(b.def_id), Words.thing(to.def_id)], why)
	if s["ends"].is_empty():
		return s
	# Looking for a way costs time, so the answer is kept for a while.
	if not _ways.has(b.id) or absf(Sim.time - float(_ways[b.id][1])) > (20.0 if _ways[b.id][0] else 120.0):
		_ways[b.id] = [not router.plan_route(belts[0], s["ends"][0], s["ends"][1], b.level).is_empty(), Sim.time]
	return s if _ways[b.id][0] else {}


## A storage near `from` for a belt with `item` to run into; {} when none is known yet.
func belt_end(from: Building, item: String, why: String) -> Dictionary:
	var defs := Facts.stores_for(item, true)
	if defs.is_empty():
		return {}
	var id := cheapest(defs)
	var site := f.site_where(func(b: Building) -> bool: return b.def_id == id)
	if site != null:
		return site_step(site)
	return place(id, why, f.free_spot(id, Vector2i(from.centre())), {}, "Build %s for the %s" % [Words.a_thing(id), Words.many(item)])


## Follows a slow item down to the one that is really scarce.
func _narrowest(item: String, depth: int) -> String:
	if depth > 8:
		return item
	for b in f.makers(item):
		# One that waits most of the time has too little to work with.
		if b.data.get("working", false) and float(b.data.get("share", 1.0)) > BUSY:
			return item
	for b in f.makers(item):
		var need: Dictionary = Defs.recipes[b.recipe]["in"]
		for i in need:
			if int(b.inbuf.get(i, 0)) < int(need[i]) and f.have(i) < int(need[i]) and (not f.makers(i).is_empty() or not f.diggers(i).is_empty()):
				return _narrowest(i, depth + 1)
	return item


## The product of a kind of machine that is needed most, or "".
func wanted_from(group: String) -> String:
	var best := ""
	for item in short:
		var rid := f.recipe_for(item)
		if absf(Sim.time - float(short[item][1])) > 5.0:
			continue
		if rid != "" and Defs.recipes[rid]["machine"] == group and (best == "" or short[item][0] > short[best][0]):
			best = item
	if best != "":
		return best
	# What the tower and the open milestones are made of.
	var progress := Sim.sys("progress")
	var goals: Array = []
	if progress != null:
		goals.append(progress.elevator_status()["wants"])
		if progress.collecting != "":
			goals.append(progress.missing(progress.collecting))
		for id in progress.available():
			goals.append(Defs.milestones[id].get("cost", {}))
	for cost in goals:
		for item in cost:
			best = _part_from(group, item, int(cost[item]), 0)
			if best != "":
				return best
	# Whatever storage has least of.
	for rid in World.unlocked_recipes:
		if Defs.recipes.get(rid, {}).get("machine", "") == group:
			var item: String = Defs.recipes[rid]["out"].keys()[0]
			if best == "" or f.have(item) < f.have(best):
				best = item
	return best


## `item`, or something it is made of, that is short and comes from this kind of machine. "" when nothing is.
func _part_from(group: String, item: String, need: int, depth: int) -> String:
	if depth > 6 or f.have(item) >= need:
		return ""
	var rid := f.recipe_for(item)
	if rid == "":
		return ""
	if Defs.recipes[rid]["machine"] == group:
		return item
	for i in Defs.recipes[rid]["in"]:
		var part := _part_from(group, i, maxi(int(Defs.recipes[rid]["in"][i]), 10), depth + 1)
		if part != "":
			return part
	return ""


## The milestone to go for first on the way to `item`: one that needs nothing unknown itself, or "".
func first_milestone(item: String) -> String:
	var id := milestone_for(item)
	for i in 8:
		var before := ""
		for part in Defs.milestones.get(id, {}).get("cost", {}):
			if before == "" and f.have(part) < int(Defs.milestones[id]["cost"][part]):
				before = milestone_for(part)
		if before == "" or before == id:
			break
		id = before
	return id


## The milestone that must come before `item` can be made at all, or "".
func milestone_for(item: String, depth: int = 0) -> String:
	if depth > 8 or not f.makers(item).is_empty():
		return ""
	var gives := func(m: Dictionary) -> bool:
		return m.get("recipes", []).any(func(r: String) -> bool: return Defs.recipes.get(r, {}).get("out", {}).has(item))
	var rid := f.recipe_for(item)
	if rid == "":
		return "" if Facts.is_raw(item) else milestone_where(gives)
	if Facts.machines_for(Defs.recipes[rid]["machine"]).is_empty():
		return milestone_where(func(m: Dictionary) -> bool:
			return m.get("buildings", []).any(func(b: String) -> bool: return Defs.buildings.get(b, {}).get("machine", "") == Defs.recipes[rid]["machine"]))
	for i in Defs.recipes[rid]["in"]:
		var id := milestone_for(i, depth + 1)
		if id != "":
			return id
	return ""


func _wait_for(item: String, hint: String) -> Dictionary:
	var from: Array = f.makers(item) + f.diggers(item)
	var many := Words.many(item)
	var at := NONE
	var text := "Something else has to be made first. After that it is the turn of the %s." % many
	if not from.is_empty():
		var best: Building = from[0]
		for b in from:
			if b.data.get("working", false):
				best = b
				break
		at = Vector2i(best.centre())
		var name := Words.thing(best.def_id)
		var machines := Sim.sys("machines")
		if best.data.get("working", false) or machines == null:
			text = "The %s is at work and the %s go%s to storage. Another %s would make it faster." % [name, many, "" if Words.is_are(item) == "are" else "es", name]
		elif _clogged(item) != null:
			text = "The %s is full and waits for the crew to carry the %s away.%s" % [name, many,
				"" if Facts.unlocked("belt").is_empty() else " A belt into a crate would be faster."]
		else:
			var why := String(machines.describe(best)).get_slice("\n", 0)
			# Between two rounds it says what it makes, which is no reason to have paused.
			text = "The %s is starting on the next %s." % [name, Defs.item_name(item).to_lower()] if why.begins_with("Making") \
					else "The %s has paused. %s" % [name, why]
	elif f.is_supplied(item):
		text = "The crew is bringing the %s to storage." % many
	return make("wait:" + item, "Collect " + many, text, {"hint": hint, "target_cell": at, "act": false})


## The next step towards a milestone: start it, make what is missing, or wait for the crew to bring it to the hub.
func milestone(id: String, seen: Dictionary = {}) -> Dictionary:
	var m: Dictionary = Defs.milestones[id]
	var progress := Sim.sys("progress")
	if progress == null or progress.collecting != id:
		var brings := Words.brings(id)
		return make("start:" + id, "Start %s" % m["name"],
			"Open Goals and tap Start on %s. %s" % [m["name"], "It unlocks %s." % brings if brings != "" else m.get("desc", "")],
			{"sheet": "goals", "tier": int(m["tier"]), "hint": "It is free" if m.get("cost", {}).is_empty() else ("Storage has all of it" if f.can_pay(m["cost"]) else "The crew brings the parts to the hub")})
	# What the crew has in hand is as good as there.
	var brought: Dictionary = progress.delivered(id)
	var left := {}
	for k in progress.missing(id):
		var more := int(m["cost"][k]) - int(brought.get(k, 0)) - int(f.carried.get(k, 0))
		if more > 0:
			left[k] = more
			brought[k] = int(m["cost"][k]) - more
	var s := gather(left, m["name"], seen, brought)
	if not s.is_empty():
		return s
	return make("deliver:" + id, "Parts for %s" % m["name"], "The crew carries the last parts to the hub. %s is reached when all are there." % m["name"],
		{"act": false, "target_cell": f.home(), "hint": "Building sites come first" if progress.held_back() else "Still to come: %s" % Words.amounts(progress.missing(id))})


## What to do about something that a later milestone unlocks.
func _locked(what: String, title: String, id: String, seen: Dictionary) -> Dictionary:
	if id == "":
		return make("locked:" + title, title, "%s cannot be made yet." % what, {"act": false, "blocked": true})
	var progress := Sim.sys("progress")
	var open: Array = progress.available() if progress != null else []
	var tier := int(Defs.milestones[id]["tier"])
	if not open.is_empty() and not open.has(id) and tier == 0:
		id = open[0]
	if open.has(id) and not seen.has("m" + id):
		seen["m" + id] = true
		var s := milestone(id, seen)
		if not s.is_empty():
			return s
	return make("locked:" + id, title, "%s with the milestone %s in tier %d. Until then, get by without." % [what, Words.milestone(id), tier],
		{"act": false, "blocked": true, "sheet": "goals", "tier": tier})


## The first milestone left that passes a test on its definition, or "".
static func milestone_where(test: Callable) -> String:
	for id in Defs.milestone_order:
		if not World.milestones_done.has(id) and test.call(Defs.milestones[id]):
			return id
	return ""


# ---------------------------------------------------------------- items

## The next step to get a supply of `item` going. {} when it is being made already.
## `seen` holds what was found for each item in this round, so the second machine that lacks an ore hears the same.
func source(item: String, need: int = 1, seen: Dictionary = {}) -> Dictionary:
	if not seen.has(item):
		# Whoever asks for it on the way to it goes round in a circle.
		seen[item] = make("circle:" + item, "No %s left" % Words.many(item),
			"Nobody can make %s yet. Remove something you do not need to get its parts back." % Words.many(item), {"act": false, "blocked": true, "stuck": true})
		seen[item] = _source(item, need, seen)
	return seen[item]


func _source(item: String, need: int, seen: Dictionary) -> Dictionary:
	var first := {}
	for b in f.makers(item):
		var s := _feed(b, seen)
		if s.is_empty():
			s = _empty(b, item)
		if s.is_empty():
			s = _jam(b, item)
		if s.is_empty():
			return {}
		if first.is_empty():
			first = s
	if first.is_empty():
		for b in f.diggers(item):
			var s := _empty(b, item)
			if s.is_empty():
				return {}
			if first.is_empty():
				first = s
	if not first.is_empty():
		return first
	var site := f.site_where(func(b: Building) -> bool:
		return b.cls() == "miner" and Facts.deposit_under(b) == item or Defs.recipes.get(b.recipe, {}).get("out", {}).has(item))
	if site != null:
		return site_step(site, seen)
	var rid := f.recipe_for(item)
	if rid != "":
		return _make_item(item, rid, seen)
	if Facts.is_raw(item):
		return _dig(item, need, seen)
	return _locked(Words.what_comes(item), "%s later" % Words.cap(Words.many(item)), milestone_where(func(m: Dictionary) -> bool:
		return m.get("recipes", []).any(func(r: String) -> bool: return Defs.recipes.get(r, {}).get("out", {}).has(item))), seen)


## All there is of an item lies in a store that the player keeps the crew out of.
func open_store(item: String) -> Dictionary:
	var b := f.shut_store(item)
	return make("open:%d" % b.id, "The crew needs the %s" % Words.many(item),
		"The %s %s in %s that is for belts only. Tap it and choose Crew and belts." % [Words.many(item), Words.is_are(item), Words.a_thing(b.def_id)],
		{"target_cell": Vector2i(b.centre()), "building": b.id})


## A store has room for an item, but the crew may not use it.
func let_in(b: Building, item: String) -> Dictionary:
	return make("open:%d" % b.id, "No place for the %s" % Words.many(item),
		"The marked %s has room for the %s, but it is for belts only. Tap it and choose Crew and belts." % [Words.thing(b.def_id), Words.many(item)],
		{"target_cell": Vector2i(b.centre()), "building": b.id})


## Parts for a piece are used up and more cannot be made without that very piece: take something down.
func salvage(item: String, need: int, def_id: String) -> Dictionary:
	var many := Words.many(item)
	var title := "Get %s for the %s" % [many, Words.thing(def_id)]
	if f.have(item) + f.coming_back(item) >= need and f.coming_back(item) > 0:
		return make("salvage:wait", title, "The crew takes down what you marked and brings the %s back." % many, {"act": false})
	var b := f.spare_piece(item, def_id)
	if b == null:
		return {}
	return make("salvage:%d" % b.id, title,
		("Too few %s, and nobody can make more yet. Use Remove on the marked %s to get its parts back." if b.built \
			else "Not enough %s for all your plans. Use Remove on the marked %s for now.") % [many, Words.thing(b.def_id)],
		{"target_cell": Vector2i(b.centre())})


## The same for the first of several parts that has something to be got from. {} when there is none.
func _salvage_any(cost: Dictionary, def_id: String) -> Dictionary:
	for item in cost:
		if f.have(item) < int(cost[item]) and not Facts.is_fluid(item):
			var s := salvage(item, int(cost[item]), def_id)
			if not s.is_empty():
				return s
	return {}


## What a machine with a recipe is short of.
func _feed(b: Building, seen: Dictionary) -> Dictionary:
	var need: Dictionary = Defs.recipes[b.recipe]["in"]
	for item in need:
		# The crew only brings goods from storage while an input has no belt, and not from far away.
		var near := not _apart(b, item)
		var by_hand := Facts.open_port(b, "in", "belt") >= 0 and int(f.free.get(item, 0)) >= int(need[item]) and near
		if Facts.open_port(b, "in", "belt") >= 0 and f.is_shut(item, int(need[item])):
			return open_store(item)
		if int(b.inbuf.get(item, 0)) >= int(need[item]) or by_hand:
			continue
		# A belt brings it from a store that is closed to the crew.
		if Facts.open_port(b, "in", "belt") < 0 and f.is_shut(item, int(need[item])):
			continue
		var s := source(item, int(need[item]), seen)
		if not s.is_empty():
			return s
		if Facts.is_fluid(item) and Facts.open_port(b, "in", "pipe") >= 0:
			return _pipe(item, b, seen)
		if not near:
			var way := bring(item, b, seen)
			if not way.is_empty():
				return way
	return {}


## Whether a machine has been out of the crew's reach of something it lacks for a while.
func _apart(b: Building, item: String) -> bool:
	var key := "%d %s" % [b.id, item]
	if Facts.is_fluid(item) or not Facts.short_way(b.recipe) or Facts.open_port(b, "in", "belt") < 0 or f.can_fetch(item, b):
		_far.erase(key)
		return false
	if not _far.has(key) or Sim.time < float(_far[key]):
		# With none in any store it is not the way that is too long.
		if f.have(item) < int(Defs.recipes[b.recipe]["in"][item]):
			return false
		_far[key] = Sim.time
	return Sim.time - float(_far[key]) >= FAR_FOR


## Whether no belt or pipe is joined to it.
static func _loose(b: Building) -> bool:
	var ports: Array = b.ports()
	for i in ports.size():
		var line := Sim.sys("pipes" if ports[i]["kind"] == "pipe" else "belts")
		if line != null and line.port_connected(b, i):
			return false
	return true


## A machine without any belt or pipe costs nothing to move to where its parts are. {} when it has to stay.
func _closer(b: Building, item: String) -> Dictionary:
	if not _loose(b) or not Move.can_lift(b)["ok"] or absf(Sim.time - _moved_at) < MOVE_AGAIN:
		return {}
	var spot := f.better_spot(b)
	if spot == NONE or not Move.check(b, spot, 0, 0)["ok"]:
		return {}
	return make("move:%d" % b.id, "Move the %s closer" % Words.thing(b.def_id),
		"The %s %s too far away to carry. Tap the %s, then Move, and put it on the marked spot." % [Words.many(item), Words.is_are(item), Words.thing(b.def_id)],
		{"target_cell": spot, "building": b.id, "def_id": b.def_id, "lift": true})


## Something was moved: the same is not asked for again right away.
func moved() -> void:
	_moved_at = Sim.time


## Goods for `to` come from too far away to be carried: a belt from what digs them, or for other goods a belt to a
## store beside it, from which the crew can go on. {} when there is no way or it is being tried.
func bring(item: String, to: Building, seen: Dictionary) -> Dictionary:
	var way := _closer(to, item)
	if not way.is_empty():
		return way
	var belts := Facts.unlocked("belt")
	var key := "%d %s" % [to.id, item]
	# While the crew lays a belt there is time for something else.
	if belts.is_empty() or _in_bring or f.site_where(func(b: Building) -> bool: return b.cls() == "belt") != null or absf(Sim.time - float(_laid.get(key, -1e9))) < TRIED:
		return {}
	var open := func(b: Building) -> bool: return b != to and Facts.open_port(b, "out", "belt") >= 0
	var from: Array = f.diggers(item).filter(open)
	var ore := not from.is_empty()
	if not ore:
		# A machine that stands still has nothing to send, a store with a pile of it has.
		from = f.makers(item).filter(func(b: Building) -> bool: return open.call(b) and (b.data.get("working", false) or not b.outbuf.is_empty()))
	if from.is_empty():
		from = f.built("storage").filter(func(b: Building) -> bool: return open.call(b) and int(b.inv.get(item, 0)) > 0)
	if from.is_empty() and not ore:
		from = f.makers(item).filter(open)
	# A store that has got its belt already: the goods are coming.
	var fed: Building = World.buildings.get(_ends.get(key, 0))
	if from.is_empty() or fed != null and Facts.open_port(fed, "in", "belt") < 0 and (int(fed.inv.get(item, 0)) > 0 or absf(Sim.time - float(_lead.get(key, -1e9))) < TRIED * 2.0):
		return {}
	from.sort_custom(func(x: Building, y: Building) -> bool:
		return x.centre().distance_squared_to(to.centre()) < y.centre().distance_squared_to(to.centre()))
	var many := Words.many(item)
	var why := "The crew does not carry the %s as far as the %s." % [many, Words.thing(to.def_id)]
	var end := to
	if not ore:
		end = f.belt_store(item, to.centre())
		if end == null or from.has(end) or end.centre().distance_to(to.centre()) > Facts.NEAR:
			return belt_end(to, item, why)
	# Parts for the belt may lead here again.
	_in_bring = true
	var out := {}
	for b in from.slice(0, 3):
		var s := link(belts[0], b, end, "Bring the %s to the %s" % [many, Words.thing(to.def_id)], why, seen)
		if not s["blocked"]:
			out = s
			_ends[key] = end.id if end != to else 0
			_lead[key] = Sim.time
			break
	_in_bring = false
	if out.is_empty():
		_laid[key] = Sim.time
	return out


## A machine that cannot go on because its belt ends in a store that has no room left: the crew has to carry again.
func _jam(b: Building, item: String) -> Dictionary:
	if Facts.is_fluid(item) or int(b.outbuf.get(item, 0)) <= 0 or b.data.get("working", false) or Facts.open_port(b, "out", "belt") >= 0:
		_stuck.erase(b.id)
		return {}
	var first := NONE
	var end: Building = null
	for port in b.ports():
		if port["io"] == "out" and port["kind"] == "belt":
			first = port["to"]
			end = World.object_at(first, b.level)
			var at: Vector2i = first
			for i in 200:
				if end == null or end.cls() != "belt":
					break
				at += Iso.DIRS[end.facing]
				end = World.object_at(at, b.level)
	# In a store shared with other goods there is a little room now and then, which does not help.
	if end == null or end.cls() != "storage" or World.room_in(end, item) > end.def["capacity"] / 10:
		_stuck.erase(b.id)
		return {}
	if not _stuck.has(b.id) or Sim.time < float(_stuck[b.id]):
		_stuck[b.id] = Sim.time
	if Sim.time - float(_stuck[b.id]) < FAR_FOR:
		return {}
	return make("jam:%d" % b.id, "The %s cannot get rid of its %s" % [Words.thing(b.def_id), Words.many(item)],
		"The %s at the end of its belt is full. Use Remove on the marked piece, and the crew carries them." % Words.thing(end.def_id),
		{"target_cell": first})


## Goods wait in a machine or miner because no store is close enough to carry them to: build one beside it.
func _empty(b: Building, item: String) -> Dictionary:
	if Facts.is_fluid(item) or not Facts.short_way(b.recipe) or Facts.reach().vital(item) or int(b.outbuf.get(item, 0)) < WAITING \
			or Facts.open_port(b, "out", "belt") < 0 or not f.stores_by(b, item).is_empty():
		return {}
	var here := func(s: Building) -> bool: return s.cls() == "storage" and s.centre().distance_to(b.centre()) <= Facts.NEAR
	var site := f.site_where(here)
	if site != null:
		return {}
	var closed := f.closed_with_room(item, b.centre(), Facts.NEAR)
	if closed != null:
		return let_in(closed, item)
	var defs := Facts.stores_for(item)
	if defs.is_empty():
		return {}
	var id := cheapest(defs)
	if f.built("storage").any(here):
		# A small one is there and full.
		for d in defs:
			if f.can_pay(Defs.buildings[d]["cost"]):
				id = d
	return place(id, "No store with room is close enough to carry the %s to." % Words.many(item), f.free_spot(id, Vector2i(b.centre()), 2), {},
		"Build %s for the %s" % [Words.a_thing(id), Words.many(item)])


func _make_item(item: String, rid: String, seen: Dictionary) -> Dictionary:
	var r: Dictionary = Defs.recipes[rid]
	var group: String = r["machine"]
	if Facts.unlocked("pipe").is_empty():
		for i in r["in"]:
			if Facts.is_fluid(i):
				return _no_pipes(i, seen)
	var near := NONE
	for i in r["in"]:
		if f.have(i) < int(r["in"][i]):
			var s := source(i, int(r["in"][i]), seen)
			if not s.is_empty():
				return s
		for d in f.diggers(i) + f.makers(i):
			near = Vector2i(d.centre())
	var other: Building = null
	for b in f.built("machine"):
		if b.def.get("machine", "") == group and _within(b, rid):
			if b.recipe == "":
				return choose(b, item)
			other = b
	var site := f.site_where(func(b: Building) -> bool: return b.def.get("machine", "") == group and b.recipe == "")
	if site != null:
		return site_step(site, seen)
	var defs := Facts.machines_for(group)
	if defs.is_empty():
		var next := milestone_where(func(m: Dictionary) -> bool:
			return m.get("buildings", []).any(func(b: String) -> bool: return Defs.buildings.get(b, {}).get("machine", "") == group))
		return _locked("The machine for %s comes" % Words.many(item), "%s later" % Words.cap(Words.many(item)), next, seen)
	var def_id := cheapest(defs)
	# Hand work needs only one bench: change what it makes. The same when a second machine is out of reach.
	if other != null and (float(other.def.get("power", 0.0)) <= 0.0 or not f.can_order(Defs.buildings[def_id]["cost"])):
		var now: Dictionary = Defs.recipes[other.recipe]["out"]
		# It is busy with something else that is needed: one after the other.
		return {} if now.keys().any(func(k: String) -> bool: return claims.has(k)) else choose(other, item)
	return place(def_id, Words.made(rid, item), f.fed_spot(def_id, near if near != NONE else f.home(), rid, r["in"].keys()), seen,
		"Build %s" % (Words.a_thing(def_id) if other == null else "another " + Words.thing(def_id)))


## Whether a machine that stands already can be given what a recipe takes: it is in reach, or the machine can be moved.
func _within(b: Building, rid: String) -> bool:
	if not Facts.short_way(rid) or _loose(b):
		return true
	return Defs.recipes[rid]["in"].keys().all(func(i: String) -> bool:
		if Facts.is_fluid(i) or Facts.open_port(b, "in", "belt") < 0:
			return true
		var from: Array = f.holders(i) + f.givers(i)
		return from.is_empty() or from.any(func(g: Building) -> bool: return Facts._close(g.centre(), b.centre())))


## The first of several definitions that can be paid for, else the first.
func cheapest(defs: Array) -> String:
	for id in defs:
		if f.can_order(Defs.buildings[id]["cost"]):
			return id
	return defs[0]


func choose(b: Building, item: String = "") -> Dictionary:
	if item == "":
		item = wanted_from(b.def.get("machine", ""))
	var what := Words.many(item) if item != "" else "what to make"
	return make("recipe:" + (item if item != "" else b.def_id), "Set the %s to %s" % [Words.thing(b.def_id), what] if item != "" else "Choose what the %s makes" % Words.thing(b.def_id),
		"Tap the %s on the map%s and choose %s. It starts as soon as it has what it needs." % [Words.thing(b.def_id), "" if b.recipe == "" else ", then Change,", what],
		{"target_cell": Vector2i(b.centre()), "building": b.id, "item": item})


# ---------------------------------------------------------------- raw materials

func _dig(item: String, _need: int, seen: Dictionary) -> Dictionary:
	var defs := Facts.extractors_for(item)
	if defs.is_empty():
		return _locked("The way to get %s comes" % Words.many(item), "%s later" % Words.cap(Words.many(item)), milestone_where(func(m: Dictionary) -> bool:
			return m.get("buildings", []).any(func(b: String) -> bool: return Defs.buildings.get(b, {}).get("needs_deposit", []).has(item))), seen)
	# The fastest one that can be paid for.
	var def_id := ""
	for id in defs:
		if f.can_order(Defs.buildings[id]["cost"]) and (def_id == "" or _rate(id) > _rate(def_id)):
			def_id = id
	if def_id == "":
		def_id = defs[0]
	var spot := f.deposit_spot(def_id, item)
	if spot != NONE:
		return place(def_id, _on_ore(item), spot, seen)
	return find(item, seen)


static func _on_ore(item: String) -> String:
	return "%s from the ground." % Words.what_comes(item)


static func _rate(def_id: String) -> float:
	return float(Defs.buildings[def_id]["params"].get("rate", 0.0))


## Places an extractor on a deposit of `item`, whatever is there already.
func place_on(def_id: String, item: String) -> Dictionary:
	var spot := f.deposit_spot(def_id, item)
	return find(item, {}) if spot == NONE else place(def_id, _on_ore(item), spot, {})


## No deposit is in sight: scan for one, or walk to one that a scan has shown.
func find(item: String, seen: Dictionary) -> Dictionary:
	var many := Words.many(item)
	var hidden := f.shaded_deposit(item)
	if hidden != NONE:
		return make("walk:" + item, "Send someone to the %s" % many,
			"A scan found %s in the shadow. Tap an astronaut, then Go here, and send them there." % many, {"target_cell": hidden})
	var explore := Sim.sys("explore")
	var can: Array = explore.scannable() if explore != null else []
	if can.has(item):
		return make("scan:" + item, "Find %s" % many,
			"Open Scan and choose %s. If nothing turns up, send an astronaut further out and scan again there." % many, {"sheet": "scan", "item": item})
	var next := ""
	if explore != null and not can.is_empty():
		for i in Defs.biomes.size():
			if Defs.biomes[i].get("resources", {}).has(item) and i < explore.BIOME_FLAGS.size():
				var flag: String = explore.BIOME_FLAGS[i]
				next = milestone_where(func(m: Dictionary) -> bool: return m.get("flags", []).has(flag))
				break
	else:
		next = milestone_where(func(m: Dictionary) -> bool: return m.get("flags", []).has("scanner"))
	return _locked("The way to find %s comes" % many, "Find %s" % many, next, seen)


# ---------------------------------------------------------------- building

## Place a piece. If its parts are missing, get those first.
func place(def_id: String, because: String, spot: Vector2i, seen: Dictionary, title: String = "") -> Dictionary:
	var def: Dictionary = Defs.buildings[def_id]
	if not f.can_order(def["cost"]):
		var parts := gather(def["cost"], Words.a_thing(def_id), seen)
		if parts.get("stuck", false):
			var back := _salvage_any(def["cost"], def_id)
			if not back.is_empty():
				return back
		if not parts.is_empty():
			if parts["id"].begins_with("wait:"):
				parts["title"] = "Save up for %s" % Words.a_thing(def_id)
			return parts
	var where := "near the hub"
	if def.has("needs_deposit") or def["class"] == "storage":
		where = "on the marked spot"
	return make("place:" + def_id, title if title != "" else "Build %s" % Words.a_thing(def_id),
		"%s Open Build, choose the %s and place it %s." % [because, Words.thing(def_id), where],
		{"sheet": "build", "def_id": def_id, "target_cell": spot})


## Makes sure one piece of this kind stands: {} once it does.
func ensure(def_id: String, because: String, spot: Vector2i, title: String = "") -> Dictionary:
	if f.has_built(def_id):
		return {}
	var site := f.site_where(func(b: Building) -> bool: return b.def_id == def_id)
	if site != null:
		return site_step(site, {})
	return place(def_id, because, spot, {}, title)


## A blueprint: say what the crew is doing, or get the parts it lacks.
func site_step(b: Building, seen: Dictionary = {}) -> Dictionary:
	var lost := {}
	for item in b.wants:
		if not f.is_supplied(item):
			var s := source(item, int(b.wants[item]), seen)
			if not s.is_empty():
				s = s.duplicate()
				s["hint"] = "The %s waits for %s" % [Words.thing(b.def_id), Words.amount(item, int(b.wants[item]))]
			if usable(s):
				return s
			if not s.is_empty() and lost.is_empty():
				lost = salvage(item, int(b.wants[item]), b.def_id) if s["stuck"] else {}
				if lost.is_empty():
					lost = make("parts:" + b.def_id, "The %s waits for %s" % [Words.thing(b.def_id), Words.many(item)],
						"Nobody can make %s yet. Remove something you do not need to get its parts back." % Words.many(item),
						{"target_cell": Vector2i(b.centre()), "act": false, "blocked": true, "stuck": s["stuck"]})
				lost["hint"] = s["hint"]
	if not lost.is_empty():
		return lost
	var crew := Sim.sys("crew")
	if f.cut_off(b):
		return make("reach:%d" % b.id, "Nobody can get to the %s" % Words.thing(b.def_id),
			"The crew finds no way to the marked plan. Clear one, or move the plan to open ground.", {"target_cell": Vector2i(b.centre()), "building": b.id})
	return make("build:" + b.def_id, "The crew is building %s" % Words.a_thing(b.def_id),
		"The crew carries the parts over and puts it together on its own.",
		{"hint": crew.site_status(b).trim_suffix(".") if crew != null and crew.has_method("site_status") else "",
			"target_cell": Vector2i(b.centre()), "act": false})


# ---------------------------------------------------------------- belts and pipes

func _no_pipes(item: String, seen: Dictionary) -> Dictionary:
	return _locked("%s flows through pipes, and pipes come" % Words.cap(Words.many(item)), "Pipes come later", milestone_where(func(m: Dictionary) -> bool:
		return m.get("buildings", []).any(func(b: String) -> bool: return Defs.buildings.get(b, {}).get("class", "") == "pipe")), seen)


func _pipe(item: String, to: Building, seen: Dictionary) -> Dictionary:
	var defs := Facts.unlocked("pipe")
	if defs.is_empty():
		return _no_pipes(item, seen)
	for from in f.diggers(item) + f.makers(item):
		if Facts.has_port(from, "out", "pipe"):
			return link(defs[0], from, to, "Lay a pipe to the %s" % Words.thing(to.def_id),
				"%s only flows through pipes." % Words.cap(Words.many(item)), seen)
	return {}


## Lay a line of belts or pipes from one building to another.
func link(def_id: String, from: Building, to: Building, title: String, because: String, seen: Dictionary = {}) -> Dictionary:
	var kind := "pipe" if Defs.buildings[def_id]["class"] == "pipe" else "belt"
	var site := f.site_where(func(b: Building) -> bool: return b.cls() == kind)
	if site != null:
		var s := site_step(site, seen)
		s["id"] = "build:" + def_id
		return s
	# Parts for the whole line, or it may never be finished: once a belt is attached to a machine the crew
	# stops carrying its goods, and those may be the very parts the rest of the line waits for.
	var far := (from.centre() - to.centre()).abs()
	var cost := {}
	for item in Defs.buildings[def_id]["cost"]:
		cost[item] = int(Defs.buildings[def_id]["cost"][item]) * (int(far.x + far.y) + 3)
	if not f.can_pay(cost):
		var parts := gather(cost, "the " + Words.thing(def_id), seen)
		if not parts.is_empty():
			if parts["id"].begins_with("wait:"):
				parts["title"] = "Save up for a line of %ss" % Words.thing(def_id)
			return parts
	var route := _route(def_id, from, to)
	if route.is_empty():
		return make("noway:%d:%d" % [from.id, to.id], "No way for a %s" % Words.thing(def_id),
			"No %s fits between the %s and the %s. Move the %s to open ground." % [
				Words.thing(def_id), Words.thing(from.def_id), Words.thing(to.def_id), Words.thing(to.def_id)],
			{"target_cell": Vector2i(to.centre()), "building": to.id, "act": false, "blocked": kind == "belt"})
	# Tapping the buildings themselves lets the route meet their ports the right way round. One whose side is
	# taken by a pipe already is joined at that pipe.
	var ends := [_end(from, "out", kind, route[0]["cell"]), _end(to, "in", kind, route[-1]["cell"])]
	var names := []
	for i in 2:
		var b: Building = [from, to][i]
		var side := " (its %s side)" % ["orange", "blue"][i]
		names.append("the %s%s" % [Words.thing(b.def_id), side] if World.object_at(ends[i]) == b else "the marked pipe that comes from the %s" % Words.thing(b.def_id))
	return make("link:" + def_id, title,
		"%s Open Build, choose the %s, tap %s and then %s." % [because, Words.thing(def_id), names[0], names[1]],
		{"sheet": "build", "def_id": def_id, "ends": ends, "target_cell": ends[0]})


## The line between two buildings. Looking for a way costs time, so the answer is kept for a while.
func _route(def_id: String, from: Building, to: Building) -> Array:
	var router := Sim.sys("belts")
	if router == null:
		return []
	var key := "%s %d %d" % [def_id, from.id, to.id]
	var old: Array = _routes.get(key, [])
	if old.is_empty() or absf(Sim.time - float(old[1])) > 5.0 or old[2] != World.buildings.size():
		old = [router.plan_route(def_id, Vector2i(from.centre()), Vector2i(to.centre()), from.level), Sim.time, World.buildings.size()]
		_routes[key] = old
	return old[0]


## Where to tap for one end of a line whose last piece lies on `at`.
static func _end(b: Building, io: String, kind: String, at: Vector2i) -> Vector2i:
	var pipes := Sim.sys("pipes")
	if kind == "pipe" and pipes != null and not b.ports().any(func(p: Dictionary) -> bool: return p["kind"] == "pipe" and p["to"] == at):
		for pipe: Building in pipes.network_at(b, io):
			if (pipe.cell - at).length_squared() == 1:
				return pipe.cell
	return Vector2i(b.centre())
