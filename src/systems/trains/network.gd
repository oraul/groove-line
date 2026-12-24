extends RefCounted
## The track as a graph: which cells join, which way trains may run and where they stop.
##
## A cell on a level is one number, see key_of(). Track joins every built track cell next to it on the
## same level.
##
## ONE-WAY LOOPS. Every piece of track that is part of a loop gets one fixed direction of travel, the
## same for all trains, chosen so that every cell of the loop can still be reached from every other.
## Trains on a loop therefore only ever follow each other. Track that is not part of a loop is a single
## line: it runs both ways, and connected single line cells form a section that only one train at a time
## may be in (see driver.gd).

const LEVEL := World.W * World.H

## Cell keys with built track.
var track: Dictionary = {}
## Building id -> built station.
var stations: Dictionary = {}
## key -> Array of neighbouring track keys.
var links: Dictionary = {}
## key -> Array of keys a train may go on to.
var onward: Dictionary = {}
## key -> number of its single line section, 0 for cells on a loop.
var section: Dictionary = {}
## key -> index into nets.
var net_of: Dictionary = {}
## Connected pieces of track: {ring: cells on loops, room: trains that fit, stations: Array[Building], orders: Dictionary}.
var nets: Array = []


static func key_of(c: Vector2i, level: int = 0) -> int:
	return c.y * World.W + c.x + level * LEVEL


static func cell_of(key: int) -> Vector2i:
	var k := key % LEVEL
	return Vector2i(k % World.W, k / World.W)


static func level_of(key: int) -> int:
	return key / LEVEL


func clear() -> void:
	for d in [track, stations, links, onward, section, net_of]:
		d.clear()
	nets.clear()


## Works everything out again from `track` and `stations`.
func build() -> void:
	links.clear(); onward.clear(); section.clear(); net_of.clear(); nets.clear()
	var keys: Array = track.keys()
	keys.sort()
	for k in keys:
		var c := cell_of(k)
		var near: Array = []
		for d in Iso.DIRS:
			var n := c + d
			if World.in_bounds(n) and track.has(key_of(n, level_of(k))):
				near.append(key_of(n, level_of(k)))
		links[k] = near
		onward[k] = []
	var bridges := _find_bridges(keys)
	_orient_loops(keys, bridges)
	_mark_sections(keys)
	for net in nets:
		# A loop needs plenty of free track to keep moving; each further loop keeps one place open.
		net["room"] = maxi(1, int(net["ring"]) / 16 - maxi(0, int(net["loops"]) - 1))
	for id in stations:
		var b: Building = stations[id]
		var seen := {}
		for k in stop_keys(b):
			if not seen.has(net_of[k]):
				seen[net_of[k]] = true
				nets[net_of[k]]["stations"].append(b)


## Depth-first search that finds the links whose loss would cut the track in two. Also fills net_of.
func _find_bridges(keys: Array) -> Dictionary:
	var bridges := {}
	var seen := {}
	var low := {}
	var parent := {}
	var at := {}
	for root in keys:
		if seen.has(root):
			continue
		var net := nets.size()
		nets.append({"ring": 0, "loops": 0, "room": 1, "stations": [], "orders": {}})
		var stack: Array = [root]
		seen[root] = seen.size(); low[root] = seen[root]; parent[root] = -1; at[root] = 0; net_of[root] = net
		while not stack.is_empty():
			var u: int = stack.back()
			if at[u] < links[u].size():
				var v: int = links[u][at[u]]
				at[u] += 1
				if v == parent[u]:
					continue
				if seen.has(v):
					low[u] = mini(low[u], seen[v])
				else:
					seen[v] = seen.size(); low[v] = seen[v]; parent[v] = u; at[v] = 0; net_of[v] = net
					stack.append(v)
			else:
				stack.pop_back()
				var p: int = parent[u]
				if p >= 0:
					low[p] = mini(low[p], low[u])
					if low[u] > seen[p]:
						bridges[Vector2i(p, u)] = true
						bridges[Vector2i(u, p)] = true
	return bridges


