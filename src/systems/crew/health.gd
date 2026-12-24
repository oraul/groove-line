extends RefCounted
## Accidents, illness and getting well.
##
## An astronaut has `health` (0..1) and `conditions`: [{id, severity}] from src/data/conditions.gd. Minor ones
## heal while they go about their work. Serious ones only heal with rest and drain health until then. Below
## REST_AT health, or with something serious, astronauts lie down on their own (work.gd). At no health at all
## they collapse, and the usual rescue follows.
##
## WATER: a still boils water but does not clean it. Until a water purifier stands, every drink carries a small
## chance of a stomach bug once a still is running; the bottles packed for the landing are clean.

const Nav := preload("res://src/systems/crew/nav.gd")
const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Conditions := preload("res://src/data/conditions.gd")

const REST_AT := 0.5
## Resting ends once they are this well.
const WELL := 0.9
const MILD := 0.3
## Health lost per day to each serious condition while they do not rest.
const DRAIN := 0.3
## Health won back per second, and how many times faster conditions heal, by where they rest.
const PLACES := {"": [0.0005, 1.0], "floor": [0.003, 2.0], "bed": [0.01, 6.0], "medbay": [0.03, 15.0]}
## Someone has seen to them: everything heals this much faster, times the helper's own speed.
const CARE := 1.0
const CARE_TIME := 60.0

const LANDING_RISK := 0.04
## Seconds from the landing in which nobody has an accident or falls ill by chance.
const SPARED := 600.0
## Days awake after which hops are risky, and after which work strains the back.
const EXHAUSTED := 1.6
const OVERWORKED := 2.0
const STARVING := 0.1
const STRAIN_RISK := 0.004
const WATER_RISK := 0.03
const PURIFIER := "purifier"
## Seconds on the frost flats, away from any bed, until the cold bites; and how fast it gets worse after that.
const COLD_AFTER := 150.0
const COLD_WORSE := 0.003
const HOME_RANGE := 12.0
## How cold weather.cold_at() says the flats are on a clear day. Nights and storms bite faster than that.
const DAY_COLD := 0.3

var crew: Node


func _init(owner: Node) -> void:
	crew = owner


# ---------------------------------------------------------------- getting hurt

## Adds a condition, or makes it worse if they have it already.
func afflict(a: Astronaut, id: String, why: String = "", severity: float = -1.0) -> void:
	var kind: Dictionary = Conditions.ALL[id]
	if severity < 0.0:
		severity = float(kind["start"]) + crew._rng.randf() * float(kind["spread"])
	var c := a.condition(id)
	if c.is_empty():
		a.conditions.append({"id": id, "severity": clampf(severity, 0.0, 1.0)})
		crew.diary.hurt(a, id)
		a.changed()
	else:
		c["severity"] = clampf(maxf(severity, float(c["severity"]) + 0.15), 0.0, 1.0)
	hurt(a, float(kind["harm"]))
	if a.able():
		World.say("crew", why if why != "" else "%s has %s." % [a.name, kind["has"]], a.cell())


func hurt(a: Astronaut, amount: float) -> void:
	a.health = maxf(0.0, a.health - amount * a.mod("harm"))
	if a.health <= 0.0 and a.able():
		crew._collapse(a)


func _chance(a: Astronaut, risk: float, key: String) -> bool:
	return Sim.time >= SPARED and crew._rng.randf() < risk * a.mod(key)


## Called when a hop ends. Only the exhausted and the starving land badly.
func landed(a: Astronaut) -> void:
	if a.awake < EXHAUSTED * Sim.DAY and minf(a.food, a.water) > STARVING:
		return
	if _chance(a, LANDING_RISK, "injury"):
		afflict(a, "sprained_ankle", "%s landed badly and sprained an ankle." % a.name)


## Every tick for someone in the middle of a hop: a train that comes onto their cell hits them.
func watch_track(a: Astronaut) -> void:
	var trains := Sim.sys("trains")
	if trains == null or not trains.has_method("train_at"):
		return
	var n := Nav.node(a.cell(), a.level)
	if not trains.train_at(a.cell(), a.level):
		a.clear_node = n
	elif a.clear_node == n:
		a.clear_node = -1
		afflict(a, "bruised_ribs", "%s was hit by a train." % a.name)


func drank(a: Astronaut) -> void:
	if unclean() and _chance(a, WATER_RISK, "stomach"):
		afflict(a, "stomach_bug", "%s has a stomach bug from unclean water." % a.name)


