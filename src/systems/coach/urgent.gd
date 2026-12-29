extends RefCounted
## Problems that come before the next step, worst first. Each says what is wrong and one thing to do.

const Planner := preload("res://src/systems/coach/planner.gd")
const Facts := preload("res://src/systems/coach/facts.gd")
const Words := preload("res://src/systems/coach/words.gd")
const Cables := preload("res://src/systems/coach/cables.gd")
const NONE := Vector2i(-1, -1)
const SITE_WAIT := 60.0
## No more than this many beds are asked for.
const CREW_ENOUGH := 12
## Problems that can wait: id -> [seconds they stay on the card, seconds until they come back]. A player
## who knows and does not mind is not nagged, and still sees the next step.
const PATIENCE := {"site_stuck": [90.0, 300.0], "no_recipe": [90.0, 300.0], "unpowered": [120.0, 300.0], "no_bed": [60.0, 600.0],
	"storage_full": [180.0, 180.0], "store_shut": [180.0, 180.0], "hurt": [120.0, 300.0], "low_mood": [90.0, 600.0]}
const LOW_MOOD := 0.3
## Days of food for everyone below which the coach warns. Growing and cooking take a while to set up.
const LOW_FOOD := 3.0
## Days of water for everyone below which the coach warns although more is being made.
const LOW_WATER := 0.5

var f: Facts
var p: Planner
var cables: Cables


func _init(facts: Facts, planner: Planner, about_power: Cables) -> void:
	f = facts
	p = planner
	cables = about_power


static func _make(id: String, title: String, text: String, more: Dictionary = {}) -> Dictionary:
	var s := Planner.make(id, title, text, more)
	s["urgent"] = true
	return s


## Gives an ordinary step an urgent name. `otherwise` is what the card says when there is nothing to build for it, and
## `more` what else that step has.
func _turn(s: Dictionary, id: String, title: String, otherwise: String, more: Dictionary = {}) -> Dictionary:
	if s.is_empty():
		return _make(id, title, otherwise, more)
	if not s["blocked"]:
		s["hint"] = "First step: %s" % Words.Words.lower_first(s["title"])
	s["id"] = id
	s["title"] = title
	s["urgent"] = true
	s["blocked"] = false
	return s


## Everything wrong right now, worst first. `step` is the ordinary next step.
func list(step: Dictionary) -> Array:
	var out: Array = []
	_people(out)
	_unwell(out)
	_shut(out)
	_sites(out)
	_machines(out, step)
	_storage(out)
	_beds(out)
	_mood(out)
	for a in Facts.crew_list():
		if a.alive and a.get("stuck") == true and a.state != "collapsed":
			out.append(_make("walled_in", "%s is walled in" % a.name, "There is no way back to the hub. Use Remove on something next to them to open a path.",
				{"target_cell": Vector2i(a.pos.round())}))
			break
	return out


func _people(out: Array) -> void:
	var crew := Sim.sys("crew")
	var people := Facts.crew_list()
	if crew == null or people.is_empty():
		return
	var able := 0
	var down: Object = null
	for a in people:
		if a.alive and a.state == "collapsed":
			if down == null or float(a.get("countdown")) < float(down.get("countdown")):
				down = a
		elif a.alive:
			able += 1
	if able == 0 and down == null:
		out.append(_make("all_dead", "Nobody is left", "A relief ship with a new astronaut lands after a short while. Everything you built is still here."))
		return
	var dry := f.days_of(true) <= 0.0
	var bare := f.days_of(false) <= 0.0
	if down != null:
		var text := "Someone will bring water and food from storage. Make sure they can walk there."
		if able == 0:
			text = "Nobody else can help. If the worst happens, a relief ship brings a new astronaut."
		elif World.flags.get("rescue", false) and not f.built("medbay").is_empty():
			text = "Someone from the crew will carry them to the medical bay. Make sure the way there is open."
		elif dry and down.water <= 0.0:
			text = "Help needs drinking water and there is none in storage. %s" % _first(p.source("drinking_water"), "Open Crew to see where the water stops.")
		elif bare and down.food <= 0.0:
			text = "Help needs food and there is none in storage. %s" % _first(p.source("meal"), "Open Crew to see where the food stops.")
		var left := float(down.get("countdown")) if down.get("countdown") != null else 0.0
		out.append(_make("collapsed", "%s has collapsed" % down.name, text, {"target_cell": Vector2i(down.pos.round()),
			"hint": "" if left <= 0.0 else ("About %d min left to help" % ceili(left / 60.0) if left > 60.0 else "Less than a minute left to help")}))
	var thirsty := people.any(func(a: Object) -> bool: return a.alive and a.state == "thirsty")
	var hungry := people.any(func(a: Object) -> bool: return a.alive and a.state == "hungry")
	var n := maxi(1, Facts.living())
	if dry and thirsty:
		out.append(_lack("drinking_water", "no_water", "There is nothing to drink"))
	if bare and hungry:
		out.append(_lack("meal", "no_food", "There is nothing to eat"))
	# Bottles and meals that only have to be fetched are the business of the crew, unless hardly any are left.
	var water := f.days_of(true) / n
	if water < 1.0 and not (dry and thirsty) and (water < LOW_WATER or not _flowing("drinking_water") and _full("drinking_water") == null):
		out.append(_lack("drinking_water", "low_water", "Water runs out within a day"))
	var left := f.days_of(false) / n
	if left < LOW_FOOD and not (bare and hungry) and (left < 1.0 or not _flowing("meal")) and _full("meal") == null:
		var s := _lack("meal", "low_food", "Food is running low")
		var first: String = s["hint"]
		s["hint"] = "%s for %d astronaut%s, %s. %s" % [f.food_text(), n, "" if n == 1 else "s",
			"less than a day" if left < 0.75 else "about %d day%s" % [roundi(left), "" if roundi(left) == 1 else "s"], first]
		s["hint"] = s["hint"].trim_suffix(" ")
		out.append(s)


