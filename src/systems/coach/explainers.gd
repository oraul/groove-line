extends RefCounted
## One-time cards the first time something appears. due() lists those whose moment has come.

const Facts := preload("res://src/systems/coach/facts.gd")
const Sides := preload("res://src/ui/sides.gd")
const Gear := preload("res://src/data/gear.gd")
const Words := preload("res://src/systems/coach/words.gd")

## id -> [title, text]
const TEXT := {
	"death": ["A loss for the colony", "A grave marks the spot, and the crew list keeps the name. Water, food and a bed for everyone keep the others safe."],
	"relief": ["A relief ship has landed", "A new astronaut has arrived with some food and water. The colony goes on from here."],
	"hurt": ["Someone is hurt or sick", "They slow down and lie down on their own when it gets bad. A bed helps, and a medical bay heals much faster."],
	"low_water": ["Water is running low", "Less than a day of drinking water is left. Open Crew: the water row shows what is missing, from the pump to the cup."],
	"storage": ["Your first storage", "The crew brings goods to the nearest store with room, so build stores where things are made. Tap one to see what it holds and to choose what goes in."],
	"loose": ["Goods on the ground", "Nothing had room for these. They keep, and the crew puts them away as soon as you build more storage."],
	"canteen": ["The first canteen", "Astronauts bring food and bottled water here from storage and come in to eat and drink. The sign above it shows how much is left."],
	"inside": ["Where did they go", "Astronauts go inside to eat, drink and sleep. The little heads above a building show who is in."],
	"candidates": ["A choice of crew", "Two astronauts are ready to join. Pick the one whose strengths you need."],
	"event": ["Something needs an answer", "Cards like this one ask what you want to do. Take your time: the first choice is always safe, and it is made for you if you wait."],
	"meteor": ["A gift from the sky", "Meteors never hit your buildings or crew. Each leaves a crater with a small deposit around it, ready to mine."],
	"storm": ["A dust storm", "It passes in about a minute. Until then astronauts walk slower and see less far, and solar panels give little."],
	"night": ["Night falls", "The factory keeps working in the dark, and its lights show what is running. Solar panels give nothing until morning."],
	"radio": ["A voice from orbit", "Lantern station calls now and then. You can read every message again in the journal, on the left."],
	"discovery": ["Something out there", "A question mark on the map is worth a visit. Tap it and send someone to look."],
	"build": ["How building works", "What you place is only a plan at first. The crew brings the parts from storage and puts it together."],
	"sides": ["Blue in, orange out", Sides.LEGEND + " Tap a machine to see its sides, and use Rotate on its card to turn it."],
	"output_full": ["A machine has stopped", "Its output is full, which the red sign with stacked bars shows. Lay a belt that leads the goods away, or use some of them up. How to play lists all signs."],
	"scanner": ["The hand scanner", "It finds one kind of ore around the astronaut who uses it. To search elsewhere, send an astronaut there first."],
	"shadow": ["The dark land", "Dark ground has not been explored and cannot be built on. Astronauts uncover it as they walk."],
	"hop": ["Belts are no wall", "Astronauts hop over belts and other low things. Machines and walls block their way, so leave them a path."],
	"arrivals": ["New astronauts", "With a free bed and enough food and drinking water, two astronauts offer to join. Pick one in Crew, or let anyone come."],
	"power": ["Power", "From now on machines need power to run at full speed. Build a generator, feed it, and lay a cable from it to a machine. A junction box splits a cable to feed several."],
	"gear": ["Gear for the crew", "Machines can now make things to wear, such as carry frames. Build a gear locker, and astronauts put on what suits their role."],
	"level": ["The second level", "Raised platforms make a floor above your belts. Stairs bring the crew up and belt lifts bring goods."],
	"own_instrument": ["An instrument of their own", "Everyone has a favourite instrument. When storage has one to spare they take it for good, and you can also give it from their card."],
	"session": ["Music at the lamp", "Every second evening the crew plays here. It takes a little working time, and afterwards everyone is happier and works faster for two days."],
	"trains": ["Trains", "Lay track between stations and a train carries goods between them. Astronauts wait for a passing train."],
}


## A list of {id, title, text} not in `seen`, the most pressing first.
static func due(f: Facts, seen: Dictionary, did: Dictionary) -> Array:
	var out: Array = []
	for id in TEXT:
		if not seen.has(id) and _now(id, f, did):
			out.append({"id": id, "title": TEXT[id][0], "text": TEXT[id][1]})
	var tier := new_tiers(seen)
	if not tier.is_empty():
		out.append(tier)
	return out


