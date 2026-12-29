extends RefCounted
## Colonies from the time when poles gave power to everything around them. Once such a save is read in, cables are thought
## out from the generators of each old grid to all it fed, and laid at no cost in one go. Each new cable starts at the
## nearest point of those before it, so none has to cross another. The poles are taken down and paid back.
##
## What lay behind a switch box still does: its cables start at the switch and are kept apart from the rest, so the
## switch goes on turning it on and off. Where no way leads through a switch that is on, the cable goes past it.
##
## start(), then go(cells) until it says it is done, then lay(steps) until it does, then left(). Nothing changes in the
## world before lay().

const Grid := preload("res://src/systems/power/grid.gd")
const Plan := preload("res://src/systems/power/plan.gd")
## What a pole gave power to and how far the next one could be, in cells along the longer axis.
const RANGE := 4
const LINK := 8
const TOWER_RANGE := 3
const TOWER_LINK := 30
## Generators and batteries were poles of this range.
const SOURCE_RANGE := 3
## Cells looked at for one cable before giving up.
const SEARCH := 6000
## Setting out for one more counts as so many cells.
const SET_OUT := 60

var _cable: String = ""
var _box: String = ""
var _plan := Plan.new()
## Areas that hang together without any switch: {things: [Building], live: has a generator, on: ids to start from, switches: [ids]}.
var _areas: Array = []
## Switch id -> [areas beside it]
var _doors: Dictionary = {}
var _wired: Array = []
## [[building, area], ...] of the area at work, the nearest first, and who is being joined.
var _todo: Array = []
var _now: Array = []
## Everything that is to get a cable.
var _all: Array = []
## How many of the cables are laid, -1 while the poles still stand.
var laid: int = -1


## Looks at the old grids. False when there are none.
func start() -> bool:
	for id in Defs.buildings:
		var def: Dictionary = Defs.buildings[id]
		if not def.get("retired", false) and not id.begins_with("t_"):
			if def["class"] == "cable": _cable = id
			if def["class"] == "pole": _box = id
	if _cable == "" or _box == "":
		return false
	_find_areas()
	for area in _areas:
		if area["live"]:
			_open(area)
	return not _wired.is_empty()


## Distance in cells between two footprints along the longer axis; 1 when they touch.
static func _gap(a: Building, b: Building) -> int:
	var sa := Iso.footprint(a.size(), a.facing)
	var sb := Iso.footprint(b.size(), b.facing)
	var dx := maxi(b.cell.x - (a.cell.x + sa.x - 1), a.cell.x - (b.cell.x + sb.x - 1))
	var dy := maxi(b.cell.y - (a.cell.y + sa.y - 1), a.cell.y - (b.cell.y + sb.y - 1))
	return maxi(0, maxi(dx, dy))


static func _reach(b: Building) -> int:
	return SOURCE_RANGE if Grid.is_source(b) else TOWER_RANGE if b.def.get("retired", false) else RANGE


static func _linked(a: Building, b: Building) -> bool:
	var link := mini(TOWER_LINK if a.def.get("retired", false) else LINK, TOWER_LINK if b.def.get("retired", false) else LINK)
	if Grid.is_source(a) or Grid.is_source(b):
		link = maxi(_reach(a), _reach(b))
	return _gap(a, b) <= link


func _find_areas() -> void:
	var nodes: Array[Building] = []
	var switches: Array[Building] = []
	var leaves: Array[Building] = []
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if b.cls() == "pole":
			_plan.going[b.id] = true
		if Grid.is_consumer(b) or Grid.is_source(b) and not b.built:
			leaves.append(b)
		elif b.cls() == "switch" and b.built:
			switches.append(b)
		elif b.built and Grid.takes_cable(b):
			nodes.append(b)
	var parent := {}
	for b in nodes:
		parent[b.id] = b.id
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			if _linked(nodes[i], nodes[j]):
				Grid._unite(parent, nodes[i].id, nodes[j].id)
	var of := {}
	for b in nodes:
		var root := Grid._find(parent, b.id)
		if not of.has(root):
			of[root] = _new_area()
		of[b.id] = of[root]
		if Grid.is_source(b):
			of[root]["things"].append(b)
			of[root]["live"] = true
	for s in switches:
		_doors[s.id] = []
		for b in nodes:
			if _linked(s, b) and not _doors[s.id].any(func(a: Dictionary) -> bool: return is_same(a, of[b.id])):
				_join_door(s, of[b.id])
	# Two switches in a row have a piece of line between them.
	for i in switches.size():
		for j in range(i + 1, switches.size()):
			var x: Array = _doors[switches[i].id]
			if _linked(switches[i], switches[j]) and not _doors[switches[j].id].any(func(a: Dictionary) -> bool: return x.any(func(o: Dictionary) -> bool: return is_same(a, o))):
				var between := _new_area()
				_join_door(switches[i], between)
				_join_door(switches[j], between)
	for u in leaves:
		var near := 1 << 30
		var home := {}
		for b in nodes:
			var far := _gap(u, b)
			if far <= _reach(b) and (far < near or of[b.id]["live"] and not home["live"]) and (home.is_empty() or of[b.id]["live"] or not home["live"]):
				near = far
				home = of[b.id]
		if home.is_empty():
			# Only a switch gave power to it.
			for s in switches:
				if _gap(u, s) <= RANGE and _gap(u, s) < near:
					near = _gap(u, s)
					home = _own_area(s)
		if not home.is_empty():
			home["things"].append(u)
	for i in _areas.size():
		_areas[i]["net"] = i
		for b: Building in _areas[i]["things"]:
			_plan.owner[b.id] = [i]
	for id in _doors:
		_plan.owner[id] = _doors[id].map(func(a: Dictionary) -> int: return a["net"])


