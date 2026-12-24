extends RefCounted
## How the crew feels. Each thing that matters moves the level a mood settles at; the mood follows slowly.
## `a.mood_why` lists them as [text, amount], the strongest first, for the player to read.

const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Conditions := preload("res://src/data/conditions.gd")

const START := 0.5
## Share of the way to the new level per second.
const FOLLOW := 0.012
const MEAL_LASTS := 1.5
const SHIP_LASTS := 1.0
const GRIEF_LASTS := 2.0
const TIRED := 1.2
## Days of work without a break.
const LONG_SHIFT := 0.8
const FAR := 40.0
## A small crew never feels crowded.
const CROWD_FROM := 4
const HIGH := 0.65
const LOW := 0.35

var crew: Node


func _init(owner: Node) -> void:
	crew = owner


## Speed of work: up to 10% faster when happy, up to 20% slower when miserable.
static func speed(a: Astronaut) -> float:
	if a.mood > HIGH:
		return 1.0 + 0.1 * (a.mood - HIGH) / (1.0 - HIGH)
	if a.mood < LOW:
		return 1.0 - 0.2 * (LOW - a.mood) / LOW
	return 1.0


static func break_length(a: Astronaut) -> float:
	return 1.4 if a.mood < LOW else 1.0


static func word(mood: float) -> String:
	if mood >= 0.8: return "Very happy"
	if mood >= HIGH: return "Happy"
	if mood >= LOW: return "Content"
	return "Unhappy" if mood >= 0.15 else "Miserable"


func tick(a: Astronaut, dt: float) -> void:
	a.ate_ago += dt
	a.mourns_left = maxf(0.0, a.mourns_left - dt)
	# Standing about or lying down is a break.
	if a.job.is_empty() or a.job["kind"] in ["sleep", "rest"]:
		a.toil = maxf(0.0, a.toil - dt * 8.0)
	else:
		a.toil += dt
	look(a)
	var level := START
	for w in a.mood_why:
		level += w[1]
	a.mood = clampf(a.mood + (clampf(level, 0.0, 1.0) - a.mood) * minf(1.0, FOLLOW * dt), 0.0, 1.0)


## Lists what moves this mood right now.
func look(a: Astronaut) -> void:
	var why: Array = []
	if a.ate != "" and a.ate_ago < MEAL_LASTS * Sim.DAY:
		why.append(["Ate a hot meal", 0.12] if a.ate == "meal" else ["Nothing but packed rations", -0.05])
	why.append(["Has a bed", 0.06] if a.has_bed else ["Sleeping on the floor", -0.18])
	if a.awake > TIRED * Sim.DAY:
		why.append(["Tired, needs sleep", -0.12])
	elif a.slept and a.awake < 0.5 * Sim.DAY:
		why.append(["Slept well", 0.08])
	if a.toil > LONG_SHIFT * Sim.DAY:
		why.append(["Long shift without a break", -0.06])
	if a.state == "hungry" or a.state == "thirsty":
		why.append(["Hungry" if a.state == "hungry" else "Thirsty", -0.15])
	if crew.crowded:
		why.append(["Every bed is taken", a.mod("crowd", -0.04)])
	if a.mourns_left > 0.0:
		why.append(["Misses %s" % a.mourns, -0.25 * minf(1.0, a.mourns_left / Sim.DAY)])
	elif crew.grief_left > 0.0:
		why.append(["Misses %s" % crew.grief_name, -0.25 * minf(1.0, crew.grief_left / Sim.DAY)])
	if crew.cheer_left > 0.0:
		why.append(["A shipment went up", 0.12 * a.mod("ship")])
	var friend: String = crew.bonds.company(a)
	if friend != "":
		why.append(["Good company: %s" % friend, 0.06])
	var rival: Astronaut = crew.bonds.bad_neighbour(a)
	if rival != null:
		why.append(["Shares a home with %s" % rival.name, -0.05])
	if crew.diary.stars.has(a.name):
		why.append(["It is their birthday", 0.12])
	elif not crew.diary.stars.is_empty():
		why.append(["%s has a birthday" % crew.diary.stars[0], 0.03])
	var finds := Sim.sys("finds")
	if finds != null and finds.get("mood_boosts") is Array:
		for m in finds.mood_boosts:
			if (m["who"] == "" or m["who"] == a.name) and Sim.time < float(m["until"]):
				why.append([m["reason"], float(m["amount"])])
	var sore := 0.0
	var worst := {}
	for c in a.conditions:
		sore -= 0.05 + 0.1 * float(c["severity"])
		if worst.is_empty() or c["severity"] > worst["severity"]:
			worst = c
	if not worst.is_empty():
		why.append([Conditions.ALL[worst["id"]]["name"], sore])
	elif a.health < 0.5:
		why.append(["Weak", -0.1])
	var far := a.mod("far", 0.0)
	if far != 0.0 and a.pos.distance_to(Vector2(World.start_cell)) > FAR:
		why.append(["Far from home", far])
	var nature := a.mod("mood", 0.0)
	if nature != 0.0:
		why.append(["Cheerful by nature" if nature > 0.0 else "Gloomy by nature", nature])
	why.sort_custom(func(x: Array, y: Array) -> bool: return absf(x[1]) > absf(y[1]))
	a.mood_why = why
