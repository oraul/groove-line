extends RefCounted
## Colonies from the time when poles gave power to everything around them. Once such a save is read in, cables are laid
## at no cost from the generators of each old grid to all it fed. Each new cable starts at the nearest point of those
## that lie there already, so none has to cross another. Poles that no cable needs are taken down and paid back.

const Grid := preload("res://src/systems/power/grid.gd")
## What a pole gave power to and how far the next one could be, in cells along the longer axis.
const RANGE := 4
const LINK := 8
const TOWER_RANGE := 3
const TOWER_LINK := 30
## Generators and batteries were poles of this range.
const SOURCE_RANGE := 3


## Returns how many buildings that had power could not be reached, or -1 when there was no grid to replace.
static func replace(power: Object) -> int:
	var cable := ""
	var box := ""
	for id in Defs.buildings:
		var def: Dictionary = Defs.buildings[id]
		if not def.get("retired", false) and not id.begins_with("t_"):
			if def["class"] == "cable": cable = id
			if def["class"] == "pole": box = id
	var old := _old_grids()
	if old.is_empty() or cable == "" or box == "":
		return -1
	for net in old:
		_wire(power, net, cable, box)
	var dark: Array = power.unserved()
	var left := 0
	for net in old:
		left += net[1].filter(func(b: Building) -> bool: return dark.has(b)).size()
	var now: Dictionary = power.grid.planned()["of"]
	for b: Building in World.of_class("pole", false):
		if now.get(b.id, {}).get("cables", []).is_empty():
			World.remove(b, true)
	return left


## Distance in cells between two footprints along the longer axis; 1 when they touch.
static func _gap(a: Building, b: Building) -> int:
	var sa := Iso.footprint(a.size(), a.facing)
	var sb := Iso.footprint(b.size(), b.facing)
	var dx := maxi(b.cell.x - (a.cell.x + sa.x - 1), a.cell.x - (b.cell.x + sb.x - 1))
	var dy := maxi(b.cell.y - (a.cell.y + sa.y - 1), a.cell.y - (b.cell.y + sb.y - 1))
	return maxi(0, maxi(dx, dy))


static func _reach(b: Building) -> int:
	return SOURCE_RANGE if Grid.is_source(b) else TOWER_RANGE if b.def.get("retired", false) else RANGE


## [[sources, consumers], ...] of every grid that had a generator or battery.
static func _old_grids() -> Array:
	var nodes: Array = []
	var users: Array = []
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if b.built and Grid.is_consumer(b):
			users.append(b)
		elif b.built and Grid.takes_cable(b) and Grid.is_on(b):
			nodes.append(b)
	var parent := {}
	for b in nodes:
		parent[b.id] = b.id
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			var a: Building = nodes[i]
			var b: Building = nodes[j]
			var far := _gap(a, b)
			var link := mini(TOWER_LINK if a.def.get("retired", false) else LINK, TOWER_LINK if b.def.get("retired", false) else LINK)
			if Grid.is_source(a) or Grid.is_source(b):
				link = maxi(_reach(a), _reach(b))
			if far <= link:
				Grid._unite(parent, a.id, b.id)
	var grids := {}
	for b in nodes:
		if Grid.is_source(b):
			var root := Grid._find(parent, b.id)
			if not grids.has(root):
				grids[root] = [[], []]
			grids[root][0].append(b)
	for u: Building in users:
		var near := 1 << 30
		var home := -1
		for b in nodes:
			var root := Grid._find(parent, b.id)
			var far := _gap(u, b)
			if grids.has(root) and far <= _reach(b) and far < near:
				near = far
				home = root
		if home >= 0:
			grids[home][1].append(u)
	return grids.values()


## Joins all of one old grid, the nearest first.
static func _wire(power: Object, net: Array, cable: String, box: String) -> void:
	var first: Building = net[0][0]
	var joined: Array[Building] = [first]
	var todo: Array = net[0].slice(1) + net[1]
	while not todo.is_empty():
		var next: Building = todo[0]
		var near := 1e9
		for b: Building in todo:
			for j in joined:
				var far := b.centre().distance_squared_to(j.centre())
				if far < near:
					near = far
					next = b
		todo.erase(next)
		var of: Dictionary = power.grid.planned()["of"]
		if is_same(of.get(next.id, {}), of[first.id]):
			joined.append(next)
			continue
		if join(power, next, cable, box, [of[first.id]]):
			joined.append(next)


## Lays the shortest cable from a network to a building, with a box where one has to split.
static func join(power: Object, b: Building, cable: String, box: String, only: Array) -> bool:
	var way: Dictionary = power.grid.way_to(b, cable, only)
	if way.is_empty():
		return false
	if way["box"] != Grid.NONE:
		World.remove(World.buried_at(way["box"]), false)
		if World.place(box, way["box"], 0, 0, true) == null:
			return false
	Grid.lay(Grid.entries(way["path"], cable, way["from"], way["to"]), true)
	return true
