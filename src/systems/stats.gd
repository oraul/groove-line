extends Node
## System "stats": what the colony made and used over the last two minutes of game time, item by item.
##
## Counted from what really happens: machines report every finished cycle, every cycle started and everything dug;
## generators and the crew report what they burn, eat and drink through note_used(); what arrives at the elevator
## counts as used. Parts for new buildings and milestones are not counted. Counts go into buckets of BUCKET ticks,
## so a tick costs nothing but the look at the elevator. Nothing is saved: after loading the window fills up again.
##
## For others:
##   rates() -> {item: [made, used]}     per minute, only items seen in the window
##   verdict(made, used) -> int          -1 clearly more used than made, 0 about even, 1 more made than used
##   makers(item), users(item) -> Array  the buildings set up to make or use it; walks the map, so only on demand
##   note_made(item, n), note_used(item, n)

const BUCKET := 50
const BUCKETS := 24
const MINUTE := 600.0
## Until this many ticks have been watched the rates are worked out as if it were this many.
const AT_LEAST := 300
## A difference below this many a minute, or this part of the larger number, is about even.
const EVEN := 1.0
const EVEN_PART := 0.1

## Oldest first, the last one is being filled: {item: [made, used]}.
var _buckets: Array = [{}]
## The sum of all buckets.
var _sum: Dictionary = {}
var _since: int = 0
var _tower: Building = null
## What the elevator held when it was last looked at.
var _held: Dictionary = {}


func _ready() -> void:
	World.world_reset.connect(_clear)
	World.world_loaded.connect(_on_loaded)
	World.building_added.connect(_on_added)
	World.building_removed.connect(_on_removed)
	var machines := Sim.sys("machines")
	if machines != null:
		machines.made.connect(func(_b: Building, item: String, n: int) -> void: note_made(item, n))
		machines.dug.connect(func(_b: Building, item: String, n: int) -> void: note_made(item, n))
		machines.used.connect(func(_b: Building, item: String, n: int) -> void: note_used(item, n))
	var progress := Sim.sys("progress")
	if progress != null:
		# Loads leave the elevator just before these.
		progress.section_built.connect(func(_i: int) -> void: _look_again())
		progress.shipment_sent.connect(func(_i: int) -> void: _look_again())
		progress.cabin_sent.connect(func(_i: int, _part: int, _parts: int) -> void: _look_again())
		progress.small_sent.connect(func(_item: String, _n: int) -> void: _look_again())


func _clear() -> void:
	_buckets = [{}]
	_sum = {}
	_since = World.tick
	_tower = null
	_held = {}


func new_game() -> void:
	_clear()


func _on_loaded() -> void:
	_clear()
	for b in World.of_class("elevator", false):
		_tower = b
	_look_again()


func _on_added(b: Building) -> void:
	if b.cls() == "elevator":
		_tower = b
		_look_again()


func _on_removed(b: Building) -> void:
	if b == _tower:
		_tower = null


func tick(_dt: float) -> void:
	if (World.tick - _since) % BUCKET == 0:
		_next_bucket()
	if _tower != null and _tower.inv != _held:
		for item in _tower.inv:
			var more := int(_tower.inv[item]) - int(_held.get(item, 0))
			if more > 0:
				note_used(item, more)
		_look_again()


func _look_again() -> void:
	_held = _tower.inv.duplicate() if _tower != null else {}


func _next_bucket() -> void:
	_buckets.append({})
	if _buckets.size() <= BUCKETS:
		return
	var old: Dictionary = _buckets.pop_front()
	for item in old:
		var s: Array = _sum[item]
		s[0] -= old[item][0]
		s[1] -= old[item][1]
		if s[0] == 0 and s[1] == 0:
			_sum.erase(item)


# ---------------------------------------------------------------- counting

func note_made(item: String, n: int) -> void:
	_add(item, 0, n)


func note_used(item: String, n: int) -> void:
	_add(item, 1, n)


func _add(item: String, side: int, n: int) -> void:
	if n <= 0:
		return
	for d: Dictionary in [_sum, _buckets[-1]]:
		if not d.has(item):
			d[item] = [0, 0]
		d[item][side] += n


# ---------------------------------------------------------------- what others may ask

## How many minutes the numbers cover.
func minutes() -> float:
	var full := BUCKET * (_buckets.size() - 1) + (World.tick - _since) % BUCKET
	return maxi(full, AT_LEAST) / MINUTE


func rates() -> Dictionary:
	var out := {}
	var m := minutes()
	for item in _sum:
		out[item] = [_sum[item][0] / m, _sum[item][1] / m]
	return out


static func verdict(made: float, used: float) -> int:
	var d := made - used
	return 0 if absf(d) < maxf(EVEN, EVEN_PART * maxf(made, used)) else (1 if d > 0.0 else -1)


func makers(item: String) -> Array:
	return _all(func(b: Building) -> bool:
		match b.cls():
			"miner": return b.data.get("item", "") == item
			"machine": return Defs.recipes.get(b.recipe, {}).get("out", {}).has(item)
		return false)


func users(item: String) -> Array:
	return _all(func(b: Building) -> bool:
		match b.cls():
			"machine": return Defs.recipes.get(b.recipe, {}).get("in", {}).has(item)
			"generator": return b.def["params"].get("fuel", {}).has(item)
			"canteen": return b.def["params"].get("accept", []).has(item)
			"elevator": return b.wants.has(item) or b.inv.has(item)
		return false)


static func _all(fits: Callable) -> Array:
	var out: Array = []
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if b.built and fits.call(b):
			out.append(b)
	return out
