extends RefCounted
## Moves the trains, keeps them apart and loads and unloads them.
##
## CLAIMS. A cell belongs to one train at a time: the cells under it and those it has claimed ahead. A
## train drives only onto claimed cells, so trains cannot touch. It claims up to the next place where it
## may wait, all of it or nothing. It may wait at its stop, or on a loop where no part of it covers a
## junction or a single line. A single line section also belongs to one train at a time, claimed together
## with the way out of it. As loops are one-way (see network.gd), trains never meet head-on.
##
## Trains can still fill up a small loop so that each waits for the next one round. When that happens one
## of them takes the nearest turning that is free and comes back later.

const Network := preload("res://src/systems/trains/network.gd")
const Train := preload("res://src/systems/trains/train.gd")

const SPEED := 6.0
const ACCEL := 6.0
## Cells claimed ahead at full speed; enough to brake.
const LOOK := 4
const MIN_STOP := 3.0
const MAX_STOP := 15.0
## Items moved per tick at a station with and without power.
const LOADING := 2.0
const SLOW := 0.3
const CLEARS := 6.0
const BLOCKED_ALERT := 180.0

var net: Network
## The same array as in the trains system.
var trains: Array
## Cell key -> train id, and minus the section number -> train id.
var claims: Dictionary = {}
## Cells already uncovered by a train.
var _cleared: Dictionary = {}


func _init(network: Network, all: Array) -> void:
	net = network
	trains = all


func clear() -> void:
	claims.clear()
	_cleared.clear()


func tick(t: Train, dt: float) -> void:
	t.step = 0.0
	match t.state:
		"stop": _stand(t, dt)
		"go": _drive(t, dt)


# ---------------------------------------------------------------- at a station

func _stand(t: Train, dt: float) -> void:
	t.timer += dt
	var b: Building = net.stations.get(t.at)
	var done := b == null or not serves(b, t)
	if not done:
		done = _transfer(t, b)
	if t.timer >= MIN_STOP and (done or t.timer >= MAX_STOP):
		t.retry -= dt
		if t.retry <= 0.0:
			t.retry = 1.0
			depart(t)


static func serves(b: Building, t: Train) -> bool:
	return b.data.get("stop", true) and Network.cargo_of(b) == t.cargo


## Moves goods for one tick. Returns true when there is nothing more to wait for.
func _transfer(t: Train, b: Building) -> bool:
	t.flow += LOADING if b.powered else LOADING * SLOW
	var n := int(t.flow)
	t.flow -= n
	if b.data.get("mode", "load") == "load":
		for car in t.cars:
			if car["n"] == 0:
				car["item"] = _pick(b, t, car)
			var got := World.take(b, car["item"], mini(n, Train.CAPACITY - car["n"])) if car["item"] != "" else 0
			car["n"] += got
			n -= got
		return t.load_count() >= Train.CAPACITY * t.cars.size()
	var room := int(b.def.get("capacity", 0)) - b.count(b.inv) - b.count(b.outbuf)
	var empty := true
	for car in t.cars:
		var item: String = car["item"]
		if car["n"] == 0 or b.data.get("item", item) != item:
			continue
		var give := mini(mini(n, room), car["n"])
		if give > 0:
			b.data["item"] = item
			b.outbuf[item] = int(b.outbuf.get(item, 0)) + give
			car["n"] -= give
			n -= give
			room -= give
		if car["n"] > 0:
			empty = false
		else:
			car["item"] = ""
	return empty


## What an empty car takes: the most plentiful goods the other car is not still filling up with.
func _pick(b: Building, t: Train, car: Dictionary) -> String:
	var best := ""
	for item in b.inv:
		if Defs.items.get(item, {}).get("fluid", false) != (t.cargo == "fluid"):
			continue
		var taken := false
		for other in t.cars:
			if not is_same(other, car) and other["item"] == item and other["n"] < Train.CAPACITY:
				taken = true
		if not taken and int(b.inv[item]) > int(b.inv.get(best, 0)):
			best = item
	return best


# ---------------------------------------------------------------- choosing the way

## Brings a train's list of stations up to date. Stations that cannot be reached any more stay on it.
func update_stops(t: Train) -> void:
	var keep: Array = t.stops.filter(func(id: int) -> bool: return net.stations.has(id) and serves(net.stations[id], t))
	var here: Array = []
	for k in t.body():
		if net.net_of.has(k):
			here = net.order(net.net_of[k], t.cargo)
			break
	if keep.all(func(id: int) -> bool: return here.has(id)):
		t.stops = here.duplicate()
	else:
		t.stops = keep + here.filter(func(id: int) -> bool: return not keep.has(id))


## Leaves for the next station, or stays when there is no other.
func depart(t: Train) -> void:
	if t.stops.is_empty() or t.stops == [t.at]:
		return
	_head_for(t, t.stops[(t.stops.find(t.at) + 1) % t.stops.size()])


