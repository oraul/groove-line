extends RefCounted
## Chooses the current step: tier 0 as a lesson, then whatever the elevator and the milestones need next.
## Everything is worked out from the state of the colony, so it does not matter in which order things
## were done or whether a save was just loaded.

const Planner := preload("res://src/systems/coach/planner.gd")
const Facts := preload("res://src/systems/coach/facts.gd")
const Words := preload("res://src/systems/coach/words.gd")
const NONE := Vector2i(-1, -1)

## Pieces worth trying once they are unlocked: class -> [title, text]. Offered for LESSON seconds.
const TRY := {
	"splitter": ["Share a belt", "A splitter sends one belt to up to three machines. Open Build, choose the splitter and place it on the end of a belt."],
	"dish": ["Look further", "A satellite dish lifts the shadow far around it. Open Build and place one near the edge of what you can see."],
	"radar": ["Find far deposits", "A radar tower finds deposits far away while it has power. Open Build and place one near a power pole."],
	"medbay": ["Prepare for accidents", "Collapsed astronauts are carried to a medical bay and get well there. Open Build and place one near the hub."],
	"station": ["Try a train", "Trains bring goods from far away along a track. Open Build and place one station at the mine and one at home."],
}
const LESSON := 120.0
## Astronaut-days of food left at which growing more becomes the next step.
const FOOD_SOON := 3.0

var f: Facts
var p: Planner
## Step id -> seconds it has been on the card. Kept by the coach and saved.
var shown: Dictionary = {}
## Things that leave no trace in the world, such as a scan. Saved.
var did: Dictionary = {}


func _init(facts: Facts, planner: Planner) -> void:
	f = facts
	p = planner


func next() -> Dictionary:
	var progress := Sim.sys("progress")
	if progress == null or Defs.milestone_order.is_empty():
		return {}
	var open: Array = progress.available()
	if not open.is_empty() and int(Defs.milestones[open[0]]["tier"]) == 0:
		return _landing(open[0])
	return _advise(progress, open)


func _fresh(s: Dictionary) -> bool:
	return Planner.usable(s) and (s["cap"] <= 0.0 or float(shown.get(s["id"], 0.0)) < s["cap"])


# ---------------------------------------------------------------- tier 0

func _landing(next_id: String) -> Dictionary:
	var at: int = Defs.milestone_order.find(next_id)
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
			"Dots on the ground are ore: brown is iron, orange is copper. To find more, open Scan and choose %s." % Words.many(_ore_for(next_id)), {"sheet": "scan"})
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
			s["text"] = "It turns pumped water into bottles the crew can drink. Open Build, choose the %s and place it on the marked spot." % name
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

func _advise(progress: Object, open: Array) -> Dictionary:
	var lift: Dictionary = progress.elevator_status()
	var list: Array = []
	if lift["stage"] == "site":
		for id in Facts.unlocked("elevator"):
			var s := p.ensure(id, "This is where the tower will stand.", f.free_spot(id, f.home(), 5), "Start the space elevator")
			if Planner.usable(s) and s["act"]:
				return s
			list.append(s)
	var better := _better_machine()
	if _fresh(better):
		return better
	for cls in TRY:
		var s := _try(cls)
		if _fresh(s):
			return s
	if f.days_of(false) < FOOD_SOON * maxi(1, Facts.living()):
		var s := p.source("meal") if Defs.items.has("meal") else {}
		if Planner.usable(s) and s["act"]:
			if s["hint"] == "":
				s["hint"] = "Packed rations run out, so the crew needs fresh meals"
			return s
	for id in open:
		if f.can_pay(Defs.milestones[id].get("cost", {})):
			return p.milestone(id)
	list.push_front(_order(lift))
	for i in mini(open.size(), 4):
		list.append(p.milestone(open[i]))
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
					f.free_spot(defs[0], Vector2i(b.centre())), {})
	return {}


func _try(cls: String) -> Dictionary:
	if int(f.counts.get(cls, 0)) > 0 or f.site_where(func(b: Building) -> bool: return b.cls() == cls) != null:
		return {}
	if cls == "splitter" and int(f.counts.get("belt", 0)) == 0:
		return {}
	for id in Facts.unlocked(cls):
		if f.can_pay(Defs.buildings[id]["cost"]):
			var spot := NONE if cls == "splitter" or cls == "station" else f.free_spot(id, f.home())
			return Planner.make("try:" + id, TRY[cls][0], TRY[cls][1], {"sheet": "build", "def_id": id, "target_cell": spot, "cap": LESSON})
	return {}


## The section being built or the shipment being filled.
func _order(lift: Dictionary) -> Dictionary:
	if lift["stage"] == "site" or lift["stage"] == "done" or lift["wants"].is_empty():
		return {}
	var why := "the elevator" if lift["stage"] == "build" else "the shipment"
	var s := p.gather(lift["wants"], why)
	if s.is_empty():
		var at := f.built("elevator")
		s = Planner.make("deliver", "Supply the elevator", "Everything it needs is in storage. The crew carries it over, and a belt to the tower is faster.",
			{"act": false, "target_cell": NONE if at.is_empty() else Vector2i(at[0].centre()), "hint": "Still to come: %s" % Words.amounts(lift["wants"])})
	elif s["hint"] == "" or s["id"].begins_with("wait:"):
		s["title"] = "Supply the elevator" if lift["stage"] == "build" else "Fill the shipment"
	s["sheet"] = s["sheet"] if s["sheet"] != "" or s["target_cell"] != NONE else "goals"
	s["elevator"] = s["sheet"] == "goals" and s["tier"] < 0
	return s