## Someone seriously hurt or sick has nowhere to get well.
func _unwell(out: Array) -> void:
	var crew := Sim.sys("crew")
	if crew == null or crew.get("health") == null or not f.built("medbay").is_empty():
		return
	for a in Facts.crew_list():
		if not a.alive or a.state == "collapsed" or not crew.health.needs_rest(a) or a.has_bed and Facts.unlocked("medbay").is_empty():
			continue
		var sick: bool = not a.conditions.is_empty() and crew.Conditions.ALL[a.conditions[0]["id"]]["sick"]
		var title := "%s is badly %s" % [a.name, "sick" if sick else "hurt"]
		var more := {"target_cell": Vector2i(a.pos.round())}
		var s := {}
		for cls in ["medbay", "habitat"]:
			var homes := Facts.unlocked(cls)
			if s.is_empty() and not homes.is_empty():
				var id := p.cheapest(homes)
				s = p.ensure(id, "A medical bay heals fast." if cls == "medbay" else "They need a bed to get well.", f.free_spot(id, f.home())) if cls == "medbay" \
					else p.place(id, "They need a bed to get well.", f.free_spot(id, f.home()), {})
		if s.is_empty():
			s = _make("hurt", title, "There is no bed for them. Let them rest; they get well slowly on the floor.", more)
		out.append(_turn(s, "hurt", title, ""))
		return


## The whole crew is unhappy: name the main reason and what helps.
func _mood(out: Array) -> void:
	var sum := 0.0
	var n := 0
	var reasons := {}
	for a in Facts.crew_list():
		if a.alive and a.get("mood") != null:
			n += 1
			sum += a.mood
			for w in a.mood_why:
				if w[1] < 0.0:
					reasons[w[0]] = float(reasons.get(w[0], 0.0)) + w[1]
	if n == 0 or sum / n >= LOW_MOOD:
		return
	var worst := ""
	for r in reasons:
		if worst == "" or reasons[r] < reasons[worst]:
			worst = r
	var text := "Hot meals, a bed for everyone and a shipment cheer them up."
	var more := {"sheet": "crew"}
	match worst:
		"Sleeping on the floor", "Every bed is taken":
			text = "There are too few beds. Open Build and place another habitat."
			more = {"sheet": "build", "def_id": p.cheapest(Facts.unlocked("habitat"))} if not Facts.unlocked("habitat").is_empty() else more
		"Nothing but packed rations", "Hungry":
			text = "Hot meals help most. Grow crops in a dome and cook them in a kitchen."
		"Thirsty":
			text = "They need more drinking water. Build another pump and still."
		"Tired, needs sleep", "Long shift without a break":
			text = "They have worked too long. Stop sending them places for a while so they can sleep."
	more["hint"] = "" if worst == "" else "Mostly: %s" % Words.Words.lower_first(worst)
	out.append(_make("low_mood", "The crew is unhappy", text, more))


func _flowing(item: String) -> bool:
	return f.makers(item).any(func(b: Building) -> bool: return b.data.get("working", false))


## A machine whose goods wait for the crew, or null.
func _full(item: String) -> Building:
	for b in f.makers(item):
		if int(b.outbuf.get(item, 0)) > 0 and not b.data.get("working", false):
			return b
	return null


