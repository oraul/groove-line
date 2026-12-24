extends RefCounted
## Moves astronauts along their paths and shares the path searching out over ticks.

const Nav := preload("res://src/systems/crew/nav.gd")
const PathSearch := preload("res://src/systems/crew/path_search.gd")
const Astronaut := preload("res://src/systems/crew/astronaut.gd")

## Cells per second on plain ground.
const SPEED := 3.0
## Nodes explored per tick by all searches together.
const BUDGET := 200
const NODE_CAP := 6000
const ORDER_CAP := 24000
const HOP_PX := 30.0
## How long to wait for someone in the way before squeezing past.
const YIELD := 0.4
## Cells a train must be away before anyone crosses its track.
const TRAIN_GAP := 3

var crew: Node
var _queue: Array = []


func _init(owner: Node) -> void:
	crew = owner


func clear() -> void:
	_queue.clear()


## Asks for a path from where the astronaut will next be standing. The result arrives in a later tick:
## either the astronaut starts walking or `no_path` is set.
func request(a: Astronaut, goals: Dictionary, cap: int = NODE_CAP, partial: bool = false) -> void:
	stop(a)
	a.no_path = false
	var s := PathSearch.new(a.destination(), goals, cap, func(n: int) -> bool: return claimed(n, a))
	a.search = s
	_queue.append({"a": a, "search": s, "partial": partial})


## Drops the path, but lets a step or a hop that has begun reach a cell to stand on.
func stop(a: Astronaut) -> void:
	a.search = null
	if a.next >= 0 and Nav.can_rest(a.next):
		a.path_i = a.path.size()
		return
	if a.next < 0 and Nav.can_rest(a.node):
		a.path_i = a.path.size()
		return
	for i in range(a.path_i, a.path.size()):
		if Nav.can_rest(a.path[i]):
			a.path = a.path.slice(a.path_i, i + 1)
			a.path_i = 0
			return
	a.path_i = a.path.size()


## Whether another astronaut stands on this node or is about to.
func claimed(n: int, except: Astronaut = null) -> bool:
	for o in crew.astronauts:
		if o != except and o.alive and o.carried_by == null and o.inside == 0 and o.destination() == n:
			return true
	return false


func run_searches() -> void:
	var left := BUDGET
	while left > 0 and not _queue.is_empty():
		var q: Dictionary = _queue[0]
		var a: Astronaut = q["a"]
		var s: PathSearch = q["search"]
		if a.search != s:
			_queue.pop_front()
			continue
		left -= maxi(1, s.run(left))
		if s.status == PathSearch.RUNNING:
			break
		_queue.pop_front()
		a.search = null
		if s.status == PathSearch.FOUND:
			_follow(a, s.path())
		elif q["partial"] and s.closest != s.start:
			_follow(a, s.path(s.closest))
		else:
			a.no_path = true


func _follow(a: Astronaut, nodes: PackedInt32Array) -> void:
	# The search began at the end of whatever was left of the old path.
	var p := a.path.slice(a.path_i)
	p.append_array(nodes.slice(1))
	a.path = p
	a.path_i = 0


## One tick of walking.
func move(a: Astronaut, dt: float) -> void:
	var left := dt
	while left > 0.0:
		if a.next < 0:
			if not _begin_step(a, left):
				break
		var rate := _rate(a)
		var need := (1.0 - a.t) / rate
		if need > left:
			a.t += rate * left
			left = 0.0
		else:
			left -= need
			var hop := Nav.walk(a.node) == Nav.HOP
			a.node = a.next
			a.next = -1
			a.t = 0.0
			a.forced = false
			a.level = Nav.level(a.node)
			if hop and Nav.can_rest(a.node):
				crew.health.landed(a)
				if not a.able():
					break
	_place(a)
	if a.lift > 0.0:
		crew.health.watch_track(a)


func _rate(a: Astronaut) -> float:
	var weather := Sim.sys("weather")
	var r: float = SPEED * crew.pace(a) * (weather.walk_factor() if weather != null else 1.0)
	if not a.forced:
		match Nav.walk(a.next):
			Nav.SLOW: r *= minf(1.0, 0.5 * a.mod("rough"))
			Nav.FREE:
				if Nav.paved(a.next): r *= 1.25
	return r


