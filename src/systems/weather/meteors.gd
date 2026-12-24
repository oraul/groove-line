extends RefCounted
## Where a meteor comes down and what it leaves: a crater with a small deposit around it.
##
## The crater is a pit in World.terrain, so it is saved and map generation dresses it again after loading.

const Look := preload("res://src/systems/map/look.gd")

## No impact this close to a building or an astronaut.
const SAFE := 6.0
## How far from the landing site they come down, and how much further than SAFE from anything a new target is.
const NEAR := 18.0
const FAR := 48.0
const SPARE := 4.0
const TRIES := 120
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]


## A target for one meteor, or {} when there is no good spot: { cell, cells: Array (the deposit), item, quality }.
## Depends only on `key` and on what stands where.
static func pick(key: int) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = key
	var taken := _taken()
	for n in TRIES:
		var c := World.start_cell + Vector2i((Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(NEAR, FAR)).round())
		var first := dice.randi_range(0, 7)
		var size := dice.randi_range(3, 5)
		if not _fits(c) or not _clear(c, taken, SAFE + SPARE) or not _open(c):
			continue
		var item := _item(World.biome_at(c), dice)
		if item == "":
			continue
		var cells: Array = []
		for k in size:
			cells.append(c + AROUND[(first + k) % 8])
		return {"cell": c, "cells": cells, "item": item, "quality": 2 if dice.randf() < 0.5 else 1}
	return {}


## Whether a target is still free: somebody may have walked up to it while the meteor fell.
static func still_free(plan: Dictionary) -> bool:
	return _fits(plan["cell"]) and _clear(plan["cell"], _taken(), SAFE + 1.5)


## Makes the crater and the deposit. The deposit counts as found when its land has been explored.
static func land(plan: Dictionary) -> void:
	var c: Vector2i = plan["cell"]
	var known := World.is_seen(c)
	World.terrain[World.idx(c)] = World.T.PIT
	World.decor[c] = Look.new().pick(World.T.PIT, World.biome_at(c), c.x, c.y)
	for k in plan["cells"]:
		World.deposits[k] = {"item": plan["item"], "quality": plan["quality"], "found": known, "quality_known": false}


## Footprints of all buildings, and the astronauts as points.
static func _taken() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for id in World.buildings:
		var b: Building = World.buildings[id]
		out.append(Rect2(b.cell, Iso.footprint(b.size(), b.facing) - Vector2i.ONE))
	var crew := Sim.sys("crew")
	var people: Variant = crew.get("astronauts") if crew != null else null
	if people is Array:
		for a in people:
			if a.alive:
				out.append(Rect2(a.pos, Vector2.ZERO))
	return out


static func _clear(c: Vector2i, taken: Array[Rect2], gap: float) -> bool:
	var p := Vector2(c)
	for r in taken:
		if p.distance_squared_to(p.clamp(r.position, r.end)) <= gap * gap:
			return false
	return true


## Plain ground with one biome under all of it and no deposit touching.
static func _fits(c: Vector2i) -> bool:
	if not World.in_bounds(c - Vector2i(3, 3)) or not World.in_bounds(c + Vector2i(3, 3)):
		return false
	var biome := World.biome_at(c)
	for y in range(-2, 3):
		for x in range(-2, 3):
			var k := c + Vector2i(x, y)
			if World.deposits.has(k):
				return false
			if absi(x) < 2 and absi(y) < 2 and (World.terrain_at(k) > World.T.ROUGH or World.biome_at(k) != biome):
				return false
	return true


## Not inside a small pocket of rock nobody can walk into.
static func _open(c: Vector2i) -> bool:
	var seen := {c: true}
	var queue: Array[Vector2i] = [c]
	var i := 0
	while i < queue.size():
		for d in Iso.DIRS:
			var to := queue[i] + d
			if not seen.has(to) and World.walk(to) < World.Walk.BLOCKED:
				seen[to] = true
				queue.append(to)
		if queue.size() > 60:
			return true
		i += 1
	return false


## A solid resource of the biome, common ones more often.
static func _item(biome: int, dice: RandomNumberGenerator) -> String:
	var bag: Array = []
	var from: Dictionary = Defs.biomes[biome].get("resources", {}) if biome < Defs.biomes.size() else {}
	for item in from:
		if not World.is_fluid(item):
			for k in int(from[item]):
				bag.append(item)
	return bag[dice.randi_range(0, bag.size() - 1)] if not bag.is_empty() else ""
