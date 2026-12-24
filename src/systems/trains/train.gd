extends RefCounted
## One train: an engine at each end and two cars between them. It never turns round; to go back the way
## it came the other engine leads.

## Cells the body covers when the leading engine stands in the middle of a cell.
const LENGTH := 4
## Distance between the middles of neighbouring cars, in cells.
const SPACING := 0.86
const CAPACITY := 40
## Cells kept behind the leading engine, a little more than the body so that it can be drawn between ticks.
const HISTORY := 6

var id: int = 0
## "solid" or "fluid": which stations it serves.
var cargo: String = "solid"
## Cell keys from the tail to the leading engine.
var trail: Array = []
## Cell keys still ahead on the way to the next stop.
var path: Array = []
## How far it is from the last cell of trail to the first of path, 0..1.
var progress: float = 0.0
var speed: float = 0.0
## [{item: String, n: int}], the first is right behind the leading engine.
var cars: Array = [{"item": "", "n": 0}, {"item": "", "n": 0}]
## "stop" at a station (or parked), "go" on the way, "lost" when there is no way.
var state: String = "stop"
## Station it stands at and station it is heading for, as building ids; 0 for none.
var at: int = 0
var next: int = 0
## Building ids of the stations it visits, in order.
var stops: Array = []
var timer: float = 0.0

## Cells of `path` it has claimed.
var claimed: int = 0
## Everything it holds in the driver's claims.
var holds: Dictionary = {}
var replan: bool = false
## True while the path is only a move to make room for turning back.
var shunting: bool = false
## Id of the train that holds what this one wants to claim next.
var blocked_by: int = 0
var retry: float = 0.0
var waited: float = 0.0
var said_lost: bool = false
var said_blocked: bool = false
## Part items left over from loading at a slow station.
var flow: float = 0.0
## Distance covered in the last tick, for drawing between ticks.
var step: float = 0.0


func lead() -> int:
	return trail.back()


func body() -> Array:
	return trail.slice(maxi(0, trail.size() - LENGTH))


## Lets the other engine lead. Only while standing in the middle of a cell.
func turn_back() -> void:
	trail = body()
	trail.reverse()
	cars.reverse()
	speed = 0.0
	step = 0.0


func load_count() -> int:
	return int(cars[0]["n"]) + int(cars[1]["n"])


func save() -> Dictionary:
	return {"id": id, "cargo": cargo, "trail": trail.duplicate(), "path": path.duplicate(), "progress": progress, "speed": speed,
		"cars": cars.duplicate(true), "state": state, "at": at, "next": next, "stops": stops.duplicate(), "timer": timer,
		"claimed": claimed, "shunting": shunting, "replan": replan, "said_lost": said_lost, "flow": flow}


func restore(d: Dictionary) -> void:
	id = int(d["id"]); cargo = d["cargo"]
	trail = _ints(d["trail"]); path = _ints(d["path"]); stops = _ints(d["stops"])
	progress = float(d["progress"]); speed = float(d["speed"]); timer = float(d["timer"]); flow = float(d["flow"])
	state = d["state"]; at = int(d["at"]); next = int(d["next"]); claimed = int(d["claimed"])
	shunting = d["shunting"]; replan = d["replan"]; said_lost = d["said_lost"]
	cars = []
	for c in d["cars"]:
		cars.append({"item": c["item"], "n": int(c["n"])})


static func _ints(a: Array) -> Array:
	return a.map(func(x: Variant) -> int: return int(x))


# ---------------------------------------------------------------- where the cars are

## Cell at a place in trail + path, continued straight past both ends.
func _cell(i: int) -> Vector2:
	var n := trail.size()
	if i < 0:
		return _cell(0) * (1.0 - i) + _cell(1) * i if n > 1 else _cell(0)
	if i < n:
		return Vector2(trail[i] % World.W, (trail[i] % (World.W * World.H)) / World.W)
	i -= n
	if i < path.size():
		return Vector2(path[i] % World.W, (path[i] % (World.W * World.H)) / World.W)
	return _cell(n - 1 + path.size()) * 2.0 - _cell(n - 2 + path.size()) if n > 1 else _cell(0)


## Position and direction of travel (0..3) at `back` cells behind the middle of the leading engine.
func place(back: float) -> Array:
	var u := trail.size() - 1 + progress - back
	var i := roundi(u)
	var t := u - i + 0.5
	var c := _cell(i)
	var a := (_cell(i - 1) + c) * 0.5
	var b := (c + _cell(i + 1)) * 0.5
	var pos := a.lerp(c, t).lerp(c.lerp(b, t), t)
	var d := (c - a) if t < 0.5 else (b - c)
	return [pos, maxi(0, Iso.dir_index(Vector2i((d * 2.0).round())))]
