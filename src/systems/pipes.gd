extends Node
## Pipes, valves and tanks. Pipes hold nothing themselves: pipes that touch form a network, and each tick
## a network moves whole units of fluid from outputs to inputs, up to its flow rate.
##
## Order of supply: machine outputs first, then tanks. Order of demand: machines first, then tanks with
## what is left over. Within each group everyone takes turns.
##
## Saved in Building: a tank's contents in `inv` (one fluid at a time), a valve's setting in data.open.

const Shapes := preload("res://src/systems/logistics/shapes.gd")
const CLASSES := ["pipe", "valve"]
## Units a second through one network, unless the pipe's params.flow says otherwise.
const FLOW := 6.0


class Net extends RefCounted:
	var cells: int = 0
	var flow: float = FLOW
	var budget: float = 0.0
	var makers: Array = []      # buildings with an output on this network
	var users: Array = []       # buildings with an input on it
	var tanks: Array = []
	## Whose turn is next.
	var maker_turn: int = 0
	var user_turn: int = 0
	var tank_turn: int = 0
	## What ran through it last, for the tint.
	var fluid: String = ""


var _nets: Array = []
var _net_of: Dictionary = {}      # building id of a pipe or open valve -> Net
var _mask: Dictionary = {}        # building id of a pipe, valve or bridge -> joined map directions, for drawing
var _known: Dictionary = {}       # building id -> built, for everything that matters to pipes
var _stale: bool = true
var _shapes := Shapes.new()


func _ready() -> void:
	World.building_added.connect(_on_changed)
	World.building_changed.connect(_on_changed)
	World.building_removed.connect(_on_removed)
	World.building_moved.connect(_on_moved)
	World.world_reset.connect(_forget)


func new_game() -> void:
	_forget()


func _forget() -> void:
	_nets.clear()
	_net_of.clear()
	_mask.clear()
	_known.clear()
	_stale = true


func _matters(b: Building) -> bool:
	var c := b.cls()
	if CLASSES.has(c) or c == "tank" or c == "belt_bridge":
		return true
	for p in b.def.get("ports", []):
		if p["kind"] == "pipe":
			return true
	return false


func _on_changed(b: Building) -> void:
	if not _stale and _known.get(b.id) != b.built and _matters(b):
		_stale = true


func _on_removed(b: Building) -> void:
	if _known.has(b.id):
		_stale = true


func _on_moved(b: Building) -> void:
	if _matters(b):
		_stale = true


# ---------------------------------------------------------------- networks

static func is_open(b: Building) -> bool:
	return b.cls() != "valve" or b.data.get("open", true)


## The pipe or valve met when leaving a cell in direction `dir`, looking through belt bridges that are
## crossed at right angles. null when there is none.
func _pipe_towards(from: Vector2i, level: int, dir: int) -> Building:
	var c := from
	for i in 16:
		c += Iso.DIRS[dir]
		var b := World.object_at(c, level)
		if b == null:
			return null
		if b.cls() == "belt_bridge" and ((b.facing ^ dir) & 1) == 1:
			continue
		return b if CLASSES.has(b.cls()) else null
	return null


func _sync() -> void:
	if not _stale:
		return
	_stale = false
	# Networks that survive keep their tint and their place in the turn order as well as they can.
	var before := _net_of
	_nets = []
	_net_of = {}
	_mask = {}
	_known = {}
	var pipes: Array = []
	var ends: Array = []
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if not _matters(b):
			continue
		_known[id] = b.built
		if CLASSES.has(b.cls()):
			pipes.append(b)
		elif b.cls() == "belt_bridge":
			for d: int in [(b.facing + 1) & 3, (b.facing + 3) & 3]:
				if _pipe_towards(b.cell, b.level, d) != null:
					_mask[id] = int(_mask.get(id, 0)) | (1 << d)
		else:
			ends.append(b)
	for start: Building in pipes:
		var mask := 0
		for d in 4:
			if _pipe_towards(start.cell, start.level, d) != null:
				mask |= 1 << d
		_mask[start.id] = int(_mask.get(start.id, 0)) | mask
		if not start.built or not is_open(start) or _net_of.has(start.id):
			continue
		var net := Net.new()
		net.flow = 0.0
		_nets.append(net)
		var queue: Array = [start]
		_net_of[start.id] = net
		while not queue.is_empty():
			var b: Building = queue.pop_back()
			net.cells += 1
			net.flow = maxf(net.flow, float(b.def["params"].get("flow", FLOW)))
			if net.fluid == "" and before.has(b.id):
				net.fluid = before[b.id].fluid
				net.budget = before[b.id].budget
			for d in 4:
				var n := _pipe_towards(b.cell, b.level, d)
				if n != null and n.built and is_open(n) and not _net_of.has(n.id):
					_net_of[n.id] = net
					queue.append(n)
	for b: Building in ends:
		for e: Array in _ends_of(b):
			var pipe := _pipe_towards(e[0], b.level, e[1])
			if pipe == null:
				continue
			# Draw the joint on the pipe right next to the port; through a bridge it is the bridge that shows.
			_mask[pipe.id] = int(_mask.get(pipe.id, 0)) | (1 << ((int(e[1]) + 2) & 3))
			var net: Net = _net_of.get(pipe.id)
			if net == null or not b.built:
				continue
			var list: Array = net.tanks if b.cls() == "tank" else net.makers if e[2] == "out" else net.users
			if not list.has(b):
				list.append(b)