## Whether drinking water comes from a still and nothing cleans it yet.
func unclean() -> bool:
	var still := false
	for b in World.of_class("machine"):
		if b.def_id == PURIFIER:
			return false
		still = still or b.recipe == "drinking_water"
	return still


func _cold(a: Astronaut, dt: float) -> void:
	if World.biome_at(a.cell()) != crew.COLD_BIOME or _near_home(a):
		a.cold = maxf(0.0, a.cold - dt * 2.0)
		return
	var weather := Sim.sys("weather")
	var chill: float = weather.cold_at(a.cell()) / DAY_COLD if weather != null and weather.has_method("cold_at") else 1.0
	a.cold = minf(COLD_AFTER, a.cold + dt * a.mod("cold") * maxf(1.0, chill))
	if a.cold < COLD_AFTER:
		return
	var c := a.condition("frostnip")
	if c.is_empty():
		afflict(a, "frostnip", "%s is getting frostnip. A bed nearby would warm them up." % a.name)
	else:
		c["severity"] = minf(1.0, float(c["severity"]) + COLD_WORSE * dt)


func _near_home(a: Astronaut) -> bool:
	for id in crew.work.bed_homes:
		if (crew.work.bed_homes[id].centre() - a.pos).length_squared() < HOME_RANGE * HOME_RANGE:
			return true
	return false


# ---------------------------------------------------------------- getting well

## Where they are resting right now: "floor", "bed", "medbay", or "" when they are up.
func place_of(a: Astronaut) -> String:
	var steps: Array = a.job.get("steps", [])
	if steps.is_empty() or not steps[0].get("paused", false):
		return ""
	match steps[0]["do"]:
		"nap": return "floor"
		"sleep", "rest":
			var b: Building = steps[0]["b"]
			# Without power a medical bay is only a bed.
			return "medbay" if b.cls() == "medbay" and b.powered else "bed"
	return ""


static func has_serious(a: Astronaut) -> bool:
	return a.conditions.any(Conditions.serious)


## They should lie down now.
static func needs_rest(a: Astronaut) -> bool:
	return a.health < REST_AT or has_serious(a)


## They may get up again.
static func rested(a: Astronaut) -> bool:
	return a.health >= WELL and not a.conditions.any(func(c: Dictionary) -> bool: return float(c["severity"]) > MILD)


## About once a second for everyone who is alive and has not collapsed.
func tick(a: Astronaut, dt: float) -> void:
	_cold(a, dt)
	var place := place_of(a)
	if place == "" and a.awake > OVERWORKED * Sim.DAY and not a.job.is_empty() and a.job["kind"] in ["build", "haul", "dismantle"] \
			and a.condition("strained_back").is_empty() and _chance(a, STRAIN_RISK * dt, "injury"):
		afflict(a, "strained_back", "%s worked too long without sleep and strained their back." % a.name)
	if a.conditions.is_empty() and a.health >= 1.0:
		return
	a.care_left = maxf(0.0, a.care_left - dt)
	var speed := 1.0 + (CARE * a.care if a.care_left > 0.0 else 0.0)
	var healed := false
	for c in a.conditions:
		if Conditions.serious(c) and place == "" and a.care_left <= 0.0:
			hurt(a, DRAIN * dt / Sim.DAY)
			continue
		if c["id"] == "frostnip" and a.cold >= COLD_AFTER:
			continue
		c["severity"] = float(c["severity"]) - PLACES[place][1] * speed * dt / (float(Conditions.ALL[c["id"]]["days"]) * Sim.DAY)
		healed = healed or c["severity"] <= 0.0
	if healed:
		var last: String = a.conditions[0]["id"]
		a.conditions = a.conditions.filter(func(c: Dictionary) -> bool: return c["severity"] > 0.0)
		a.changed()
		if a.conditions.is_empty():
			crew.diary.well(a, last)
			World.say("good", "%s is well again." % a.name, a.cell())
	if place != "" or not has_serious(a):
		a.health = minf(1.0, a.health + PLACES[place][0] * speed * dt)


## Someone took care of them. `quality` is the helper's speed, 1 for a beginner.
func treat(a: Astronaut, quality: float) -> void:
	a.care = quality
	a.care_left = CARE_TIME


## Back from a collapse: well enough to walk to a bed.
func patch_up(a: Astronaut, amount: float) -> void:
	a.health = maxf(a.health, amount)
	for c in a.conditions:
		c["severity"] = minf(float(c["severity"]), Conditions.SERIOUS - 0.05)