func _head_for(t: Train, station: int) -> void:
	t.next = station
	t.replan = false
	t.shunting = false
	t.claimed = 0
	var way: Variant = _plan(t)
	if way == null:
		t.path = []
		t.state = "lost"
		t.speed = 0.0
		if not t.said_lost:
			t.said_lost = true
			World.say("line", "A train has no way to its next station.", Network.cell_of(t.lead()))
		return
	t.said_lost = false
	t.path = way
	t.state = "go"
	t.at = 0
	t.waited = 0.0
	t.said_blocked = false
	if t.path.is_empty():
		_arrive(t)


func _arrive(t: Train) -> void:
	t.state = "stop"
	t.at = t.next
	t.timer = 0.0
	t.retry = 0.0
	t.speed = 0.0


## The way to the next station, or null. Turns the train back first when that is the better way.
func _plan(t: Train) -> Variant:
	var b: Building = net.stations.get(t.next)
	if b == null:
		return null
	var goals := {}
	for k in net.stop_keys(b):
		goals[k] = true
	var body := t.body()
	var nets := {}
	for k in body:
		if goals.has(k):
			return []
		if net.net_of.has(k):
			nets[net.net_of[k]] = true
	if not goals.keys().any(func(k: int) -> bool: return nets.has(net.net_of[k])):
		return null
	var ahead: Variant = net.route(body[-1], body[-2], goals)
	var back: Variant = net.route(body[0], body[1], goals)
	# On a loop it goes round rather than back: backing out would block those behind it.
	var may_back: bool = net.section.get(body[0], 0) > 0
	if back != null and (ahead == null or (may_back and back.size() + 2 < ahead.size())):
		t.turn_back()
		return _pull_in(t.body(), back)
	if ahead != null:
		return _pull_in(body, ahead)
	# The station lies beside or under the train: move on a little until one end can get there.
	for turned in [false, true]:
		var ends := body.duplicate()
		if turned:
			ends.reverse()
		var way: Variant = _make_room(ends, goals)
		if way != null:
			if turned:
				t.turn_back()
			t.shunting = true
			return way
	return null


func _make_room(body: Array, goals: Dictionary) -> Variant:
	var todo: Array = [[]]
	while not todo.is_empty():
		var way: Array = todo.pop_front()
		var line: Array = body + way
		if not way.is_empty() and (net.route(line[-1], line[-2], goals) != null
				or net.route(line[-Train.LENGTH], line[1 - Train.LENGTH], goals) != null):
			return way
		if way.size() < Train.LENGTH + 2:
			for v in net.onward.get(line[-1], []):
				if v != line[-2]:
					todo.append(way + [v])
	return null


## Runs on past the station by up to two cells of plain straight track so that the cars stand beside it.
func _pull_in(body: Array, way: Array) -> Array:
	for i in 2:
		var line: Array = body + way
		var last: int = line[-1]
		var on: int = last * 2 - line[-2]
		if not net.onward.get(last, []).has(on) or net.links[on].size() > 2 or net.section[on] != net.section[last]:
			break
		way.append(on)
	return way


# ---------------------------------------------------------------- driving

func _drive(t: Train, dt: float) -> void:
	if t.path.is_empty():
		if t.stops.is_empty():
			# Nowhere to go: park until a station takes trains again.
			t.next = 0
			_arrive(t)
		elif t.replan or t.shunting:
			_head_for(t, t.next if t.stops.has(t.next) else t.stops[0])
		else:
			_arrive(t)
		return
	t.retry -= dt
	if t.retry <= 0.0:
		while t.claimed < mini(LOOK, t.path.size()):
			if not claim(t):
				t.retry = 0.3
				if t.claimed == 0 and _going_round(t):
					_step_aside(t)
				break
	var left := t.claimed - t.progress
	if left <= 0.0:
		t.speed = 0.0
		t.waited += dt
		if t.waited > BLOCKED_ALERT and not t.said_blocked:
			t.said_blocked = true
			World.say("line", "Trains are in each other's way. Take one off or add track.", Network.cell_of(t.lead()))
		return
	t.waited = 0.0
	t.speed = maxf(0.5, minf(minf(t.speed + ACCEL * dt, SPEED), sqrt(2.0 * ACCEL * left)))
	t.step = minf(t.speed * dt, left)
	if left - t.step < 0.02:
		t.step = left
	t.progress += t.step
	if t.progress < 1.0 - 1e-6:
		return
	t.progress = maxf(0.0, t.progress - 1.0)
	if t.progress < 1e-6:
		t.progress = 0.0
	t.trail.append(t.path.pop_front())
	t.trail = t.trail.slice(-Train.HISTORY)
	t.claimed -= 1
	hold(t)
	if not _cleared.has(t.lead()):
		_cleared[t.lead()] = true
		World.reveal(Network.cell_of(t.lead()), CLEARS)