## Places a building can meet a pipe: [cell on its edge, direction out, "in" | "out"].
## A tank without ports joins pipes on every side.
func _ends_of(b: Building) -> Array:
	var out: Array = []
	for p in b.ports():
		if p["kind"] == "pipe":
			out.append([p["cell"], p["dir"], p["io"]])
	if out.is_empty() and b.cls() == "tank":
		var own := b.cells()
		for c in own:
			for d in 4:
				if not own.has(c + Iso.DIRS[d]):
					out.append([c, d, "in"])
	return out


# ---------------------------------------------------------------- flow

func tick(dt: float) -> void:
	_sync()
	for net: Net in _nets:
		if net.makers.is_empty() and net.tanks.is_empty():
			continue
		if net.users.is_empty() and net.tanks.is_empty():
			continue
		# A quiet network saves up at most one unit, not a flood.
		net.budget = minf(net.budget + net.flow * dt, 1.0 + net.flow * dt)
		while net.budget >= 1.0:
			if not _move_one(net):
				break
			net.budget -= 1.0


## Moves a single unit. Returns false when nobody can give or nobody will take.
func _move_one(net: Net) -> bool:
	var n := net.makers.size()
	for i in n:
		var k := (net.maker_turn + i) % n
		var maker: Building = net.makers[k]
		var fluid := World.output_item(maker, "pipe")
		if fluid != "" and _give(net, fluid, true):
			World.take(maker, fluid, 1)
			net.maker_turn = k + 1
			net.fluid = fluid
			return true
	n = net.tanks.size()
	for i in n:
		var k := (net.tank_turn + i) % n
		var tank: Building = net.tanks[k]
		var fluid := tank_fluid(tank)
		# Tanks feed machines but not one another, or they would pass the same water round for ever.
		if fluid != "" and _give(net, fluid, false):
			World.take(tank, fluid, 1)
			net.tank_turn = k + 1
			net.fluid = fluid
			return true
	return false


func _give(net: Net, fluid: String, into_tanks: bool) -> bool:
	var n := net.users.size()
	for i in n:
		var k := (net.user_turn + i) % n
		if World.accepts(net.users[k], fluid) and World.insert(net.users[k], fluid, 1) == 1:
			net.user_turn = k + 1
			return true
	if into_tanks:
		# The emptiest tank first, so several fill evenly.
		var best: Building = null
		var low := 1.0
		for tank: Building in net.tanks:
			if World.accepts(tank, fluid) and fill(tank) < low:
				low = fill(tank)
				best = tank
		if best != null:
			return World.insert(best, fluid, 1) == 1
	return false


static func tank_fluid(b: Building) -> String:
	for k in b.inv:
		if int(b.inv[k]) > 0:
			return k
	return ""


static func fill(b: Building) -> float:
	return float(b.count(b.inv)) / maxf(1.0, float(b.def.get("capacity", 0)))


# ---------------------------------------------------------------- for other systems

func port_connected(b: Building, port_index: int) -> bool:
	var ports := b.ports()
	if port_index < 0 or port_index >= ports.size() or ports[port_index]["kind"] != "pipe":
		return false
	var pipe := _pipe_towards(ports[port_index]["cell"], b.level, ports[port_index]["dir"])
	return pipe != null and pipe.built


