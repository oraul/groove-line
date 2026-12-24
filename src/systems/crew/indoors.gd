extends RefCounted
## Going into buildings and coming out, who is inside, and which bed belongs to whom.
##
## Someone who goes in stands at the door first (`a.node`, `a.pos` stay there the whole time, so others may go on
## using them), then `a.inside` is the building's id and `a.indoor` runs from 0 to 1 while they step in. They stay
## as long as the first step of their job happens in there; whatever ends it brings them out again.

const Nav := preload("res://src/systems/crew/nav.gd")
const Astronaut := preload("res://src/systems/crew/astronaut.gd")

## Seconds to step in, and to step out.
const STEP := 0.4
## Cells someone without a bed walks to lie down by the hub, and how close to it.
const CAMP_WALK := 40.0
const CAMP_FROM := 2.0
const CAMP_TO := 4.5

const WORDS := {"drink": "drinking", "eat": "eating", "sleep": "sleeping", "heal": "getting well", "care": "looking after someone"}

var crew: Node


func _init(owner: Node) -> void:
	crew = owner


# ---------------------------------------------------------------- doors

## The node in front of a building's door, or -1 when it has none or something is in the way there.
static func door_node(b: Building) -> int:
	var d := b.door()
	if d.is_empty() or not World.in_bounds(d["to"]):
		return -1
	var n := Nav.node(d["to"], b.level)
	return n if Nav.can_rest(n) else -1


static func door_blocked(b: Building) -> bool:
	return not b.door().is_empty() and door_node(b) < 0


## Where to walk to for going in: the door, else any free cell beside the building.
static func way_in(b: Building, tier: int) -> Dictionary:
	var n := door_node(b)
	if n >= 0 and tier == 0:
		return {n: true}
	return Nav.reach(b, maxi(0, tier - 1))


## The building a step of a job happens in, or null when it is done outside.
func room_of(s: Dictionary) -> Building:
	var b: Building = null
	match s["do"]:
		"consume", "sleep", "rest", "admit": b = s["b"]
		"treat": b = World.buildings.get(s["who"].inside)
	return b if b != null and World.buildings.get(b.id) == b and not b.door().is_empty() else null


# ---------------------------------------------------------------- in and out

func inside(b: Building) -> Array:
	return crew.astronauts.filter(func(a: Astronaut) -> bool: return a.inside == b.id) if b != null else []


## What someone inside is there for: "drink", "eat", "sleep", "heal", "care", or "" while leaving.
static func doing(a: Astronaut) -> String:
	var steps: Array = a.job.get("steps", [])
	if a.inside == 0 or steps.is_empty():
		return ""
	match steps[0]["do"]:
		"consume": return "drink" if steps[0]["item"] == "drinking_water" else "eat"
		"sleep": return "sleep"
		"rest": return "heal"
		"treat", "admit": return "care"
	return ""


## Steps in; true once inside.
func enter(a: Astronaut, b: Building, dt: float) -> bool:
	if a.inside != b.id:
		a.inside = b.id
		a.indoor = 0.0
		a.prev_indoor = 0.0
	if a.indoor >= 1.0:
		return true
	a.indoor = minf(1.0, a.indoor + dt / STEP)
	return a.indoor >= 0.999


## Called before anything else is done with an astronaut in a tick. True while they are on their way out.
func leaving(a: Astronaut, dt: float) -> bool:
	if a.inside == 0:
		return false
	var steps: Array = a.job.get("steps", [])
	if not steps.is_empty():
		var room := room_of(steps[0])
		if room != null and room.id == a.inside:
			return false
	if a.indoor >= 1.0:
		_look_out(a)
	a.indoor -= dt / STEP
	if a.indoor > 0.001:
		return true
	bring_out(a)
	return false


func _look_out(a: Astronaut) -> void:
	var b: Building = World.buildings.get(a.inside)
	if b != null:
		var v := a.pos - b.centre()
		a.facing = (0 if v.x > 0 else 2) if absf(v.x) >= absf(v.y) else (1 if v.y > 0 else 3)


## Stands someone in front of the door at once.
func bring_out(a: Astronaut) -> void:
	if a.inside == 0:
		return
	a.inside = 0
	a.indoor = 0.0
	a.prev_indoor = 0.0
	if not Nav.can_rest(a.node):
		var n := Nav.nearest_rest(a.node, 12, func(x: int) -> bool: return crew.walker.claimed(x, a))
		if n >= 0:
			a.put_at(n)


