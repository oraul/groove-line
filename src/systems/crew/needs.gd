extends RefCounted
## What astronauts do about thirst, hunger, sleep and wounds, in plain words, and how long the supplies last.

const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const WATER := "drinking_water"
const FOODS := ["meal", "ration"]

var crew: Node


func _init(owner: Node) -> void:
	crew = owner


static func called(b: Building) -> String:
	return String(b.def["name"]).to_lower()


# ---------------------------------------------------------------- supplies

## Bottles the whole crew drinks in a day. One drink lasts from SEEK to full again.
func drinks_a_day() -> float:
	return crew.living() / (1.0 - crew.SEEK) / crew.WATER_DAYS


func meals_a_day() -> float:
	return crew.living() / (1.0 - crew.SEEK) / crew.FOOD_DAYS


## Portions of food in terms of full meals.
static func as_meals(inv: Dictionary) -> float:
	return float(inv.get("meal", 0)) + float(inv.get("ration", 0)) * 0.6


## 0 = enough in the colony, 1 = less than the crew needs in a day, 2 = none. `of` is "water" or "food".
## `stored`: only what lies in canteens and stores counts, not what still has to be carried there from the machines.
func scarce(of: String, stored: bool = false) -> int:
	var have: float = crew.work.in_reach(WATER, stored) if of == "water" \
			else crew.work.in_reach("meal", stored) + crew.work.in_reach("ration", stored) * crew.RATION_FOOD
	if have <= 0.0:
		return 2
	return 1 if have < (drinks_a_day() if of == "water" else meals_a_day()) else 0


## "about 1 day for 6 astronauts", "less than a day for 1 astronaut".
func lasts(portions: float, a_day: float) -> String:
	var n: int = crew.living()
	if n == 0 or a_day <= 0.0:
		return ""
	var days := portions / a_day
	var who := "%d astronaut%s" % [n, "" if n == 1 else "s"]
	if days < 0.75:
		return "less than a day for " + who
	var d := roundi(days)
	return "about %d day%s for %s" % [d, "" if d == 1 else "s", who]


## Where the crew eats and drinks: "canteen"; without one "hub" while the landing supplies last, then "storage";
## "" when there is nothing.
func table() -> String:
	if not crew.work.canteens.is_empty():
		return "canteen"
	var out := ""
	for id in crew.work.stores:
		var b: Building = crew.work.stores[id]
		if int(b.inv.get(WATER, 0)) > 0 or as_meals(b.inv) > 0.0:
			if b.cls() == "hub":
				return "hub"
			out = "storage"
	return out


# ---------------------------------------------------------------- what someone is doing

## For the steps of a job that are about their own needs. "" for the others.
func step_text(a: Astronaut, s: Dictionary) -> String:
	var there: bool = a.inside != 0 or s.has("paused")
	match s["do"]:
		"consume":
			var drink: bool = s["item"] == WATER
			var b: Building = s["b"]
			if there:
				return "%s %s the %s" % ["Drinking" if drink else "Eating", "at" if b.door().is_empty() else "in", called(b)]
			var pressing: bool = a.state == ("thirsty" if drink else "hungry")
			return "%sWalking to the %s to %s" % [("Thirsty. " if drink else "Hungry. ") if pressing else "", called(b), "drink" if drink else "eat"]
		"sleep":
			return "Asleep in the " + called(s["b"]) if there else "Tired. Walking to the %s to sleep" % called(s["b"])
		"rest":
			return "Getting well in the " + called(s["b"]) if there else "Hurt. Walking to the %s to get well" % called(s["b"])
		"camp":
			return "No free bed: going to lie down by the hub"
		"nap":
			if s.has("ill"):
				return "No free bed: resting on the floor"
			return "No free bed: sleeping on the floor" + (" by the hub" if s.has("by_hub") else "")
	return ""


## Nothing of what someone needs badly is left anywhere. "" when they are fine.
func want(a: Astronaut) -> String:
	if a.state in ["thirsty", "hungry"] and not crew.anything_for(a.state):
		return "Nothing to %s anywhere" % ("drink" if a.state == "thirsty" else "eat")
	return ""


