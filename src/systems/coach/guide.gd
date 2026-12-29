extends RefCounted
## Chooses the current step: tier 0 as a lesson, then whatever the elevator and the milestones need next.
## Everything is worked out from the state of the colony, so it does not matter in which order things
## were done or whether a save was just loaded.

const Planner := preload("res://src/systems/coach/planner.gd")
const Facts := preload("res://src/systems/coach/facts.gd")
const Words := preload("res://src/systems/coach/words.gd")
const Cables := preload("res://src/systems/coach/cables.gd")
const NONE := Vector2i(-1, -1)

## Pieces worth trying once they are unlocked: class -> [title, text]. Offered for LESSON seconds.
const TRY := {
	"splitter": ["Share a belt", "A splitter feeds up to three machines from one belt. Open Build, choose it and tap the marked belt."],
	"dish": ["Look further", "A satellite dish lifts the shadow far around it. Build one near the edge of what you can see."],
	"radar": ["Find far deposits", "A radar tower finds deposits far away. Build one and lead a cable to it."],
	"medbay": ["Prepare for accidents", "The hurt get well fast in a medical bay. Build one near the hub."],
	"station": ["Try a train", "Trains bring goods from far away. Build one station at the mine and one at home."],
}
const LESSON := 120.0
## Days of food for everyone below which growing more becomes the next step.
const FOOD_SOON := 6.0

var f: Facts
var p: Planner
var cables: Cables
## Step id -> seconds it has been on the card. Kept by the coach and saved.
var shown: Dictionary = {}
## Things that leave no trace in the world, such as a scan. Saved.
var did: Dictionary = {}


func _init(facts: Facts, planner: Planner, about_power: Cables) -> void:
	f = facts
	p = planner
	cables = about_power


func next() -> Dictionary:
	var progress := Sim.sys("progress")
	if progress == null or Defs.milestone_order.is_empty():
		return {}
	# A still without its pipe makes nothing, and later on something else may stand in the way of the pipe.
	for b in f.makers("drinking_water"):
		if Facts.open_port(b, "in", "pipe") >= 0:
			var pipe := p.source("drinking_water")
			if Planner.usable(pipe) and pipe["id"] == "link:pipe":
				return _water_words(pipe)
	var open: Array = progress.available()
	if not open.is_empty() and int(Defs.milestones[open[0]]["tier"]) == 0:
		return _landing(open[0])
	return _advise(progress, open)


func _fresh(s: Dictionary) -> bool:
	return Planner.usable(s) and (s["cap"] <= 0.0 or float(shown.get(s["id"], 0.0)) < s["cap"])


# ---------------------------------------------------------------- tier 0

func _landing(next_id: String) -> Dictionary:
	var at: int = Defs.milestone_order.find(next_id)
	# First things first: from then on the crew brings the parts to the hub while the lesson goes on.
	if Sim.sys("progress").collecting != next_id:
		return p.milestone(next_id)
	if at > 0:
		var s := _lesson(Defs.milestone_order[at - 1], next_id)
		if _fresh(s):
			return s
	return p.milestone(next_id)