## The pipes a building is joined to: every pipe and valve, planned ones too, that hangs together with the pipe
## at one of its ports. `io` "in" or "out" looks at those ports first. Empty when no port has a pipe.
func network_at(b: Building, io: String = "") -> Array:
	var ports := b.ports().filter(func(p: Dictionary) -> bool: return p["kind"] == "pipe")
	var mine := ports.filter(func(p: Dictionary) -> bool: return p["io"] == io)
	for p in (mine if not mine.is_empty() else ports):
		var first := _pipe_towards(p["cell"], b.level, p["dir"])
		if first == null:
			continue
		var found: Array = [first]
		var known := {first.id: true}
		var i := 0
		while i < found.size():
			for d in 4:
				var n := _pipe_towards(found[i].cell, found[i].level, d)
				if n != null and not known.has(n.id):
					known[n.id] = true
					found.append(n)
			i += 1
		return found
	return []


## Everything that puts something into the pipes leading to `b`: pumps, machines and tanks that hold something.
func sources_of(b: Building) -> Array:
	_sync()
	var out: Array = []
	for net: Net in _nets:
		if net.users.has(b):
			out.append_array(net.makers)
			out.append_array(net.tanks.filter(func(t: Building) -> bool: return tank_fluid(t) != ""))
	return out


## Same as the belts system: a list of pieces for World.place.
func plan_route(def_id: String, from: Vector2i, to: Vector2i, level: int) -> Array:
	var belts := Sim.sys("belts")
	return belts.plan_route(def_id, from, to, level) if belts != null else []


func describe(b: Building) -> String:
	match b.cls():
		"pipe", "valve":
			_sync()
			var closed := b.cls() == "valve" and not is_open(b)
			if closed:
				return "Closed. Nothing flows through."
			var net: Net = _net_of.get(b.id)
			if net == null:
				return ""
			var what := Defs.item_name(net.fluid) if net.fluid != "" else "Empty"
			return "%s. Up to %d units a second." % [what, roundi(net.flow)]
		"tank":
			var fluid := tank_fluid(b)
			if fluid == "":
				return "Empty. Holds %d units of one fluid." % int(b.def.get("capacity", 0))
			return "%s: %d of %d." % [Defs.item_name(fluid), b.count(b.inv), int(b.def.get("capacity", 0))]
	return ""


func actions(b: Building) -> Array:
	if b.cls() == "valve":
		return [{"id": "toggle", "label": "Close valve" if is_open(b) else "Open valve"}]
	if b.cls() == "tank" and tank_fluid(b) != "":
		return [{"id": "empty", "label": "Empty tank"}]
	return []


func do_action(b: Building, id: String) -> void:
	if b.cls() == "valve" and id == "toggle":
		b.data["open"] = not is_open(b)
		_stale = true
		World.building_changed.emit(b)
	elif b.cls() == "tank" and id == "empty":
		b.inv.clear()
		World.building_changed.emit(b)


# ---------------------------------------------------------------- drawing

func collect_draw(view: WorldView, out: Array) -> void:
	_sync()
	if _known.is_empty():
		return
	_shapes.begin()
	var rot := view.rot
	for b: Building in view.visible_buildings:
		if not _known.has(b.id) or b.def["sprite"] != "":
			continue
		var c := b.cls()
		if c != "pipe" and c != "valve" and c != "tank" and (c != "belt_bridge" or not _mask.has(b.id)):
			continue
		var look := Shapes.Look.BUILT
		if not b.built:
			look = Shapes.Look.BLUEPRINT
		elif b.remove_marked:
			look = Shapes.Look.REMOVING
		var body: Color = b.def.get("tint", Shapes.PIPE) if c != "belt_bridge" else Shapes.PIPE
		if c == "tank":
			var fluid := tank_fluid(b)
			var foot := Vector2(Iso.footprint(b.size(), b.facing))
			_shapes.put(b.centre(), rot, b.level, _shapes.tank(foot, ceilf(fill(b) * 10.0) / 10.0, _colour(fluid, 1.0), body, look))
			continue
		var m := int(_mask.get(b.id, 0))
		var turned := ((m << rot) | (m >> (4 - rot))) & 15
		var net: Net = _net_of.get(b.id)
		var valve := 0 if c != "valve" else 1 if is_open(b) else 2
		_shapes.put(Vector2(b.cell), rot, b.level, _shapes.pipe(turned, _colour(net.fluid if net != null else "", 0.6), body, valve, look))
	Shapes.show(view, out, _shapes.finish())


func _colour(fluid: String, strength: float) -> Color:
	if fluid == "":
		return Color(0, 0, 0, 0)
	var c: Color = Defs.items.get(fluid, {}).get("color", Color.WHITE)
	return Color(c.r, c.g, c.b, strength)