func _new_area() -> Dictionary:
	_areas.append({"things": [], "live": false, "on": {}, "doors": [], "net": 0, "lone": false})
	return _areas[-1]


func _join_door(s: Building, area: Dictionary) -> void:
	_doors[s.id].append(area)
	area["doors"].append(s)


## The area of what stands round a switch without any pole.
func _own_area(s: Building) -> Dictionary:
	for a in _doors[s.id]:
		if a["lone"]:
			return a
	var a := _new_area()
	a["lone"] = true
	_join_door(s, a)
	return a


## Begins with an area: all its things, and the switches on its rim, are joined to where it starts.
func _open(area: Dictionary, from: Building = null) -> void:
	if _wired.any(func(a: Dictionary) -> bool: return is_same(a, area)):
		return
	_wired.append(area)
	var first: Building = from if from != null else area["things"].filter(func(b: Building) -> bool: return b.built and Grid.is_source(b))[0]
	area["on"][first.id] = true
	var list: Array = area["things"] + area["doors"]
	_all.append_array(area["things"])
	list.erase(first)
	# The nearest to what is joined already comes next.
	var near := {}
	for b: Building in list:
		near[b] = b.centre().distance_squared_to(first.centre())
	while not near.is_empty():
		var next: Building = null
		for b: Building in near:
			if next == null or near[b] < near[next]:
				next = b
		near.erase(next)
		_todo.append([next, area])
		for b: Building in near:
			near[b] = minf(near[b], b.centre().distance_squared_to(next.centre()))


## Looks at up to `cells` more cells. Returns whether everything is thought out.
func go(cells: int) -> bool:
	while cells > 0:
		if _now.is_empty():
			if _todo.is_empty():
				return true
			_now = _todo.pop_front()
			if not _plan.begin(_now[0], _now[1]["on"], SEARCH, true, _now[1]["net"]):
				_joined(true)
				continue
		var before: int = _plan.seeker.visits
		if _plan.seeker.go(cells):
			_joined(_plan.finish(_now[1]["net"]))
		# Setting out costs something as well.
		cells -= _plan.seeker.visits - before + SET_OUT
	return _now.is_empty() and _todo.is_empty()


## Another colony is started before this one is done.
func drop() -> void:
	if _plan.seeker != null:
		_plan.seeker._end()


func _joined(ok: bool) -> void:
	var b: Building = _now[0]
	var area: Dictionary = _now[1]
	_now = []
	if b.cls() != "switch":
		# What only uses power passes none on, and a plan does not yet.
		if ok:
			if b.built and Grid.is_source(b):
				area["on"][b.id] = true
		elif area.get("behind") != null and _on(area["behind"]):
			_go_past(b, area)
		return
	if ok:
		area["on"][b.id] = true
	for other in _doors[b.id]:
		if is_same(other, area) or _wired.any(func(a: Dictionary) -> bool: return is_same(a, other)):
			continue
		other["behind"] = b
		other["before"] = area
		if ok:
			_open(other, b)
		elif not _on(b):
			# It had no power, and gets none past a closed switch.
			_wired.append(other)
			_all.append_array(other["things"])
		else:
			# No way to the switch: its area becomes part of the one before.
			area["things"].append_array(other["things"])
			_wired.append(other)
			_all.append_array(other["things"])
			for t: Building in other["things"]:
				_plan.owner[t.id] = [area["net"]]
				_todo.append([t, area])


static func _on(s: Building) -> bool:
	return Grid.is_on(s)


## No way from the switch to this one: it is joined to the network before the switch.
func _go_past(b: Building, area: Dictionary) -> void:
	_plan.owner[b.id] = [area["before"]["net"]]
	_todo.append([b, area["before"]])


func steps() -> int:
	return _plan.steps.size()


## Takes the poles down, then lays up to `n` more cables. Returns whether all of them lie.
func lay(n: int) -> bool:
	if laid < 0:
		laid = 0
		for id in _plan.going:
			if World.buildings.has(id):
				World.remove(World.buildings[id], true)
	while n > 0 and laid < steps():
		_plan.lay(laid, _cable, _box, true)
		laid += 1
		n -= 1
	return laid >= steps()


## How many buildings have no cable in the end.
func left(power: Object) -> int:
	var g: Dictionary = power.grid.planned()
	return _all.filter(func(b: Building) -> bool:
		return World.buildings.get(b.id) == b and Grid.is_consumer(b) and not g["cut"].has(b.id) and g["of"].get(b.id, {}).get("gens", []).is_empty() \
				and g["of"].get(b.id, {}).get("batteries", []).is_empty()).size()


## What is still to be laid, as plain data, and what goes on from there.
func rest() -> Dictionary:
	var list: Array = _plan.steps.slice(laid).map(func(s: Dictionary) -> Dictionary:
		return {"from": World.pack(s["from"]), "box": World.pack(s["box"]), "to": World.pack(s["to"]), "path": s["path"].map(World.pack)})
	return {"cable": _cable, "pole": _box, "steps": list, "all": _all.map(func(b: Building) -> int: return b.id)}


func go_on(saved: Dictionary) -> void:
	_cable = saved["cable"]
	_box = saved["pole"]
	laid = 0
	for s in saved["steps"]:
		_plan.steps.append({"from": World.unpack(s["from"]), "box": World.unpack(s["box"]), "to": World.unpack(s["to"]), "path": s["path"].map(World.unpack)})
	for id in saved["all"]:
		if World.buildings.has(int(id)):
			_all.append(World.buildings[int(id)])