## What the milestone just reached wants the player to try before moving on.
func _lesson(id: String, next_id: String) -> Dictionary:
	var m: Dictionary = Defs.milestones[id]
	var new_miner := ""
	for b in m.get("buildings", []):
		var def: Dictionary = Defs.buildings.get(b, {})
		if def.get("class", "") == "miner" and _solid_ore(def) != "" and not def["cost"].is_empty():
			new_miner = b
	if m.get("flags", []).has("scanner") and not did.has("scan") and (new_miner == "" or not f.has_built(new_miner)):
		return Planner.make("scan", "Look for ore",
			"Dots on the ground are ore: brown is iron, orange is copper. To find more, open Scan and choose %s." % Words.many(_ore_for(next_id)), {"sheet": "scan", "item": _ore_for(next_id)})
	for b in m.get("buildings", []):
		var def: Dictionary = Defs.buildings.get(b, {})
		var s := {}
		match def.get("class", ""):
			"miner":
				if b == new_miner:
					var item := _ore_for(next_id)
					if not def["needs_deposit"].has(item):
						item = _solid_ore(def)
					if f.has_built(b):
						continue
					var site := f.site_where(func(x: Building) -> bool: return x.def_id == b)
					s = p.site_step(site) if site != null else p.place_on(b, item)
			"storage":
				# Before anything is dug there has to be a place for it. Digging can go on while it is being built.
				if f.built("storage").is_empty() and f.site_where(func(x: Building) -> bool: return x.cls() == "storage") == null:
					s = p.place(b, "Goods need a place to lie.", _by_the_ore(b, _ore_for(next_id)), {})
					if s["id"] == "place:" + b:
						s["text"] = "Goods need a place to lie. Open Build, choose the %s and place it beside the ore." % Words.thing(b)
					_marked(s)
			"belt": s = _first_belt(b)
			"machine":
				# Lessons cover what keeps the crew alive; other machines are built when their goods are needed.
				if _recipe_out(def).has("drinking_water"):
					s = _water_words(p.source("drinking_water"))
			"canteen":
				s = p.ensure(b, "The still fills bottles, and the crew carries them to the canteen and drinks there.", f.free_spot(b, f.home()))
				_counted(s, 4)
			"habitat":
				s = p.ensure(b, "Astronauts go inside to sleep, and new ones only come when a bed is free.", f.free_spot(b, f.home()))
				_marked(s)
			"landing_pad":
				s = p.ensure(b, "New astronauts land here.", f.free_spot(b, f.home()))
				if not s.is_empty():
					s["cap"] = LESSON
		if _fresh(s):
			return s
	return {}


## The way of the water, piece by piece, in words that say where each one goes.
func _water_words(s: Dictionary) -> Dictionary:
	if not Planner.usable(s) or s["def_id"] == "":
		return s
	var def: Dictionary = Defs.buildings[s["def_id"]]
	var name := Words.thing(s["def_id"])
	match def.get("class", ""):
		"miner":
			s["text"] = "The blue marks on the ground are water. Open Build, choose the %s and place it on the marked spot." % name
			_counted(s, 1)
		"machine":
			s["text"] = "It turns pumped water into bottles. Open Build, choose the %s and place it on the marked spot." % name
			_counted(s, 2)
		"pipe":
			if not s["ends"].is_empty():
				var from := World.object_at(s["ends"][0])
				var to := World.object_at(s["ends"][1])
				if from != null and to != null:
					s["text"] = "Open Build and choose the %s. Tap the orange mark of the %s, then the blue mark of the %s." % [name, Words.thing(from.def_id), Words.thing(to.def_id)]
				_counted(s, 3)
	return s


static func _counted(s: Dictionary, n: int) -> void:
	_marked(s)
	if not s.is_empty() and s["hint"] == "" and s["def_id"] != "":
		s["hint"] = "Drinking water, step %d of 4" % n


## The place is marked on the map without asking.
static func _marked(s: Dictionary) -> void:
	if not s.is_empty() and s["def_id"] != "":
		s["mark"] = true


static func _recipe_out(def: Dictionary) -> Dictionary:
	var out := {}
	for r in Defs.recipes_for(def.get("machine", "")):
		if World.unlocked_recipes.has(r):
			out.merge(Defs.recipes[r]["out"])
	return out


static func _solid_ore(def: Dictionary) -> String:
	for item in def.get("needs_deposit", []):
		if not Facts.is_fluid(item):
			return item
	return ""


## A free place beside the nearest deposit of an ore, else near the hub.
func _by_the_ore(def_id: String, item: String) -> Vector2i:
	var diggers := Facts.extractors_for(item)
	var ore := f.deposit_spot(diggers[0], item) if not diggers.is_empty() else NONE
	return f.free_spot(def_id, ore if ore != NONE else f.home(), 1)


## The raw material behind the first part a milestone asks for.
func _ore_for(id: String) -> String:
	for item in Defs.milestones[id].get("cost", {}):
		var at: String = item
		for i in 6:
			if Facts.is_raw(at):
				return at
			var rid := f.recipe_for(at)
			if rid == "":
				break
			at = Defs.recipes[rid]["in"].keys()[0]
	return "iron_ore"