## Water or food runs out: the next step to more of it, or what keeps that from the crew.
func _lack(item: String, id: String, title: String) -> Dictionary:
	var s := p.source(item)
	if not s.is_empty():
		return _turn(s, id, title, "")
	var b := _full(item)
	if b != null and _no_room(item, b):
		var site := f.site_where(func(x: Building) -> bool: return x.cls() == "canteen" or x.cls() == "storage" and not World.crushes(x))
		return _turn(p.site_step(site) if site != null else _room_for(item, b), id, title, "")
	var why := _why_short(item)
	return _make(id, title, why[0], why[1])


## Why there is too little of something though machines are set to make it: [text, what else the step has].
func _why_short(item: String) -> Array:
	var many := Words.many(item)
	# Crew shows the way of water and food piece by piece.
	var look := {"sheet": "crew"}
	for b in f.makers(item):
		var name := Words.thing(b.def_id)
		var there := {"target_cell": Vector2i(b.centre()), "building": b.id}
		if Facts.has_port(b, "out", "belt") and Facts.open_port(b, "out", "belt") < 0:
			var end := _belt_end(b)
			if end == null:
				# Under the ground or over a bridge: nobody can tell from here.
				continue
			if not World.STORAGE_CLASSES.has(end.cls()) and end.cls() != "canteen" or World.crushes(end):
				return ["The belt from the %s takes the %s to the %s. Lead it into storage or a canteen." % [name, many, Words.thing(end.def_id)], there]
			if not World.accepts(end, item):
				return ["The belt from the %s ends at a %s that takes no %s. Lead it into another store." % [name, Words.thing(end.def_id), many], there]
		elif b == _full(item):
			return [("The %s is full, and the crew is on its way to fetch the %s." if _fetched(b) else "The %s is full and waits for someone who is free to fetch the %s.") % [name, many], look]
	for b in f.built("machine"):
		var takes: Dictionary = Defs.recipes.get(b.recipe, {}).get("in", {})
		if takes.has(item) and (b.data.get("working", false) or int(b.inbuf.get(item, 0)) > 0) and not Defs.recipes[b.recipe]["out"].has("meal"):
			return ["The marked %s uses up the %s. Let it make something else until there is enough." % [Words.thing(b.def_id), many],
				{"target_cell": Vector2i(b.centre()), "building": b.id}]
	if _made_a_day(item) > _used_a_day(item):
		return ["Enough is being made for everyone now. Open Crew to see how much there is.", look]
	return ["Too little is made for everyone. Build another %s." % ("pump and still" if item == "drinking_water" else "crop dome and kitchen"), look]


## Whether the crew has nowhere to bring what a machine has made.
func _no_room(item: String, b: Building) -> bool:
	var crew := Sim.sys("crew")
	if crew == null or crew.get("work") == null or crew.work.store_for(item, b.centre()) != null:
		return false
	return Facts.open_port(b, "out", "belt") >= 0 and not f.built("canteen").any(func(c: Building) -> bool: return World.accepts(c, item))


static func _belt_end(b: Building) -> Building:
	var belts := Sim.sys("belts")
	var ports: Array = b.ports()
	for i in ports.size():
		if ports[i]["io"] == "out" and ports[i]["kind"] == "belt" and belts != null and belts.port_connected(b, i):
			return belts.leads_to(b, i)
	return null


## Whether someone is on the way to a building to take something out.
static func _fetched(b: Building) -> bool:
	return Facts.crew_list().any(func(a: Object) -> bool:
		return a.alive and a.get("job") is Dictionary and a.job.get("steps", []).any(func(s: Dictionary) -> bool:
			return s.get("do", "") == "take" and s.get("b") == b))


## What the machines have made of an item lately, by the day.
func _made_a_day(item: String) -> float:
	var machines := Sim.sys("machines")
	var sum := 0.0
	for b in f.makers(item):
		if machines != null:
			sum += machines.amount_a_minute(b, b.recipe, "out", item) * float(b.data.get("share", 0.0)) * Sim.DAY / 60.0
	return sum


static func _used_a_day(item: String) -> float:
	var crew := Sim.sys("crew")
	if crew == null or crew.get("needs") == null:
		return INF
	return crew.needs.drinks_a_day() if item == "drinking_water" else crew.needs.meals_a_day()


static func _first(s: Dictionary, otherwise: String) -> String:
	return "First step: %s." % Words.Words.lower_first(s["title"]) if Planner.usable(s) else otherwise


