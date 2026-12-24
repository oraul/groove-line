extends "res://tests/scenarios/crewx_common.gd"
## Shared pieces for the scenarios about who the astronauts are: a colony a few weeks old, with friends,
## stories and one grave.


static func village(main: Node, crew_size: int = 5) -> Node:
	var crew := colony(main, crew_size)
	# Nothing to carry.
	World.of_class("canteen")[0].inv = {"ration": 13, "meal": 13, "drinking_water": 13}
	Sim.time = Sim.DAY * 16.4
	crew.diary.day = 17
	var a: Array = crew.astronauts
	for i in a.size():
		a[i].arrived = 1 + (i / 2) * 3
		a[i].story.clear()
		a[i].proud = []
		a[i].awake = 0.0
		a[i].land_tick = -100000
	return crew


## Entries on the days given: [[day, key, words, weight]].
static func past(crew: Node, a: Object, list: Array) -> void:
	var now := Sim.time
	for e in list:
		Sim.time = (e[0] - 0.5) * Sim.DAY
		crew.diary.note(a, e[1], e[2], e[3], false)
	Sim.time = now


## Someone who died a few days ago, with friends who miss them.
static func grave(crew: Node, who: String) -> void:
	var a: Object = crew.spawn(World.start_cell + Vector2i(7, 7), who)
	crew.recruits.shape(a)
	a.arrived = 4
	past(crew, a, [[4, "landed", {}, 1], [6, "first_built", {"thing": "canteen"}, 3],
		[9, "last_part", {"item": "iron plate", "thing": "the foundation and base"}, 6]])
	for i in 2:
		crew.bonds.all[crew.bonds.key(a, crew.astronauts[i])] = 0.7
	a.cause = crew.Diary.why(a)
	a.water = 0.0
	a.cause = crew.Diary.why(a)
	Sim.time -= Sim.DAY * 3
	crew._die(a)
	Sim.time += Sim.DAY * 3
	crew.grief_left = 0.0


## Puts a bubble over someone for as long as the picture takes.
static func say(crew: Node, a: Object, text: String) -> void:
	crew.talk.current = {"who": a, "text": text, "left": 60.0, "age": 0.0}
	crew.talk.gap = 100.0
