extends RefCounted
## What astronauts do when there is nothing to do: stroll, stretch, sit by the hub, look at the tower, stand
## with a friend, or turn in early at night. It is not a job, so anyone doing this is still free for work, and
## `pose` ends the moment they get some.

const Nav := preload("res://src/systems/crew/nav.gd")
const Astronaut := preload("res://src/systems/crew/astronaut.gd")

## Cells away from which the hub, the tower and a friend draw someone.
const HUB_RANGE := 16.0
const TOWER_RANGE := 26.0
const FRIEND_RANGE := 12.0
const SITTERS := 3
## Days awake after which someone idle goes to bed when it is dark.
const EARLY_BED := 0.55
## Cells explored for a walk without purpose.
const EFFORT := 1500
const WORDS := {"sit": "Sitting for a while", "stretch": "Stretching", "look": "Looking at the tower", "chat": "Talking with %s"}

var crew: Node
## Something to look at, for how many more seconds. See crew.watch().
var _sight := Vector2.ZERO
var _sight_left: float = 0.0


func _init(owner: Node) -> void:
	crew = owner


func clear() -> void:
	_sight_left = 0.0


## Everyone without work turns to `at` and those who are not far come closer.
func watch(at: Vector2, seconds: float) -> void:
	_sight = at
	_sight_left = seconds
	for a in crew.astronauts:
		if a.able() and a.job.is_empty() and a.pos.distance_to(at) <= TOWER_RANGE:
			a.wander_in = 0.0


func tick(dt: float) -> void:
	_sight_left = maxf(0.0, _sight_left - dt)


func words(a: Astronaut) -> String:
	if a.pose == "":
		return ""
	return WORDS[a.pose] % a.plan.get("with", "a friend") if a.pose == "chat" else WORDS[a.pose]


## Called when someone idle has stopped walking: takes up what they came here for.
func arrive(a: Astronaut) -> void:
	var p := a.plan
	if not p.has("node") or a.node != p["node"]:
		a.plan = {}
		return
	p.erase("node")
	a.pose = p["pose"]
	a.wander_in = p["for"]
	if p.has("at"):
		crew.work._face(a, p["at"])
	if a.pose == "chat":
		var o := _named(p["with"])
		if o == null or not _free(o) or o.pos.distance_to(a.pos) > 3.0:
			a.pose = ""
			a.plan = {}
		elif o.pose == "" or o.pose == "stretch":
			# The other one turns round and stays for it.
			o.pose = "chat"
			o.plan = {"with": a.name}
			o.wander_in = maxf(o.wander_in, a.wander_in)
			crew.work._face(o, a.pos)


## Picks the next thing to do. `move` when they cannot stay where they are.
func choose(a: Astronaut, move: bool) -> void:
	a.pose = ""
	a.plan = {}
	var rng: RandomNumberGenerator = crew.fun
	if a.has_bed and a.awake >= EARLY_BED * Sim.DAY and crew.is_night():
		var bed: Building = crew.work._bed_near(a)
		if bed != null:
			crew.work._start(a, "sleep", [{"do": "sleep", "b": bed}])
			return
	a.wander_in = rng.randf_range(4.0, 10.0)
	if _sight_left > 1.0 and a.pos.distance_to(_sight) <= TOWER_RANGE:
		_go(a, "look", _sight, 3, 5, _sight_left)
		return
	var options: Array = ["stroll", "stroll", "stroll"]
	if not move:
		options.append_array(["stretch", "stretch", "sit"])
	var hub := _nearest("hub", a, HUB_RANGE)
	if hub != null and _sitting(hub) < SITTERS:
		options.append_array(["hub", "hub"])
	var tower := _nearest("elevator", a, TOWER_RANGE)
	if tower != null:
		options.append("tower")
	var friend := _idle_friend(a)
	if friend != null:
		options.append_array(["friend", "friend", "friend", "friend"])
	match options[rng.randi() % options.size()]:
		"stretch":
			a.pose = "stretch"
			a.wander_in = 4.0
		"sit":
			a.pose = "sit"
			a.wander_in = rng.randf_range(8.0, 14.0)
		"hub": _go(a, "sit", hub.centre(), 2, 3, rng.randf_range(12.0, 22.0), true)
		"tower": _go(a, "look", tower.centre(), 3, 5, rng.randf_range(8.0, 14.0))
		"friend":
			_go(a, "chat", friend.pos, 1, 1, rng.randf_range(9.0, 16.0))
			a.plan["with"] = friend.name
			# They wait for the one who comes over.
			friend.wander_in = maxf(friend.wander_in, 6.0)
		_: _stroll(a)


func _stroll(a: Astronaut) -> void:
	var rng: RandomNumberGenerator = crew.fun
	var from := a.anchor if a.anchor.x >= 0 else World.start_cell
	# Those who may be sent out or needed wait at home.
	if a.role in ["scout", "medic"] and Vector2(from - World.start_cell).length() > crew.Roles.SCOUT_HOME:
		from = World.start_cell
	if rng.randf() < 0.3:
		# Drift back to the hub after a while.
		a.anchor = Vector2i(-1, -1)
	for i in 8:
		var n := _free_node(from + Vector2i(rng.randi_range(-4, 4), rng.randi_range(-4, 4)), a)
		if n >= 0:
			crew.walker.request(a, {n: true}, EFFORT)
			return


## Walks to a free cell `least` to `most` cells from something and does `pose` there. `away`: with the back to it.
func _go(a: Astronaut, pose: String, at: Vector2, least: int, most: int, seconds: float, away: bool = false) -> void:
	var rng: RandomNumberGenerator = crew.fun
	for i in 12:
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(least, most)
		var n := _free_node(Vector2i((at + v).round()), a)
		if n < 0:
			continue
		var c := Vector2(Nav.cell(n))
		if c.distance_to(at) < least - 0.3:
			continue
		a.plan = {"node": n, "pose": pose, "at": c * 2.0 - at if away else at, "for": seconds}
		if n != a.node:
			crew.walker.request(a, {n: true}, EFFORT)
		return


func _free_node(c: Vector2i, a: Astronaut) -> int:
	if not World.in_bounds(c):
		return -1
	var n := Nav.node(c)
	return n if Nav.can_rest(n) and World.object_at(c) == null and not World.at_door(c) and not crew.walker.claimed(n, a) else -1


func _nearest(cls: String, a: Astronaut, reach: float) -> Building:
	for b in World.of_class(cls):
		if b.centre().distance_to(a.pos) <= reach:
			return b
	return null


func _sitting(hub: Building) -> int:
	var n := 0
	for o in crew.astronauts:
		if (o.pose == "sit" or o.plan.get("pose", "") == "sit") and o.pos.distance_to(hub.centre()) < 6.0:
			n += 1
	return n


static func _free(o: Astronaut) -> bool:
	return o.able() and o.inside == 0 and o.job.is_empty() and not o.moving() and o.landing <= 0.0


func _idle_friend(a: Astronaut) -> Astronaut:
	for o in crew.bonds.friends(a):
		if _free(o) and o.pose != "chat" and o.pos.distance_to(a.pos) <= FRIEND_RANGE:
			return o
	return null


func _named(who: String) -> Astronaut:
	for o in crew.astronauts:
		if o.alive and o.name == who:
			return o
	return null