func _sites(out: Array) -> void:
	for id in f.sites:
		var b: Building = f.sites[id]
		if b.wants.is_empty() or Sim.time - float(f.site_since[id][0]) < SITE_WAIT:
			continue
		if f.cut_off(b):
			var way := p.site_step(b)
			way["urgent"] = true
			way["id"] = "site_stuck"
			out.append(way)
			return
		for item in b.wants:
			if f.is_shut(item):
				continue
			if f.is_supplied(item):
				var knot := _knot(item)
				if not knot.is_empty():
					out.append(knot)
					return
				continue
			var s := p.source(item, int(b.wants[item]))
			var title := "The %s waits for %s" % [Words.thing(b.def_id), Words.many(item)]
			var never: bool = not s.is_empty() and s["blocked"]
			if never and s["stuck"]:
				s = p.salvage(item, int(b.wants[item]), b.def_id)
				never = s.is_empty()
			if never:
				s = _make("site_stuck", title, "Nobody can make %s yet. Remove something you do not need to get its parts back." % Words.many(item), {"target_cell": Vector2i(b.centre())})
			else:
				s = _turn(s, "site_stuck", title, "No %s in storage. The crew goes on as soon as more arrive." % Words.many(item))
			s["hint"] = "Still missing: %s" % Words.amounts(b.wants)
			out.append(s)
			return


## A site, the hub or the elevator waits for something that lies in stores the player keeps the crew out of.
func _shut(out: Array) -> void:
	if f.shut.is_empty():
		return
	var waiting: Array = f.sites.values() + f.built("hub") + f.built("elevator").filter(func(b: Building) -> bool:
		return not b.data.get("hold", false) and not (Facts.has_port(b, "in", "belt") and _belted_in(b)))
	for b in waiting:
		for item in b.wants:
			if f.is_shut(item):
				var s := p.open_store(item)
				s["id"] = "store_shut"
				s["urgent"] = true
				s["title"] = "The %s waits for %s" % [Words.thing(b.def_id), Words.many(item)]
				out.append(s)
				return


## A belt runs into it already, and may bring what it waits for.
static func _belted_in(b: Building) -> bool:
	var belts := Sim.sys("belts")
	var ports: Array = b.ports()
	return belts != null and range(ports.size()).any(func(i: int) -> bool: return ports[i]["io"] == "in" and ports[i]["kind"] == "belt" and belts.port_connected(b, i))


## Goods stuck behind an unfinished belt that waits for those same goods.
func _knot(item: String) -> Dictionary:
	if f.have(item) > 0 or int(f.carried.get(item, 0)) > 0:
		return {}
	var at := NONE
	var maker: Building = null
	for b in f.makers(item) + f.diggers(item):
		if b.data.get("working", false) or int(b.outbuf.get(item, 0)) <= 0:
			return {}
		var ports: Array = b.ports()
		for i in ports.size():
			var next := World.object_at(ports[i]["to"], b.level)
			if ports[i]["io"] == "out" and next != null and next.built:
				at = ports[i]["to"]
				maker = b
	if maker == null:
		return {}
	return _make("site_stuck", "An unfinished belt blocks the %s" % Words.thing(maker.def_id),
		"An unfinished belt holds up the %s. Use Remove on the marked piece, and the crew carries them." % Words.many(item),
		{"target_cell": at})


## Goods wait because no storage has room for them: name them and the store to build.
func _storage(out: Array) -> void:
	var crew := Sim.sys("crew")
	var waiting: Array = crew.work.homeless() if crew != null and crew.get("work") != null else []
	if waiting.is_empty() or f.site_where(func(b: Building) -> bool: return b.cls() == "storage") != null:
		return
	var item: String = waiting[0]
	var from: Building = null
	for b in f.makers(item) + f.diggers(item) + f.built("pile"):
		if int(b.outbuf.get(item, 0)) > 0 or b.inv.has(item):
			from = b
			break
	var s := _room_for(item, from)
	s["hint"] = "Also waiting: %s" % Words.shorten(waiting.slice(1).map(Words.many)) if waiting.size() > 1 else ""
	out.append(s)


