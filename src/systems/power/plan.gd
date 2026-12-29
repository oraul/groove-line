extends RefCounted
## Cables and boxes thought out one after another before any of them is laid, so that none crosses another. Each step is
## as from Grid.way_to(). Used by "Connect power" and for old saves.
##
## Lines of different `net` numbers are kept apart: none is split for another, and no box touches what belongs to one.

const Grid := preload("res://src/systems/power/grid.gd")
const Seeker := preload("res://src/systems/power/seeker.gd")
const Words := preload("res://src/systems/production/words.gd")
const NONE := Vector2i(-1, -1)

## [{from, box, path, to}, ...] in the order they are to be laid.
var steps: Array = []
## Ids of buildings that will be taken away before.
var going: Dictionary = {}
## Building id -> the numbers of the networks it belongs to, for whoever has more than one.
var owner: Dictionary = {}
## Ids of buildings that got their cable while another one was looked at.
var served: Dictionary = {}
## What is being looked for: call go() on it, then finish().
var seeker: Seeker = null

## Cell -> [1 box or 2 cable, net]
var _cells: Dictionary = {}


## Sets out to join a building to what is in `on` (ids) or was planned for `net`. False when nothing is left to do for it.
func begin(b: Building, on: Dictionary, most: int, split: bool = true, net: int = 0) -> bool:
	if Grid.takes_cable(b) and _beside_box(b, on, net):
		return false
	seeker = Seeker.new()
	seeker.start(b, on, most, split, self, net)
	return true


## Takes over what was found. Returns whether there was a way.
func finish(net: int = 0) -> bool:
	var way := seeker.way
	if way.is_empty():
		return false
	steps.append(way)
	if way["box"] != NONE:
		_cells[way["box"]] = [1, net]
	for c in way["path"]:
		_cells[c] = [2, net]
	return true


## All at once. Returns whether the building is joined.
func join(b: Building, on: Dictionary, most: int, split: bool = true, net: int = 0) -> bool:
	if not begin(b, on, most, split, net):
		return true
	seeker.go(most)
	return finish(net)


## A box takes in whatever touches it.
func _beside_box(b: Building, on: Dictionary, net: int) -> bool:
	for c in b.cells():
		for d in Iso.DIRS:
			if at(c + d, net) == 1:
				return true
			var t := Grid.thing_at(c + d)
			if t != null and t != b and on.has(t.id) and (Grid.is_box(t) or Grid.is_box(b)):
				return true
	return false


# ---------------------------------------------------------------- asked by the seeker

## 0 nothing planned here, 1 a box and 2 a cable of this network, 3 something of another one.
func at(c: Vector2i, net: int) -> int:
	var e: Array = _cells.get(c, [])
	return 0 if e.is_empty() else e[0] if e[1] == net else 3


func gone(b: Building) -> bool:
	return going.has(b.id)


func cells(net: int) -> Array:
	return _cells.keys().filter(func(c: Vector2i) -> bool: return _cells[c][1] == net)


## Whether a box on a cell would join nothing that belongs to another network.
func may_box(c: Vector2i, net: int) -> bool:
	for d in Iso.DIRS:
		var e: Array = _cells.get(c + d, [])
		if not e.is_empty() and e[0] == 1 and e[1] != net:
			return false
		var t := Grid.thing_at(c + d)
		if t != null and owner.has(t.id) and not owner[t.id].has(net):
			return false
	return true


# ---------------------------------------------------------------- what comes of it

func cables() -> int:
	return steps.reduce(func(n: int, s: Dictionary) -> int: return n + s["path"].size(), 0)


func boxes() -> int:
	return steps.reduce(func(n: int, s: Dictionary) -> int: return n + (1 if s["box"] != NONE else 0), 0)


func cost(cable: String, box: String) -> Dictionary:
	var out := {}
	for e in [[cable, cables()], [box, boxes()]]:
		if e[1] > 0:
			for k in Defs.buildings[e[0]]["cost"]:
				out[k] = int(out.get(k, 0)) + int(Defs.buildings[e[0]]["cost"][k]) * e[1]
	return out


## "7 cables and 1 junction box"
func words() -> String:
	var parts: Array = []
	for e in [[cables(), "cable", "cables"], [boxes(), "junction box", "junction boxes"]]:
		if e[0] > 0:
			parts.append("%d %s" % [e[0], e[1] if e[0] == 1 else e[2]])
	return Words.list(parts)


## Whether all of it still has room.
func still_fits() -> bool:
	for s in steps:
		for c in s["path"]:
			if not Seeker.may_lie(c, self):
				return false
		if s["box"] != NONE and not _cells.has(s["box"]) and Grid.cable_at(s["box"]) == null:
			return false
	return true


## Lays step `i`: the box first, then the cable. With `instant` it stands at once and costs nothing.
func lay(i: int, cable: String, box: String, instant: bool = false) -> Array:
	var s: Dictionary = steps[i]
	var out: Array = []
	if s["box"] != NONE:
		var b := Grid.put_box(s["box"], box, instant)
		if b == null:
			return out
		out.append(b)
	return out + Grid.lay(Grid.entries(s["path"], cable, s["from"] if s["from"] != NONE else s["to"], s["to"]), instant)