## What someone will do next about their needs: a few short sentences for their card.
func outlook(a: Astronaut) -> String:
	if not a.able():
		return ""
	var out: Array = []
	var doing: String = crew.indoors.doing(a)
	var at := table()
	var dry := scarce("water") == 2
	var bare := scarce("food") == 2
	if want(a) != "" and a.job.is_empty():
		# Said already, in the line above.
		pass
	elif dry and bare:
		out.append("Nothing to eat or drink anywhere.")
	elif dry:
		out.append("Nothing to drink anywhere.")
	elif bare:
		out.append("Nothing to eat anywhere.")
	elif at == "canteen":
		out.append("Eats and drinks in the canteen.")
	elif at == "hub":
		out.append("Will drink at the hub: there is no canteen yet.")
	elif at == "storage":
		out.append("Eats and drinks from storage: there is no canteen yet.")
	else:
		out.append("Eats and drinks where it is made: no store holds any.")
	if doing != "sleep":
		var home: Building = World.buildings.get(a.home)
		out.append("Sleeps in the %s." % called(home) if home != null else "No free bed: sleeps on the floor by the hub.")
	return " ".join(out)


# ---------------------------------------------------------------- what the cards of buildings say

func at_table(b: Building) -> String:
	var bottles := int(b.inv.get(WATER, 0))
	var out: Array = []
	if bottles > 0:
		out.append("Bottled water: %d (%s)." % [bottles, lasts(bottles, drinks_a_day())] if crew.living() > 0 else "Bottled water: %d." % bottles)
	var food: Array = []
	for f in FOODS:
		if int(b.inv.get(f, 0)) > 0:
			food.append(crew.Work.amount(f, int(b.inv[f])))
	if not food.is_empty():
		out.append("Food: %s." % ", ".join(food))
	var short: Array = []
	for e in [["drink", bottles == 0, [WATER]], ["eat", food.is_empty(), FOODS]]:
		if e[1]:
			var stored: bool = e[2].any(func(i: String) -> bool: return World.stock(i) > 0)
			short.append([e[0], stored])
	if short.size() == 2 and short[0][1] == short[1][1]:
		short = [["eat or drink", short[0][1]]]
	for e in short:
		if e[1]:
			out.append("Nothing to %s here yet. Astronauts are bringing some from storage." % e[0])
		else:
			out.append("Nothing to %s here. %s" % [e[0], _remedy(e[0])])
	return "\n".join(out)


## What to do so that there is something to drink or eat.
func _remedy(what: String) -> String:
	var c: Dictionary = crew.chain.food() if what == "eat" else crew.chain.water()
	var links := {}
	for l in c["links"]:
		links[l["id"]] = l
	if what != "eat" and World.is_unlocked(crew.chain.machine_for(WATER)) and links["maker"]["cell"] == null:
		return "Build a %s and connect a pump to it with pipes." % crew.chain.called(crew.chain.machine_for(WATER))
	return c["text"] if c["missing"] != "" or c["state"] == "bad" and not String(c["text"]).begins_with("Nothing") else "More is on the way."


## The definition to build so that an empty canteen fills up, or "".
func next_piece(b: Building) -> String:
	if int(b.inv.get(WATER, 0)) == 0 and World.stock(WATER) == 0:
		return crew.chain.water()["missing"]
	if as_meals(b.inv) <= 0.0 and World.stock("meal") + World.stock("ration") == 0:
		return crew.chain.food()["missing"]
	return ""


func at_home(b: Building) -> String:
	var beds: int = crew.indoors.beds_in(b)
	var who: Array = crew.indoors.residents(b).map(func(a: Astronaut) -> String: return a.name)
	var text := "Beds for %d. The crew walks in to sleep." % beds
	if who.is_empty():
		return text + "\nNobody lives here yet."
	return text + "\nLives here: %s.%s" % [", ".join(who), " %d bed%s free." % [beds - who.size(), "" if beds - who.size() == 1 else "s"] if who.size() < beds else ""]


func at_hub(b: Building) -> String:
	var who: Array = crew.indoors.residents(b).map(func(a: Astronaut) -> String: return a.name)
	var text := "The crew eats and drinks here until there is a canteen." if table() == "hub" else ""
	if not who.is_empty():
		text += ("\n" if text != "" else "") + "Sleeps here: %s." % ", ".join(who)
	return text