## Starts the step to the next node of the path. Returns false when standing still.
func _begin_step(a: Astronaut, dt: float) -> bool:
	if not Nav.can_rest(a.node) and (a.path_i >= a.path.size() or not _open_ahead(a)):
		if Nav.stairs_at(Nav.cell(a.node)) == null or a.path_i >= a.path.size():
			return step_aside(a)
	if a.path_i >= a.path.size():
		return false
	if not _open_ahead(a):
		# Something was built in the way: whoever asked for the path will ask again.
		a.path_i = a.path.size()
		return false
	var n := a.path[a.path_i]
	if a.wait < YIELD and _in_the_way(a, n):
		a.wait += dt
		return false
	if _train_ahead(a):
		return false
	a.wait = 0.0
	a.path_i += 1
	_step_to(a, n)
	return true


## The next step is possible, and if it is a hop there is somewhere to land.
func _open_ahead(a: Astronaut) -> bool:
	var from := a.node
	for i in range(a.path_i, a.path.size()):
		var n := a.path[i]
		var ok := false
		for d in 4:
			if Nav.neighbour(from, d) == n:
				ok = true
				break
		if not ok:
			return false
		if Nav.walk(n) != Nav.HOP:
			return true
		from = n
	return false


## A train is about to pass over the track this step, or the hop it begins, leads across.
func _train_ahead(a: Astronaut) -> bool:
	# Nobody stops on the track itself.
	if not Nav.can_rest(a.node):
		return false
	var trains := Sim.sys("trains")
	if trains == null or not trains.has_method("train_near"):
		return false
	for i in range(a.path_i, a.path.size()):
		var c := Nav.cell(a.path[i])
		var b: Building = World.object_at(c, Nav.level(a.path[i]))
		if b != null and b.built and b.cls() == "track" and trains.train_near(c, TRAIN_GAP):
			return true
		if Nav.walk(a.path[i]) != Nav.HOP:
			break
	return false


func _in_the_way(a: Astronaut, n: int) -> bool:
	var mine: int = crew.astronauts.find(a)
	# Nobody waits in the middle of a hop.
	if not Nav.can_rest(a.node):
		return false
	for i in crew.astronauts.size():
		var o: Astronaut = crew.astronauts[i]
		if o == a or not o.alive or o.carried_by != null or o.inside != 0:
			continue
		if o.next == n or (o.next < 0 and o.node == n):
			return true
		if o.node == n and o.next == a.node and i < mine:
			return true
	return false


func _step_to(a: Astronaut, n: int) -> void:
	a.next = n
	a.t = 0.0
	var v := Nav.cell(n) - Nav.cell(a.node)
	if v != Vector2i.ZERO:
		a.facing = (0 if v.x > 0 else 2) if absi(v.x) >= absi(v.y) else (1 if v.y > 0 else 3)


## Leaves a cell that can no longer be stood on for the nearest free one.
func step_aside(a: Astronaut) -> bool:
	var n := Nav.nearest_rest(a.node, 12, func(x: int) -> bool: return claimed(x, a))
	if n < 0:
		return false
	a.search = null
	a.path_i = a.path.size()
	a.forced = true
	_step_to(a, n)
	return true


func _node_height(n: int) -> float:
	if n >= Nav.LAYER:
		return 1.0
	return 0.5 if Nav.stairs_at(Nav.cell(n)) != null else 0.0


## Works out the exact position from the current step.
func _place(a: Astronaut) -> void:
	var from := Vector2(Nav.cell(a.node))
	if a.next < 0:
		a.pos = from
		a.height = _node_height(a.node)
		a.lift = 0.0
		return
	a.pos = from.lerp(Vector2(Nav.cell(a.next)), a.t)
	a.height = lerpf(_node_height(a.node), _node_height(a.next), a.t)
	var up := Nav.walk(a.node) == Nav.HOP
	var over := Nav.walk(a.next) == Nav.HOP
	if a.forced:
		a.lift = HOP_PX * 0.6 * sin(PI * a.t)
	elif over and up:
		a.lift = HOP_PX * (1.0 - 0.3 * sin(PI * a.t))
	elif over:
		a.lift = HOP_PX * sin(PI * 0.5 * a.t)
	elif up:
		a.lift = HOP_PX * cos(PI * 0.5 * a.t)
	else:
		a.lift = 0.0
