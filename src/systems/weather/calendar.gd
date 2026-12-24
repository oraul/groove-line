extends RefCounted
## When storms and meteor showers come. Everything follows from the seed alone, so it needs no saving.
##
## storm:  { start, end, dir: Vector2i (where it comes from), big: bool, flashes: Array of times }
## shower: { start, end, impacts: Array of times, key: int }
## All times are in Sim.time seconds. Day 1 is the first day.

const FIRST_STORM_DAY := 3
const FIRST_SHOWER_DAY := 5
const WARNING := 20.0
## North is -y and east is +x, as the rover's signs have it.
const WAYS := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
const WAY_NAMES := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]

var storms: Array = []
var showers: Array = []
var _seed: int = 0


func _init(seed_value: int) -> void:
	_seed = seed_value


## Name of the direction a step across the map points in.
static func way_name(v: Vector2) -> String:
	return WAY_NAMES[posmod(roundi(atan2(v.x, -v.y) / (TAU / 8.0)), 8)]


func _dice(what: String, i: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s %d %d" % [what, _seed, i])
	return r


static func make_storm(start: float, length: float, way: int, big: bool, dice: RandomNumberGenerator) -> Dictionary:
	var flashes: Array = []
	if big:
		for k in dice.randi_range(1, 2):
			flashes.append(start + length * (0.35 + 0.3 * k) + dice.randf_range(-4.0, 4.0))
	return {"start": start, "end": start + length, "dir": WAYS[way], "big": big, "flashes": flashes}


func _add_storm() -> void:
	var i := storms.size()
	var dice := _dice("storm", i)
	var start := 0.0
	if i == 0:
		start = (FIRST_STORM_DAY - 1 + dice.randi_range(0, 1) + dice.randf_range(0.12, 0.6)) * Sim.DAY
	else:
		start = storms[-1]["start"] + dice.randf_range(3.0, 6.0) * Sim.DAY
	storms.append(make_storm(start, dice.randf_range(60.0, 90.0), dice.randi_range(0, 7), dice.randf() < 0.5, dice))


func _add_shower() -> void:
	var i := showers.size()
	var dice := _dice("shower", i)
	var day := FIRST_SHOWER_DAY - 1 + dice.randi_range(0, 2)
	if i > 0:
		day = floori(showers[-1]["start"] / Sim.DAY) + dice.randi_range(6, 9)
	var phase := dice.randf_range(0.75, 0.79)
	# Nobody would see one through a storm.
	while _stormy((day + phase) * Sim.DAY):
		day += 1
	var start := (day + phase) * Sim.DAY
	var impacts: Array = []
	var n := dice.randi_range(2, 5)
	for k in n:
		impacts.append(start + 9.0 + 27.0 * (k + dice.randf_range(0.0, 0.6)) / n)
	showers.append({"start": start, "end": start + 40.0, "impacts": impacts, "key": i})


func _stormy(from: float) -> bool:
	_storms_past(from)
	for s in storms:
		if s["start"] - WARNING - 5.0 < from + 45.0 and s["end"] + 15.0 > from:
			return true
	return false


func _storms_past(time: float) -> void:
	while storms.is_empty() or storms[-1]["start"] < time + Sim.DAY:
		_add_storm()


## Makes sure everything up to a day after `time` is worked out.
func plan_to(time: float) -> void:
	_storms_past(time)
	while showers.is_empty() or showers[-1]["start"] < time + Sim.DAY:
		_add_shower()
