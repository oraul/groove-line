extends RefCounted
## What the coach says about power: a generator with fuel, then a cable to each machine, with a junction box where one has
## to split, then more generators. guide.gd asks once power is in use, urgent.gd when machines have gone dark.

const Planner := preload("res://src/systems/coach/planner.gd")
const Facts := preload("res://src/systems/coach/facts.gd")
const Words := preload("res://src/systems/coach/words.gd")
const NONE := Vector2i(-1, -1)
const SLOW := "Without power machines run slowly."

var f: Facts
var p: Planner
## The last way that was looked for: [building id, how many buildings stood, the networks then, way].
var _way: Array = []


func _init(facts: Facts, planner: Planner) -> void:
	f = facts
	p = planner


## The next step towards power for everything. {} when all that uses power is joined and there is enough.
func next() -> Dictionary:
	var power := Sim.sys("power")
	if power == null or not power.has_method("unserved") or not World.flags.get("power_grid", false):
		return {}
	var waiting: Array = power.unserved().filter(func(b: Building) -> bool: return b.built)
	var short := _is_short(power)
	if waiting.is_empty() and not short:
		return {}
	var plant := _plant()
	if not plant.is_empty():
		return plant
	if not waiting.is_empty():
		return _cable_to(power, waiting[0], waiting.size())
	# A generator with a network of its own helps the others once it is joined to them.
	var apart: Array = power.apart()
	if not apart.is_empty():
		return _cable_to(power, apart[0], 0)
	return _more()


static func _is_short(power: Object) -> bool:
	if not power.grid_active():
		return false
	var sum: Dictionary = power.summary()
	return float(sum["need"]) > float(sum["gen"]) + 0.01


## A generator that runs. {} once there is one and all have fuel.
func _plant() -> Dictionary:
	var gens := f.built("generator")
	if gens.is_empty():
		for id in Facts.unlocked("generator"):
			var fuel: Array = Defs.buildings[id]["params"].get("fuel", {}).keys()
			# Its fuel first: it has to stand where the crew can carry it.
			if not fuel.is_empty() and f.givers(fuel[0]).is_empty():
				var find := p.source(fuel[0])
				if Planner.usable(find):
					return find
			return p.ensure(id, SLOW, f.fed_spot(id, f.home(), "", fuel.slice(0, 1)))
		return {}
	for g in gens:
		var fuels: Dictionary = g.def["params"].get("fuel", {})
		if fuels.is_empty() or fuels.keys().any(func(k: String) -> bool: return int(g.inv.get(k, 0)) > 0):
			continue
		var name: String = fuels.keys()[0]
		var way := {}
		if not fuels.keys().any(func(k: String) -> bool: return f.is_supplied(k)):
			way = p.source(name)
		elif not fuels.keys().any(func(k: String) -> bool: return f.can_fetch(k, g)):
			way = p.bring(name, g, {})
		if Planner.usable(way):
			way["hint"] = "The %s has run out of %s" % [Words.thing(g.def_id), Words.many(name)]
			return way
	return {}


func _more() -> Dictionary:
	var gens := Facts.unlocked("generator")
	if gens.is_empty():
		return {}
	var id := p.cheapest(gens)
	var fuel: Array = Defs.buildings[id]["params"].get("fuel", {}).keys()
	return p.place(id, "The machines ask for more power than there is. All power plants on one network add up.", f.fed_spot(id, f.home(), "", fuel.slice(0, 1)), {},
		"Build %s" % (Words.a_thing(id) if f.built("generator").is_empty() else "another " + Words.thing(id)))


## A cable to a machine, or from a generator to the others. `left`: how many machines have none.
func _cable_to(power: Object, b: Building, left: int) -> Dictionary:
	var cables := Facts.unlocked("cable")
	var boxes := Facts.unlocked("pole")
	if cables.is_empty():
		return {}
	var hint := "" if left < 2 else "%d machines have no cable yet" % left
	var site := f.site_where(func(x: Building) -> bool: return ["cable", "pole"].has(x.cls()))
	if site != null:
		return p.site_step(site)
	var way := _look(power, b, cables[0])
	var name := Words.thing(b.def_id)
	if way.is_empty():
		return Planner.make("nocable:%d" % b.id, "No way for a cable", "No cable gets to the marked %s. Use Remove on something next to it, or move it to open ground." % name,
			{"target_cell": Vector2i(b.centre()), "building": b.id, "act": false, "blocked": true})
	if way["box"] != NONE:
		if boxes.is_empty():
			return {}
		var s := p.place(boxes[0], "", way["box"], {}, "Split the cable with a junction box")
		if s["id"] == "place:" + boxes[0]:
			s["text"] = "A cable splits only at a %s. Open Build and put one on the marked piece of cable, on the way to the %s." % [Words.thing(boxes[0]), name]
			s["hint"] = hint
			s["mark"] = true
		return s
	var cost := {}
	for item in Defs.buildings[cables[0]]["cost"]:
		cost[item] = int(Defs.buildings[cables[0]]["cost"][item]) * (way["path"].size() + 2)
	if not f.can_pay(cost):
		var parts := p.gather(cost, "the " + Words.thing(cables[0]))
		if not parts.is_empty():
			if parts["id"].begins_with("wait:"):
				parts["title"] = "Save up for a cable"
			return parts
	var start: Building = power.Grid.thing_at(way["from"])
	var where := "the open end of the marked cable" if start == null else "the marked " + Words.thing(start.def_id)
	return Planner.make("cable:%d" % b.id, "Lay a cable to the %s" % name if left > 0 else "Join the power plants",
		"%s Open Build, choose the %s, tap %s and then the %s." % ["A machine has power only when a cable reaches it." if left > 0 else "Power plants on one network add up.",
			Words.thing(cables[0]), where, name],
		{"sheet": "build", "def_id": cables[0], "ends": [way["from"], Vector2i(b.centre())], "target_cell": way["from"], "hint": hint, "mark": true})


## Looking for a way costs time, so the answer is kept until something is built.
func _look(power: Object, b: Building, cable: String) -> Dictionary:
	var now: Dictionary = power.grid.planned()
	if _way.is_empty() or _way[0] != b.id or _way[1] != World.buildings.size() or not is_same(_way[2], now):
		_way = [b.id, World.buildings.size(), now, power.way_to(b, cable)]
	return _way[3]