## The first belts: from a miner to a machine that uses its ore, then from a machine to storage.
func _first_belt(def_id: String) -> Dictionary:
	var a: Building = null
	var b: Building = null
	var why := "Belts carry goods so the crew does not have to."
	if not f.built("miner").any(_sends):
		for from in f.built("miner"):
			var item: String = from.data.get("item", "")
			# The dig site is the weakest source: take a proper miner when there is one.
			if item == "" or not Facts.has_port(from, "out", "belt") or (a != null and from.def["cost"].size() <= a.def["cost"].size()):
				continue
			for to in f.built("machine"):
				if Defs.recipes.get(to.recipe, {}).get("in", {}).has(item) and Facts.open_port(to, "in", "belt") >= 0:
					a = from
					b = to
					break
	if a == null and not f.built("machine").any(_sends):
		for m in f.built("machine"):
			if _first_out(m) != "" and Facts.has_port(m, "out", "belt"):
				a = m
				b = f.belt_store(_first_out(m), m.centre())
				if b == null:
					return p.belt_end(m, _first_out(m), "A belt needs something to run into.")
				why = "Now let a belt take the %s away." % Words.many(_first_out(m))
				break
	if a == null or b == null:
		return {}
	var s := p.link(def_id, a, b, "Connect the %s and the %s" % [Words.thing(a.def_id), Words.thing(b.def_id)], why)
	if not s.is_empty():
		s["cap"] = 300.0
	return s


## A belt takes this building's goods away.
static func _sends(b: Building) -> bool:
	return Facts.has_port(b, "out", "belt") and Facts.open_port(b, "out", "belt") < 0


static func _first_out(b: Building) -> String:
	var out: Dictionary = Defs.recipes.get(b.recipe, {}).get("out", {})
	return "" if out.is_empty() else out.keys()[0]


# ---------------------------------------------------------------- later tiers

## Meals come before everything else until the colony cooks, and again when food gets short.
func _food(open: Array) -> Dictionary:
	if not Defs.items.has("meal"):
		return {}
	var cooks := not f.makers("meal").is_empty()
	if cooks and f.days_of(false) >= FOOD_SOON * maxi(1, Facts.living()):
		return {}
	var goal := p.first_milestone("meal")
	var now: String = Sim.sys("progress").collecting
	# While there is food for a few days, what is under way is finished first.
	if goal != "" and now != "" and now != goal and f.days_of(false) >= FOOD_SOON * maxi(1, Facts.living()):
		return {}
	var s := {}
	if goal != "" and open.has(goal):
		s = p.milestone(goal)
	elif goal == "":
		s = p.source("meal")
	if Planner.usable(s) and s["hint"] == "":
		s["hint"] = "Packed rations run out, so the crew needs fresh meals"
	return s


## What the tower needs next and how to get it, in one line. "" while the step itself says so.
func tower_line(step: Dictionary) -> String:
	var progress := Sim.sys("progress")
	if progress == null or step.get("elevator", false) or not Defs.milestone_order.all(func(id: String) -> bool:
			return int(Defs.milestones[id]["tier"]) > 0 or World.milestones_done.has(id)):
		return ""
	var lift: Dictionary = progress.elevator_status()
	if lift["stage"] == "done" or step["def_id"] != "" and Defs.buildings.get(step["def_id"], {}).get("class", "") == "elevator":
		return ""
	if lift["stage"] == "site":
		var ready := not Facts.unlocked("elevator").is_empty()
		var first := Planner.milestone_where(func(m: Dictionary) -> bool:
			return m.get("buildings", []).any(func(b: String) -> bool: return Defs.buildings.get(b, {}).get("class", "") == "elevator"))
		return "Tower next: build the space elevator." if ready else ("" if first == "" else "Tower next: complete %s, which brings the space elevator." % Words.milestone(first))
	var wants: Dictionary = lift["wants"]
	for item in wants:
		var need := int(wants[item])
		if f.have(item) >= need:
			continue
		var line := "Tower next: %s." % Words.amount(item, need)
		var goal := p.first_milestone(item)
		if goal != "":
			return "%s First complete %s, which brings %s." % [line, Words.milestone(goal), _brought(goal, item)]
		if not f.is_supplied(item):
			var rid := f.recipe_for(item)
			return line if rid == "" else "%s %s" % [line, Words.made(rid, item)]
		return "Tower next: %s, %d in storage." % [Words.amount(item, need), f.have(item)]
	return "" if wants.is_empty() else "Tower next: the crew carries %s over." % Words.amounts(wants, 2)