## How to get room for goods that lie in `from`: open a store to the crew, build one, or free one.
func _room_for(item: String, from: Building) -> Dictionary:
	var near := Vector2i(from.centre()) if from != null else f.home()
	var s := _make("storage_full", "No room for the %s" % Words.many(item), "Use up some of what is stored, or remove what makes too much of it.")
	var closed := f.closed_with_room(item, Vector2(near))
	if closed != null:
		s["text"] = p.let_in(closed, item)["text"]
		s["target_cell"] = Vector2i(closed.centre())
		s["building"] = closed.id
		return s
	var best := ""
	for id in Facts.stores_for(item):
		if f.can_pay(Defs.buildings[id]["cost"]):
			best = id
	if best != "":
		s["text"] = "No store the crew can use has room. Open Build and place a %s on the marked spot." % Words.thing(best)
		s["sheet"] = "build"
		s["def_id"] = best
		s["target_cell"] = f.free_spot(best, near)
	else:
		# Nothing can be built: stop the largest pile of ore from growing. The only miner for an ore stays.
		var most := ""
		for k in f.stock:
			if f.diggers(k).size() > 1 and (most == "" or f.have(k) > f.have(most)):
				most = k
		for b in f.diggers(most):
			# One on a belt feeds a machine directly; without it that machine would starve.
			if Facts.open_port(b, "out", "belt") >= 0:
				s["text"] = "Most of what is stored is %s. Use Remove on the marked %s; its parts pay for new storage." % [Words.many(most), Words.thing(b.def_id)]
				s["target_cell"] = Vector2i(b.centre())
				break
		# A small store can be marked out while its parts are still being made: the crew takes them straight there.
		var small: Array = Facts.stores_for(item).filter(func(id: String) -> bool: return f.all_made(Defs.buildings[id]["cost"]))
		if s["target_cell"] == NONE and not small.is_empty():
			s["text"] = "No store the crew can use has room. Open Build and place a %s on the marked spot." % Words.thing(small[0])
			s["sheet"] = "build"
			s["def_id"] = small[0]
			s["target_cell"] = f.free_spot(small[0], near)
	return s


func _machines(out: Array, step: Dictionary) -> void:
	var idle: Building = null
	var dark: Building = null
	var many := 0
	var grid: bool = World.flags.get("power_grid", false)
	for b in f.built("machine"):
		if b.recipe == "" and idle == null:
			idle = b
	if grid:
		for cls in ["machine", "miner", "radar", "medbay", "station"]:
			for b in f.built(cls):
				if not b.powered and float(b.def.get("power", 0.0)) > 0.0 and not _switched_off(b):
					many += 1
					if dark == null:
						dark = b
	# The next step may be about this very machine, and says it better.
	if idle != null and not step.get("id", "").begins_with("recipe:"):
		var s := p.choose(idle, p.wanted_from(idle.def.get("machine", "")))
		s["id"] = "no_recipe"
		s["title"] = "The %s has nothing to do" % Words.thing(idle.def_id)
		s["urgent"] = true
		out.append(s)
	if dark != null:
		out.append(_power(dark, many))


## The player turned it off.
static func _switched_off(b: Building) -> bool:
	var power := Sim.sys("power")
	return power != null and power.has_method("switched_off") and power.switched_off(b)


func _power(b: Building, many: int) -> Dictionary:
	var title := "The %s has no power" % Words.thing(b.def_id) if many == 1 else "%d machines have no power" % many
	var s := cables.next()
	if s.is_empty():
		return _make("unpowered", title, "Not enough power. Add coal or build another generator.",
			{"hint": "Without power they run at a third of their speed"})
	if s["blocked"]:
		s["id"] = "unpowered"
		s["title"] = title
		s["urgent"] = true
		s["blocked"] = false
		return s
	# What to do names itself: the title says it, and the hint why.
	var what: String = s["hint"]
	s = _turn(s, "unpowered", title, "")
	if what != "":
		s["hint"] = what
	return s


func _beds(out: Array) -> void:
	var crew := Sim.sys("crew")
	var homes := Facts.unlocked("habitat")
	if crew == null or homes.is_empty() or not Defs.milestone_order.all(func(id: String) -> bool:
			return int(Defs.milestones[id]["tier"]) > 0 or World.milestones_done.has(id)):
		return
	var n := Facts.living()
	# A suggestion for a colony that can feed one more.
	if not crew.has_method("feeds_itself") or not crew.feeds_itself() or f.days_of(false) < LOW_FOOD * (n + 1):
		return
	if n == 0 or n >= CREW_ENOUGH or crew.beds() > n or f.site_where(func(b: Building) -> bool: return b.cls() == "habitat") != null:
		return
	var id := p.cheapest(homes)
	var s := p.place(id, "New astronauts only come when there is a free bed.", f.free_spot(id, f.home()), {})
	# Only once the parts are there: until then the next step is worth more.
	if s["id"] == "place:" + id:
		s = _turn(s, "no_bed", "Room for one more", "")
		s["urgent"] = false
		s["hint"] = "%d astronauts, %d beds" % [n, crew.beds()]
		out.append(s)
