extends RefCounted
## The rovers. Each bay has one: it drives out in a straight line, clears the shadow, and comes back.
##
## Kept in the bay's Building.data.rover: {dir, out: true on the way out, at: cells from the bay, rest: seconds}.

const REACH := 60
const SPEED := 8.0
const CLEARS := 10.0
const REST := 60.0
const SLOW := 0.3
## Map directions in the order of the bay's actions: label and facing.
const WAYS := [["north", 3], ["east", 0], ["south", 1], ["west", 2]]

## Building id -> bay whose rover is out or resting.
var active: Dictionary = {}


func clear() -> void:
	active.clear()


func index(b: Building) -> void:
	if b.built and b.cls() == "rover_bay" and not b.data.get("rover", {}).is_empty():
		active[b.id] = b


func forget(b: Building) -> void:
	active.erase(b.id)


## The cell `n` steps out from the bay, the first one beside its wall.
static func cell_at(b: Building, dir: int, n: float) -> Vector2:
	var f := Iso.footprint(b.size(), b.facing)
	var from := Vector2(b.cell + Vector2i((f.x - 1) / 2, (f.y - 1) / 2))
	match dir:
		0: from.x = b.cell.x + f.x
		1: from.y = b.cell.y + f.y
		2: from.x = b.cell.x - 1
		3: from.y = b.cell.y - 1
	return from + Vector2(Iso.DIRS[dir]) * n


func _open(b: Building, dir: int, n: int) -> bool:
	return n < REACH and World.walk(Vector2i(cell_at(b, dir, n)), b.level) != World.Walk.BLOCKED


func actions(b: Building) -> Array:
	if not b.data.get("rover", {}).is_empty():
		return []
	return WAYS.map(func(w: Array) -> Dictionary: return {"id": "scout_" + w[0], "label": "Scout " + w[0]})


func send(b: Building, way: String) -> bool:
	if not b.built or not b.data.get("rover", {}).is_empty():
		return false
	for w in WAYS:
		if w[0] == way:
			if not _open(b, w[1], 0):
				World.say("info", "The rover cannot get out on that side.", b.cell)
				return false
			b.data["rover"] = {"dir": w[1], "out": true, "at": 0.0, "rest": 0.0}
			active[b.id] = b
			World.reveal(Vector2i(cell_at(b, w[1], 0)), CLEARS)
			return true
	return false


func tick(dt: float) -> void:
	for id in active.keys():
		var b: Building = active[id]
		var r: Dictionary = b.data["rover"]
		if r["rest"] > 0.0:
			r["rest"] -= dt if b.powered else dt * SLOW
			if r["rest"] <= 0.0:
				b.data.erase("rover")
				active.erase(id)
		elif r["out"]:
			var goal: float = r["at"] + SPEED * dt
			var n := floori(r["at"]) + 1
			while n <= ceili(goal):
				if not _open(b, r["dir"], n):
					goal = n - 1
					r["out"] = false
					break
				n += 1
			if floori(goal) > floori(r["at"]):
				World.reveal(Vector2i(cell_at(b, r["dir"], floorf(goal))), CLEARS)
			r["at"] = goal
		else:
			r["at"] = maxf(0.0, r["at"] - SPEED * dt)
			if r["at"] <= 0.0:
				r["rest"] = REST
				World.say("info", "The rover is back.", b.cell)


func describe(b: Building) -> String:
	var r: Dictionary = b.data.get("rover", {})
	if r.is_empty():
		return "The rover is ready."
	if r["rest"] > 0.0:
		return "The rover is charging: %d s." % ceili(r["rest"] if b.powered else r["rest"] / SLOW)
	return "The rover is driving out." if r["out"] else "The rover is on its way back."