## Claims the cells up to the next place where the train may wait. All or nothing.
func claim(t: Train) -> bool:
	var line: Array = t.body() + t.path
	var first := line.size() - t.path.size() + t.claimed
	for i in range(first, line.size()):
		var k: int = line[i]
		var s: int = net.section.get(k, 0)
		for claim_key in ([k, -s] if s > 0 else [k]):
			if claims.get(claim_key, t.id) != t.id:
				t.blocked_by = claims[claim_key]
				return false
		if i == line.size() - 1 or _may_wait(line, i):
			t.claimed += i - first + 1
			t.blocked_by = 0
			hold(t)
			return true
	return false


## True when the train it waits for waits for another, and so on, back to this one.
func _going_round(t: Train) -> bool:
	var other: Train = _by_id(t.blocked_by)
	for i in trains.size():
		if other == null or other == t:
			break
		if other.state != "go" or other.claimed > 0:
			return false
		other = _by_id(other.blocked_by)
	return other == t


func _by_id(id: int) -> Train:
	for t in trains:
		if t.id == id:
			return t
	return null


## Heads for the nearest place to wait that is free all the way.
func _step_aside(t: Train) -> void:
	var body := t.body()
	var came := {t.lead(): -1}
	var todo: Array = [t.lead()]
	var i := 0
	while i < todo.size():
		var u: int = todo[i]
		i += 1
		var way: Array = []
		var k := u
		while k != t.lead():
			way.push_front(k)
			k = came[k]
		if not way.is_empty() and _may_wait(body + way, body.size() + way.size() - 1):
			t.path = way
			t.shunting = true
			claim(t)
			return
		for v in net.onward.get(u, []):
			if came.has(v) or claims.get(v, t.id) != t.id or (u == t.lead() and v == body[-2]):
				continue
			if net.section[v] == 0 or claims.get(-net.section[v], t.id) == t.id:
				came[v] = u
				todo.append(v)


func _may_wait(line: Array, i: int) -> bool:
	for j in range(maxi(0, i - Train.LENGTH + 1), i + 1):
		if net.section.get(line[j], 1) != 0 or net.links[line[j]].size() > 2:
			return false
	return true


## Holds exactly what the train covers and has claimed, and lets go of the rest.
func hold(t: Train) -> void:
	var now := {}
	for k in t.body() + t.path.slice(0, t.claimed):
		if claims.get(k, t.id) == t.id:
			now[k] = true
		var s: int = net.section.get(k, 0)
		if s > 0 and claims.get(-s, t.id) == t.id:
			now[-s] = true
	release(t)
	for k in now:
		claims[k] = t.id
	t.holds = now


func release(t: Train) -> void:
	for k in t.holds:
		if claims.get(k, 0) == t.id:
			claims.erase(k)
	t.holds = {}


## After the track or the stations changed: checks every train's way and shares the cells out again.
func track_changed() -> void:
	claims.clear()
	var before := {}
	for t in trains:
		update_stops(t)
		before[t] = t.claimed
		t.holds = {}
		t.claimed = 1 if t.progress > 0.0 else 0
		if t.state == "lost":
			t.state = "go"
			t.replan = true
		elif t.state == "go" and (not t.stops.has(t.next) or not _still_good(t)):
			# A move between two cells is always finished.
			t.path = t.path.slice(0, t.claimed)
			t.replan = true
		hold(t)
	var order := trains.duplicate()
	order.sort_custom(func(x: Train, y: Train) -> bool: return before[x] > before[y])
	for t in order:
		while t.claimed < mini(before[t], t.path.size()) and claim(t):
			pass


func _still_good(t: Train) -> bool:
	var here := t.lead()
	for k in t.path:
		if not net.onward.get(here, []).has(k):
			return false
		here = k
	if t.shunting or t.replan:
		return true
	var keys := net.stop_keys(net.stations[t.next])
	for k in (t.body() + t.path).slice(-3):
		if keys.has(k):
			return true
	return false


# ---------------------------------------------------------------- putting a train on the track

## Four free cells in a row, tail first, that reach the station; as far as possible with the leading
## engine at the station. Empty when there are none.
func find_place(b: Building) -> Array:
	var stops: Array = net.stop_keys(b)
	var leads: Array = stops.duplicate()
	var i := 0
	while i < leads.size() and leads.size() < 40:
		for v in net.onward[leads[i]]:
			if not leads.has(v):
				leads.append(v)
		i += 1
	for k in leads:
		var line := _line_to([k], stops)
		if not line.is_empty():
			var way := _pull_in(line, [])
			while way.any(func(x: int) -> bool: return claims.has(x)):
				way.pop_back()
			return (line + way).slice(-Train.LENGTH)
	return []


## Extends a row of cells backwards, against the direction of travel.
func _line_to(line: Array, stops: Array) -> Array:
	var k: int = line[0]
	if claims.has(k) or (net.section[k] > 0 and claims.has(-net.section[k])):
		return []
	if line.size() == Train.LENGTH:
		return line if line.any(func(x: int) -> bool: return stops.has(x)) else []
	for v in net.links[k]:
		if not line.has(v) and net.onward[v].has(k):
			var longer := _line_to([v] + line, stops)
			if not longer.is_empty():
				return longer
	return []
