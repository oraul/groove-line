extends RefCounted
## Who an astronaut was before: a home, a job that suits their traits, a hobby and an instrument, a birthday,
## a face and a colour. Texts are in src/data/chatter.gd.

const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Chatter := preload("res://src/data/chatter.gd")
const Suit := preload("res://src/systems/crew/suit.gd")

## Days until a birthday comes round again.
const YEAR := 40
## How often the job is one that their traits hint at.
const FITTING := 0.75

var crew: Node


func _init(owner: Node) -> void:
	crew = owner


## Today, counted from 1 as the HUD shows it.
static func today() -> int:
	return int(Sim.time / Sim.DAY) + 1


static func face(given_name: String) -> String:
	return "astronautB" if Chatter.NAMES_B.has(given_name) else "astronautA"


## Gives them a life that goes with their traits. `others`: people not in the crew yet who should look different.
func give(a: Astronaut, others: Array = []) -> void:
	var rng: RandomNumberGenerator = crew.fun
	a.look = face(a.name)
	a.trim = _free_color(a, others)
	a.hair = _free_hair(a, others)
	a.born = rng.randi_range(3, YEAR)
	var job := _job(a, rng)
	var home: String = _one(rng, Chatter.HOMES.filter(func(h: Array) -> bool:
		return not (h[1] == "cold" and a.traits.has("feels_cold"))))[0]
	var hobby: String = _one(rng, Chatter.HOBBIES.filter(func(h: Array) -> bool: return not _any(h[1], a.traits)))[0]
	var instrument: String = job.get("plays", _one(rng, Chatter.INSTRUMENTS))
	var plays: bool = job.has("plays") or a.traits.has("music_lover") or rng.randf() < 0.4
	var words := {"home": home, "job": "%s %s" % [job.get("a", "a"), job["name"]], "hobby": hobby, "instrument": instrument}
	var line: String = _one(rng, Chatter.LIFE_FIRST) + " " + _one(rng, Chatter.LIFE_PLAYS if plays else Chatter.LIFE_WISHES)
	a.life = {"line": line.format(words), "job": job["name"], "hobby": hobby, "instrument": instrument, "plays": plays}


func _job(a: Astronaut, rng: RandomNumberGenerator) -> Dictionary:
	var fits: Array = []
	var could: Array = []
	for j in Chatter.JOBS:
		if _any(j.get("never", []), a.traits):
			continue
		if j.has("only"):
			if _any(j["only"], a.traits):
				fits.append(j)
			continue
		could.append(j)
		if _any(j.get("fits", []), a.traits):
			fits.append(j)
	# A medic has always been one.
	if a.traits.has("medic"):
		return _one(rng, fits.filter(func(j: Dictionary) -> bool: return j.get("only", []).has("medic")))
	return _one(rng, fits if not fits.is_empty() and rng.randf() < FITTING else could)


## The colour the fewest of the living wear.
func _free_color(a: Astronaut, others: Array) -> int:
	var worn := PackedInt32Array()
	worn.resize(Suit.COLORS.size())
	for o in crew.astronauts + others:
		if o != a and o.alive and o.life.has("line"):
			worn[posmod(o.trim, worn.size())] += 1
	var best := 0
	for i in worn.size():
		if worn[i] < worn[best]:
			best = i
	return best


## The hair the fewest of the living with the same face have, so that people differ from afar. Those with a name that
## comes round again keep theirs.
func _free_hair(a: Astronaut, others: Array) -> int:
	var worn := PackedInt32Array()
	worn.resize(Suit.Looks.HAIR.size())
	for o in crew.astronauts + others:
		if o != a and o.alive and o.life.has("line"):
			worn[posmod(o.hair, worn.size())] += 3 if o.look == a.look else 1
	var from := absi(hash(a.name)) % worn.size()
	var best := from
	for i in worn.size():
		var h := (from + i) % worn.size()
		if worn[h] < worn[best]:
			best = h
	return best


## The next day of the colony that is their birthday, today included.
static func next_birthday(a: Astronaut) -> int:
	var d := today()
	return d + posmod(a.born - d, YEAR)


static func _one(rng: RandomNumberGenerator, list: Array) -> Variant:
	return list[rng.randi() % list.size()]


static func _any(some: Array, of: Array) -> bool:
	return some.any(func(x: String) -> bool: return of.has(x))