## Gives loop track its direction: away from the first cell along the search tree, back along the rest.
func _orient_loops(keys: Array, bridges: Dictionary) -> void:
	var order := {}
	var parent := {}
	var at := {}
	for root in keys:
		var in_loop := false
		for v in links[root]:
			if bridges.has(Vector2i(root, v)):
				onward[root].append(v)
			else:
				in_loop = true
		if not in_loop or order.has(root):
			continue
		var net: Dictionary = nets[net_of[root]]
		net["loops"] += 1
		var stack: Array = [root]
		order[root] = order.size(); parent[root] = -1; at[root] = 0
		while not stack.is_empty():
			var u: int = stack.back()
			if at[u] == 0:
				section[u] = 0
				net["ring"] += 1
			if at[u] >= links[u].size():
				stack.pop_back()
				continue
			var v: int = links[u][at[u]]
			at[u] += 1
			if bridges.has(Vector2i(u, v)) or v == parent[u]:
				continue
			if not order.has(v):
				order[v] = order.size(); parent[v] = u; at[v] = 0
				onward[u].append(v)
				stack.append(v)
			elif order[v] < order[u]:
				onward[u].append(v)


func _mark_sections(keys: Array) -> void:
	var count := 0
	for root in keys:
		if section.has(root):
			continue
		count += 1
		section[root] = count
		var todo: Array = [root]
		while not todo.is_empty():
			var u: int = todo.pop_back()
			for v in links[u]:
				if not section.has(v):
					section[v] = count
					todo.append(v)


## The track cells a train can stop at for a station: those next to it, preferring sides without ports.
func stop_keys(b: Building) -> Array:
	var ports := {}
	for p in b.ports():
		ports[p["to"]] = true
	var good: Array = []
	var other: Array = []
	for c in b.cells():
		for d in Iso.DIRS:
			var k := key_of(c + d, b.level)
			if World.in_bounds(c + d) and track.has(k) and not good.has(k) and not other.has(k):
				if ports.has(c + d): other.append(k)
				else: good.append(k)
	return good if not good.is_empty() else other


## The networks a station can be reached on.
func nets_of(b: Building) -> Array:
	var out: Array = []
	for i in nets.size():
		if nets[i]["stations"].has(b):
			out.append(i)
	return out


## Stations of a network that handle `cargo` and are not left out, in the order trains visit them.
func order(net: int, cargo: String) -> Array:
	var orders: Dictionary = nets[net]["orders"]
	if orders.has(cargo):
		return orders[cargo]
	var left: Array = []
	for b in nets[net]["stations"]:
		if cargo_of(b) == cargo and b.data.get("stop", true):
			left.append(b)
	left.sort_custom(func(x: Building, y: Building) -> bool: return x.id < y.id)
	var out: Array = []
	var here: Building = left.pop_front()
	while here != null:
		out.append(here.id)
		here = _nearest(here, left)
		left.erase(here)
	orders[cargo] = out
	return out


static func cargo_of(b: Building) -> String:
	return b.def.get("params", {}).get("cargo", "solid")


func _nearest(from: Building, among: Array) -> Building:
	if among.is_empty():
		return null
	var goal := {}
	for b in among:
		for k in stop_keys(b):
			if not goal.has(k):
				goal[k] = b
	var todo: Array = stop_keys(from)
	var seen := {}
	for k in todo:
		seen[k] = true
	var i := 0
	while i < todo.size():
		var u: int = todo[i]
		i += 1
		if goal.has(u):
			return goal[u]
		for v in onward.get(u, []):
			if not seen.has(v):
				seen[v] = true
				todo.append(v)
	return among[0]


## Shortest way from a cell to any of `goals` without first stepping back to `behind`.
## Returns the cells after `from`, or null when there is no way.
func route(from: int, behind: int, goals: Dictionary) -> Variant:
	if goals.has(from):
		return []
	var came := {from: -1}
	var todo: Array = [from]
	var i := 0
	while i < todo.size():
		var u: int = todo[i]
		i += 1
		for v in onward.get(u, []):
			if came.has(v) or (u == from and v == behind):
				continue
			came[v] = u
			if goals.has(v):
				var path: Array = []
				while v != from:
					path.push_front(v)
					v = came[v]
				return path
			todo.append(v)
	return null
