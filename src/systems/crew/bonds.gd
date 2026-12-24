extends RefCounted
## Who gets on with whom. Each pair has a bond, -1 (rivals) to 1 (friends), that changes slowly while the two
## are near each other. How fast and which way depends on their traits and a little on luck, fixed for the pair.
## A rescue brings any two people closer. Friends lift each other's mood and mourn longer; rivals only mind
## sharing a home (mood.gd).

const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Chatter := preload("res://src/data/chatter.gd")

const FRIEND := 0.5
const RIVAL := -0.4
## Cells apart that count as together.
const NEAR := 4.0
## Bond gained per second together by an average pair: friends after about six minutes side by side.
const PACE := 0.0014
## With this many friends, time alone makes no more; a rescue still can.
const ENOUGH := 3
## Share of pairs who rub each other up the wrong way.
const SOUR := 0.17
const RESCUE := 0.4
const CARE := 0.05
const MOURN_DAYS := 5.0
## A crew this small sticks together.
const SMALL := 3
## Ticks for which company still counts after they part.
const LINGER := 100
## Two traits, and what they add to how a pair gets on. The same trait twice: when both have it.
const PAIRS := [["music_lover", "music_lover", 1.2], ["cheerful", "cheerful", 0.4], ["gloomy", "gloomy", 0.3], ["medic", "clumsy", 0.3],
	["big_appetite", "light_eater", 0.4], ["homesick", "homesick", 0.5], ["quick_study", "quick_study", 0.3], ["loner", "loner", 0.3],
	["heavy_sleeper", "night_owl", -0.4], ["long_legs", "slow_walker", -0.3], ["cheerful", "loner", -0.2]]
## Pairs who start on the wrong foot.
const GRATE := [["cheerful", "gloomy", -0.25]]
const LONER := 0.4

var crew: Node
## "Ada|Bao" (in order) -> bond.
var all: Dictionary = {}
## Name -> [name of the friend who is near, tick when last seen].
var _company: Dictionary = {}
var _paces: Dictionary = {}


func _init(owner: Node) -> void:
	crew = owner


func clear() -> void:
	all.clear()
	_company.clear()
	_paces.clear()


static func key(a: Astronaut, b: Astronaut) -> String:
	return a.name + "|" + b.name if a.name < b.name else b.name + "|" + a.name


static func _sum(table: Array, a: Astronaut, b: Astronaut) -> float:
	var n := 0.0
	for p in table:
		if (a.traits.has(p[0]) and b.traits.has(p[1])) or (a.traits.has(p[1]) and b.traits.has(p[0])):
			n += p[2]
	return n


func between(a: Astronaut, b: Astronaut) -> float:
	var k := key(a, b)
	return float(all[k]) if all.has(k) else _sum(GRATE, a, b)


## Bond per second together: 1 is an average pair, below 0 they drift apart.
func pace(a: Astronaut, b: Astronaut) -> float:
	var k := key(a, b)
	if not _paces.has(k):
		var luck := float(absi(hash("%s %d" % [k, World.seed_value])) % 1000) / 1000.0
		var n := lerpf(0.6, 1.4, (luck - SOUR) / (1.0 - SOUR)) if luck >= SOUR else lerpf(-0.9, -0.5, luck / SOUR)
		n += _sum(PAIRS, a, b)
		if n > 0.0 and (a.traits.has("loner") or b.traits.has("loner")):
			n *= LONER
		_paces[k] = n
	var p: float = _paces[k]
	return maxf(p, 0.4) if crew.living() <= SMALL else p


## Moves a bond, and tells their stories when it makes them friends or rivals.
func add(a: Astronaut, b: Astronaut, amount: float) -> void:
	var was := between(a, b)
	var now := clampf(was + amount, -1.0, 1.0)
	all[key(a, b)] = now
	if was < FRIEND and now >= FRIEND:
		crew.diary.befriended(a, b)
	elif was > RIVAL and now <= RIVAL:
		crew.diary.note(a, "rival", {"other": b.name}, 0)
		crew.diary.note(b, "rival", {"other": a.name}, 0)


func are_friends(a: Astronaut, b: Astronaut) -> bool:
	return a != b and between(a, b) >= FRIEND


func are_rivals(a: Astronaut, b: Astronaut) -> bool:
	return a != b and between(a, b) <= RIVAL


## Living friends, the closest first.
func friends(a: Astronaut) -> Array:
	var out: Array = crew.astronauts.filter(func(o: Astronaut) -> bool: return o.alive and are_friends(a, o))
	out.sort_custom(func(x: Astronaut, y: Astronaut) -> bool:
		var bx := between(a, x)
		var by := between(a, y)
		return bx > by if bx != by else x.name < y.name)
	return out


func rivals(a: Astronaut) -> Array:
	return crew.astronauts.filter(func(o: Astronaut) -> bool: return o.alive and are_rivals(a, o))


func _has_enough(a: Astronaut) -> bool:
	return friends(a).size() >= ENOUGH


## A friend who is or was just now near, or "".
func company(a: Astronaut) -> String:
	var c: Array = _company.get(a.name, [])
	return c[0] if not c.is_empty() and World.tick - int(c[1]) <= LINGER else ""


## A rival who sleeps in the same building, or null.
func bad_neighbour(a: Astronaut) -> Astronaut:
	if a.home < 0 or not a.has_bed:
		return null
	for o in crew.astronauts:
		if o != a and o.alive and o.home == a.home and o.has_bed and are_rivals(a, o):
			return o
	return null


## Once a second: everyone who is together gets to know each other.
func tick(dt: float) -> void:
	var people: Array = crew.astronauts.filter(func(a: Astronaut) -> bool: return a.able() and a.landing <= 0.0)
	for i in people.size():
		var a: Astronaut = people[i]
		for j in range(i + 1, people.size()):
			var b: Astronaut = people[j]
			if a.pos.distance_squared_to(b.pos) > NEAR * NEAR:
				continue
			var now := between(a, b)
			var step := PACE * pace(a, b) * dt
			if step > 0.0 and now < FRIEND and now + step >= FRIEND and (_has_enough(a) or _has_enough(b)):
				step = 0.0
			if absf(now) < 1.0 or signf(step) != signf(now):
				add(a, b, step)
			if now >= FRIEND:
				_company[a.name] = [b.name, World.tick]
				_company[b.name] = [a.name, World.tick]


## Someone died: friends mourn, and leave a line for the memorial.
func lost(a: Astronaut) -> void:
	for f in friends(a):
		f.mourns = a.name
		f.mourns_left = MOURN_DAYS * Sim.DAY
		crew.diary.note(f, "lost_friend", {"other": a.name}, 0)
		if a.farewell.size() < 2:
			var said: Array = a.farewell.map(func(w: Array) -> String: return w[1])
			var left: Array = Chatter.FAREWELLS.filter(func(t: String) -> bool: return not said.has(t))
			a.farewell.append([f.name, left[crew.fun.randi() % left.size()]])


func save() -> Dictionary:
	var out := {}
	for k in all:
		out[k] = snappedf(all[k], 0.0001)
	return out


func restore(d: Dictionary) -> void:
	clear()
	for k in d:
		all[k] = float(d[k])