## What a milestone brings on the way to an item: the item, or the parts it adds.
static func _brought(goal: String, item: String) -> String:
	for r in Defs.milestones[goal].get("recipes", []):
		if Defs.recipes.get(r, {}).get("out", {}).has(item):
			return Words.many(item)
	for r in Defs.milestones[goal].get("recipes", []):
		return Words.many(Defs.recipes[r]["out"].keys()[0])
	return Words.brings(goal, 1)


func _advise(progress: Object, open: Array) -> Dictionary:
	var lift: Dictionary = progress.elevator_status()
	var list: Array = []
	var food := _food(open)
	if Planner.usable(food):
		return food
	if lift["stage"] == "site":
		for id in Facts.unlocked("elevator"):
			var s := p.ensure(id, "This is where the tower will stand.", f.free_spot(id, f.home(), 5), "Start the space elevator")
			if Planner.usable(s) and s["act"]:
				return s
			list.append(s)
	var power := cables.next()
	if Planner.usable(power) and power["act"]:
		return power
	var better := _better_machine()
	if _fresh(better):
		return better
	for cls in TRY:
		var s := _try(cls)
		if _fresh(s):
			return s
	var first := _to_start(lift, open) if progress.collecting == "" else ""
	if first != "":
		return p.milestone(first)
	var order := _order(lift)
	var now := p.milestone(progress.collecting) if progress.collecting != "" else {}
	# What is under way is finished before the tower asks for another milestone.
	if String(order.get("id", "")).begins_with("start:") and Planner.usable(now) and not now["id"].begins_with("start:"):
		order = {}
	list.push_front(order)
	list.append(now)
	var spare := {}
	for s in list:
		if not Planner.usable(s):
			continue
		if s["act"]:
			return s
		if spare.is_empty():
			spare = s
	if not spare.is_empty():
		return spare
	if lift["stage"] == "done":
		return Planner.make("free", "The orchestra is in space", "Every shipment has gone up. The colony is yours to shape as you like.", {"act": false})
	return Planner.make("grow", "Keep the factory running", "Open Goals to see what each milestone needs. More miners and machines get you there faster.", {"sheet": "goals", "act": false})


## Which milestone to collect for: the one the tower waits for, else the first that storage covers, else the first. While
## the tower is short of something, none that would take it away. "" when there is none.
func _to_start(lift: Dictionary, open: Array) -> String:
	var saving := _saving_for(lift, open)
	if saving != "":
		return saving
	var short: Array = lift["wants"].keys().filter(func(k: String) -> bool: return f.have(k) < int(lift["wants"][k])) if lift["stage"] != "site" else []
	# Until the first shipment there are few machines: what goes into the missing parts is left alone as well.
	if int(lift["section"]) == 0 and lift["stage"] == "ship":
		for k in short.duplicate():
			for i in Defs.recipes.get(f.recipe_for(k), {}).get("in", {}):
				short.append(i)
				short.append_array(Defs.recipes.get(f.recipe_for(i), {}).get("in", {}).keys().filter(func(j: String) -> bool: return not j.ends_with("_ingot")))
	var free := open.filter(func(id: String) -> bool:
		return not Defs.milestones[id].get("cost", {}).keys().any(func(k: String) -> bool: return short.has(k)))
	# From Power on machines crawl until there is coal and a grid: not while the tower waits for goods, if there is a choice.
	if not lift["wants"].is_empty():
		var calm := free.filter(func(id: String) -> bool: return not Defs.milestones[id].get("flags", []).has("power_grid"))
		if not calm.is_empty():
			free = calm
	for id in free:
		if f.can_pay(Defs.milestones[id].get("cost", {})):
			return id
	return "" if free.is_empty() else free[0]


