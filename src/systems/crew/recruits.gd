extends RefCounted
## Who joins: gives astronauts their traits and first skills, and makes the starting pair and the candidates.

const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Traits := preload("res://src/data/traits.gd")

const START_SKILL := 3.0
## The first two get on without help: one builds, one carries, and neither has a weakness that hurts early.
const BUILDER := ["quick_hands", "night_owl", "quick_study", "cheerful"]
const CARRIER := ["strong_back", "long_legs", "light_eater", "sure_footed"]
const GENTLE := ["homesick", "loner", "feels_cold", "short_sighted", "gloomy", "heavy_sleeper"]

var crew: Node


func _init(owner: Node) -> void:
	crew = owner


## `others`: more people who should not wear the same colour.
func shape(a: Astronaut, others: Array = []) -> void:
	a.traits = Traits.roll(crew._rng)
	_first_skills(a)
	a.changed()
	crew.life.give(a, others)


func _first_skills(a: Astronaut) -> void:
	for s in Astronaut.SKILLS:
		a.skills[s] = snappedf(crew._rng.randf() * START_SKILL, 0.1)


func shape_pair(a: Astronaut, b: Astronaut) -> void:
	a.traits = Traits.roll(crew._rng, BUILDER, GENTLE)
	b.traits = Traits.roll(crew._rng, CARRIER, GENTLE.filter(func(id: String) -> bool: return not a.traits.has(id)))
	for x in [a, b]:
		_first_skills(x)
	a.skills["building"] = maxf(2.0, a.skills["building"])
	b.skills["hauling"] = maxf(2.0, b.skills["hauling"])
	for x in [a, b]:
		x.changed()
		crew.life.give(x)


## Two people who would like to come, as astronauts who have not landed.
func pair() -> Array:
	var out: Array = []
	for i in 2:
		var a := Astronaut.new()
		a.name = crew._pick_name(out)
		shape(a, out)
		# Two of a kind would be no choice.
		for tries in 10:
			if i == 0 or out[0].traits[0] != a.traits[0]:
				break
			shape(a, out)
		out.append(a)
	return out
