extends RefCounted
## Machines that are jammed or slowed down for a while, and the astronauts on their way to help.
##
## A machine counts its work in b.data.prog. Every tick, after the machines have run, the share of the new
## work a troubled machine should not have done is taken back. Nothing here lasts: a jam nobody clears
## works itself loose.

const SLOW_TIME := 180.0
const FOREVER := 420.0
## Seconds of work at the machine, and how close is close enough.
const FIX_TIME := 5.0
const NEAR := 2.2
const RETRY := 12.0

## Building id -> {speed: float, until: float, prog: float, who: String, left: float, retry: float}
var list: Dictionary = {}
var events: Node


func _init(owner: Node) -> void:
	events = owner


func start(id: int, speed: float, seconds: float) -> void:
	var b: Building = World.buildings.get(id)
	if b == null:
		return
	list[id] = {"speed": speed, "until": Sim.time + seconds, "prog": float(b.data.get("prog", 0.0)), "who": "", "left": FIX_TIME, "retry": 0.0}
	World.building_changed.emit(b)


## Sends someone to put it right. Whoever is alive goes when `who` cannot.
func send(id: int, who: String) -> void:
	if list.has(id):
		list[id]["who"] = who
		list[id]["retry"] = 0.0


func clear(id: int) -> void:
	if list.erase(id) and World.buildings.has(id):
		World.building_changed.emit(World.buildings[id])


func tick(dt: float) -> void:
	for id in list.keys():
		var t: Dictionary = list[id]
		var b: Building = World.buildings.get(id)
		if b == null or Sim.time >= float(t["until"]):
			clear(id)
			continue
		var now := float(b.data.get("prog", 0.0))
		if now > float(t["prog"]):
			now = float(t["prog"]) + (now - float(t["prog"])) * float(t["speed"])
			b.data["prog"] = now
		t["prog"] = now
		if t["who"] != "":
			_help(id, b, t, dt)


func _help(id: int, b: Building, t: Dictionary, dt: float) -> void:
	var crew := Sim.sys("crew")
	var a := _person(t["who"])
	if a == null and crew != null:
		for o in crew.astronauts:
			if o.alive and o.state != "collapsed" and (a == null or o.pos.distance_to(b.centre()) < a.pos.distance_to(b.centre())):
				a = o
		if a != null:
			t["who"] = a.name
	if a == null:
		return
	var half := Vector2(Iso.footprint(b.size(), b.facing)) * 0.5
	var off: Vector2 = (a.pos - b.centre()).abs() - half
	if maxf(off.x, off.y) < NEAR:
		t["left"] = float(t["left"]) - dt
		if float(t["left"]) <= 0.0:
			clear(id)
			World.say("good", "%s got the %s running again." % [a.name, String(b.def["name"]).to_lower()], b.cell)
		return
	t["retry"] = float(t["retry"]) - dt
	if float(t["retry"]) <= 0.0:
		t["retry"] = RETRY
		crew.send_to(a, b.cell + Vector2i(0, Iso.footprint(b.size(), b.facing).y))


static func _person(who: String) -> Object:
	var crew := Sim.sys("crew")
	if crew != null:
		for a in crew.astronauts:
			if a.name == who and a.alive and a.state != "collapsed":
				return a
	return null


func save() -> Array:
	var out: Array = []
	for id in list:
		var t: Dictionary = list[id].duplicate()
		t["id"] = id
		out.append(t)
	return out


func restore(saved: Array) -> void:
	list.clear()
	for e in saved:
		var t: Dictionary = e.duplicate()
		t.erase("id")
		list[int(e["id"])] = t