## The open milestone the tower waits for. "" when there is none.
func _saving_for(lift: Dictionary, open: Array) -> String:
	for item in lift["wants"]:
		if f.have(item) < int(lift["wants"][item]):
			var id := p.first_milestone(item)
			if open.has(id):
				return id
	return ""


## A machine that does what is still done by hand, once it is unlocked.
func _better_machine() -> Dictionary:
	for b in f.built("machine"):
		if float(b.def.get("power", 0.0)) > 0.0:
			continue
		for item in _recipe_out(b.def):
			for rid in World.unlocked_recipes:
				var r: Dictionary = Defs.recipes.get(rid, {})
				if not r.get("out", {}).has(item) or r["machine"] == b.def["machine"]:
					continue
				var same := func(x: Building) -> bool: return x.def.get("machine", "") == r["machine"]
				var defs := Facts.machines_for(r["machine"])
				if defs.is_empty() or f.built("machine").any(same) or f.site_where(same) != null:
					continue
				return p.place(defs[0], "It makes %s much faster than the %s." % [Words.many(item), Words.thing(b.def_id)],
					f.fed_spot(defs[0], Vector2i(b.centre()), rid, r["in"].keys()), {})
	return {}


func _try(cls: String) -> Dictionary:
	if int(f.counts.get(cls, 0)) > 0 or f.site_where(func(b: Building) -> bool: return b.cls() == cls) != null:
		return {}
	if cls == "splitter" and int(f.counts.get("belt", 0)) == 0:
		return {}
	for id in Facts.unlocked(cls):
		if f.can_pay(Defs.buildings[id]["cost"]):
			var spot := NONE if cls == "station" else (_belt_to_split() if cls == "splitter" else f.free_spot(id, f.home()))
			if cls == "splitter" and spot == NONE:
				continue
			return Planner.make("try:" + id, TRY[cls][0], TRY[cls][1], {"sheet": "build", "def_id": id, "target_cell": spot, "cap": LESSON})
	return {}


## A straight piece of a belt that leaves a miner or machine, with free ground beside it for the new branches.
func _belt_to_split() -> Vector2i:
	for b in f.built("miner") + f.built("machine"):
		for port in b.ports():
			if port["io"] != "out" or port["kind"] != "belt":
				continue
			var c: Vector2i = port["to"]
			var dir: Vector2i = Iso.DIRS[port["dir"]]
			for i in 6:
				var belt := World.object_at(c, b.level)
				if belt == null or belt.cls() != "belt" or not belt.built or belt.facing != port["dir"]:
					break
				var side := Vector2i(-dir.y, dir.x)
				if i > 0 and World.object_at(c + side) == null and World.object_at(c - side) == null \
						and not World.at_door(c + side) and not World.at_door(c - side):
					return c
				c += dir
	return NONE


## The section being built or the shipment being filled.
func _order(lift: Dictionary) -> Dictionary:
	if lift["stage"] == "site" or lift["stage"] == "done" or lift["wants"].is_empty():
		return {}
	var cabins := int(lift.get("cabins", 1)) if lift["stage"] == "ship" else 1
	var why := "the elevator" if lift["stage"] == "build" else ("the shipment" if cabins < 2 else "cabin %d" % lift["cabin"])
	var s := p.gather(lift["wants"], why)
	if s.is_empty():
		var at := f.built("elevator")
		s = Planner.make("deliver", "Supply the elevator", "Everything it needs is in storage. The crew carries it over, and a belt to the tower is faster.",
			{"act": false, "target_cell": NONE if at.is_empty() else Vector2i(at[0].centre()), "hint": "Still to come: %s" % Words.amounts(lift["wants"])})
	elif s["hint"] == "" or s["id"].begins_with("wait:"):
		s["title"] = "Supply the elevator" if lift["stage"] == "build" else ("Fill the shipment" if cabins < 2 else "Fill cabin %d of %d" % [lift["cabin"], cabins])
	s["sheet"] = s["sheet"] if s["sheet"] != "" or s["target_cell"] != NONE else "goals"
	s["elevator"] = s["sheet"] == "goals" and s["tier"] < 0
	return s