## Puts someone inside without walking, as when they are carried in or a saved game goes on.
func put_in(a: Astronaut, b: Building, at: int) -> void:
	a.put_at(at)
	a.inside = b.id
	a.indoor = 1.0
	a.prev_indoor = 1.0


func removed(b: Building) -> void:
	for a in inside(b):
		bring_out(a)
	for a in crew.astronauts:
		if a.home == b.id:
			a.home = -1


## The building was turned: its door is somewhere else now.
func moved(b: Building) -> void:
	var n := door_node(b)
	if n >= 0:
		for a in inside(b):
			var how: float = a.indoor
			put_in(a, b, n)
			a.indoor = how
			for s in a.job.get("steps", []).slice(0, 1):
				s["at"] = n


# ---------------------------------------------------------------- beds

## Beds in a building; a blueprint has none yet.
func beds_in(b: Building) -> int:
	if not b.built:
		return 0
	return crew.HUB_BEDS if b.cls() == "hub" else int(b.def["params"].get("beds", 0))


func residents(b: Building) -> Array:
	return crew.astronauts.filter(func(a: Astronaut) -> bool: return a.alive and a.home == b.id)


## Everyone who has a bed keeps the same one for as long as it stands; the others get one that is free.
func share_homes() -> void:
	var homes: Dictionary = crew.work.bed_homes
	var used := {}
	var without: Array = []
	for a in crew.astronauts:
		if not a.alive:
			continue
		if not a.has_bed:
			a.home = -1
		elif homes.has(a.home) and int(used.get(a.home, 0)) < beds_in(homes[a.home]):
			used[a.home] = int(used.get(a.home, 0)) + 1
		else:
			a.home = -1
			without.append(a)
	for a in without:
		var b := _free_home(a, used)
		if b != null:
			a.home = b.id
			used[b.id] = int(used.get(b.id, 0)) + 1


## The nearest building with a free bed; one without a rival comes first.
func _free_home(a: Astronaut, used: Dictionary, not_here: int = -1) -> Building:
	var best: Building = null
	var best_d := 1e12
	for id in crew.work.bed_homes:
		var b: Building = crew.work.bed_homes[id]
		if id == not_here or int(used.get(id, 0)) >= beds_in(b):
			continue
		var d := (b.centre() - a.pos).length()
		if crew.work._rival_lives_in(a, b):
			d += crew.work.RIVAL_WALK
		if d < best_d:
			best = b; best_d = d
	return best


## The bed someone goes to now: their own. They move out when a rival lives there and another bed is free, and use
## the nearest other place when there is no way to their own.
func bed_for(a: Astronaut) -> Building:
	var homes: Dictionary = crew.work.bed_homes
	var mine: Building = homes.get(a.home)
	if mine != null and not crew.work._avoided(a, mine):
		if not crew.work._rival_lives_in(a, mine):
			return mine
		var used := {}
		for o in crew.astronauts:
			if o.alive and o != a and o.home >= 0:
				used[o.home] = int(used.get(o.home, 0)) + 1
		var other := _free_home(a, used, a.home)
		if other == null or crew.work._rival_lives_in(a, other) or crew.work._avoided(a, other) \
				or (other.centre() - a.pos).length() > (mine.centre() - a.pos).length() + crew.work.RIVAL_WALK:
			return mine
		a.home = other.id
		return other
	var best: Building = null
	var best_d := 1e12
	for id in homes:
		var d: float = (homes[id].centre() - a.pos).length()
		if crew.work._rival_lives_in(a, homes[id]):
			d += crew.work.RIVAL_WALK
		if d < best_d and not crew.work._avoided(a, homes[id]):
			best = homes[id]; best_d = d
	return best


## Where someone without a bed lies down: beside the hub when that is not far. -1 = right where they are.
func camp(a: Astronaut) -> int:
	for id in crew.work.stores:
		var b: Building = crew.work.stores[id]
		if b.cls() != "hub" or b.centre().distance_to(a.pos) > CAMP_WALK:
			continue
		var best := -1
		var best_d := 1e12
		var mid := b.centre()
		for y in range(-5, 6):
			for x in range(-5, 6):
				var c := Vector2i((mid + Vector2(x, y)).round())
				var off := Vector2(c).distance_to(mid)
				if off < CAMP_FROM or off > CAMP_TO or not World.in_bounds(c):
					continue
				var n := Nav.node(c)
				var d := a.pos.distance_squared_to(Vector2(c))
				if d < best_d and Nav.can_rest(n) and World.object_at(c) == null and not World.at_door(c) and not crew.walker.claimed(n, a):
					best = n; best_d = d
		return best
	return -1