static func _now(id: String, f: Facts, did: Dictionary) -> bool:
	match id:
		"death":
			return Facts.living() > 0 and Facts.crew_list().any(func(a: Object) -> bool: return not a.alive)
		"hurt":
			return Facts.crew_list().any(func(a: Object) -> bool: return a.alive and a.get("conditions") is Array and not a.conditions.is_empty())
		"low_water": return Facts.living() > 0 and f.days_of(true) < Facts.living()
		"storage": return int(f.counts.get("storage", 0)) > 0
		"loose": return int(f.counts.get("pile", 0)) > 0
		"canteen": return int(f.counts.get("canteen", 0)) > 0
		"inside": return Facts.crew_list().any(func(a: Object) -> bool: return a.alive and a.get("inside"))
		"candidates":
			var crew := Sim.sys("crew")
			return crew != null and crew.get("candidates") is Array and not crew.candidates.is_empty()
		# Set by the coach when somebody lands in an empty colony, a meteor has come down or the radio has spoken.
		"relief", "meteor", "radio": return did.has(id)
		"night": return _weather("is_night")
		"storm": return _weather("is_storm")
		"event":
			var events := Sim.sys("events")
			return events != null and not events.current.is_empty()
		"discovery":
			var finds := Sim.sys("finds")
			return finds != null and finds.sites.any(func(s: Dictionary) -> bool: return s["state"] == "spotted")
		"build": return not f.sites.is_empty()
		"sides": return _any_machine(f)
		"output_full": return _any_full(f)
		"scanner": return World.flags.get("scanner", false)
		"shadow": return World.flags.get("scanner", false) and int(f.counts.get("miner", 0)) > 1
		"hop": return int(f.counts.get("belt", 0)) > 0
		"arrivals": return int(f.counts.get("habitat", 0)) > 0
		"power": return World.flags.get("power_grid", false)
		"own_instrument": return _band_told("own")
		"session": return _band_told("session")
		"gear": return World.unlocked_recipes.keys().any(func(id: String) -> bool: return Gear.ALL.has(id))
		"level": return not Facts.unlocked("platform").is_empty()
		"trains": return not Facts.unlocked("track").is_empty()
	return false


static func _band_told(what: String) -> bool:
	var band := Sim.sys("band")
	return band != null and band.told.has(what)


static func _weather(ask: String) -> bool:
	var weather := Sim.sys("weather")
	return weather != null and weather.has_method(ask) and weather.call(ask)


static func _any_full(f: Facts) -> bool:
	var machines := Sim.sys("machines")
	return machines != null and machines.has_method("state_of") and f.built("machine").any(func(b: Building) -> bool:
		return not b.data.get("working", false) and machines.state_of(b) == machines.State.BLOCKED)


## A machine with sides stands or is planned.
static func _any_machine(f: Facts) -> bool:
	var test := func(b: Building) -> bool: return b.cls() == "machine" and not b.def["ports"].is_empty()
	return f.site_where(test) != null or f.built("machine").any(test)


## Tiers that have opened: "tier_3", or "tier_1_2" when two open together.
static func new_tiers(seen: Dictionary) -> Dictionary:
	var progress := Sim.sys("progress")
	if progress == null:
		return {}
	var fresh: Array = []
	for t in range(1, Defs.tiers.size()):
		if not seen.has("tier_%d" % t) and progress.tier_open(t):
			fresh.append(t)
	if fresh.is_empty():
		return {}
	var names: Array = []
	for t in fresh:
		names.append(Defs.tiers[t]["name"])
	var last: int = fresh[fresh.size() - 1]
	var brings: Array = []
	for t in fresh:
		for id in Defs.milestone_order:
			if int(Defs.milestones[id]["tier"]) == t and not World.milestones_done.has(id) and brings.size() < 12:
				brings.append(String(Defs.milestones[id]["name"]))
	return {"id": "tier_%d" % last, "ids": fresh.map(func(t: int) -> String: return "tier_%d" % t),
		"title": "%s %s" % [Words.Words.list(names), "opens" if names.size() == 1 else "open"],
		"text": "New milestones wait in Goals: %s." % Words.shorten(brings, 4)}
