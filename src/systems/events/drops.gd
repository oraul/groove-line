extends RefCounted
## Supply capsules: one falls near the hub, somebody unpacks it and the goods go to storage. When nobody
## has time it opens by itself after a while, so nothing is lost.

const FALL := 3.0
const UNPACK := 4.0
const ALONE := 60.0
const LINGER := 40.0
const NEAR := 2.6

## [{cell: Vector2i, items: Dictionary, born: float, left: float, open: float (time it was emptied, or -1), sent: bool}]
var list: Array = []
var events: Node


func _init(owner: Node) -> void:
	events = owner


func send(items: Dictionary) -> void:
	var cell := _spot()
	list.append({"cell": cell, "items": items.duplicate(), "born": Sim.time, "left": UNPACK, "open": -1.0, "sent": false})
	World.say("good", "A supply capsule is coming down near the hub.", cell)


## Open ground a few steps from the hub.
func _spot() -> Vector2i:
	for r in range(5, 16):
		for i in 24:
			var c := World.start_cell + Vector2i((Vector2.from_angle(TAU * (i + 5) / 24.0) * r).round())
			if _clear(c):
				return c
	return World.start_cell


func _clear(c: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			var at := c + Vector2i(x, y)
			if World.walk(at) != World.Walk.FREE or World.object_at(at) != null or World.deposits.has(at) or not World.is_seen(at):
				return false
	return not list.any(func(d: Dictionary) -> bool: return (d["cell"] - c).length_squared() < 16)


func tick(dt: float) -> void:
	for d in list.duplicate():
		if d["open"] >= 0.0:
			if Sim.time - d["open"] > LINGER:
				list.erase(d)
			continue
		var age: float = Sim.time - d["born"]
		if age < FALL:
			continue
		var crew := Sim.sys("crew")
		var near: Object = crew.astronaut_near(Vector2(d["cell"]), NEAR) if crew != null else null
		if near != null and near.state != "collapsed":
			d["left"] -= dt
		elif not d["sent"] and crew != null and World.tick % 10 == 0:
			_call_someone(crew, d)
		if d["left"] <= 0.0 or age > ALONE:
			_open(d, near)


## Whoever has nothing to do goes to look.
func _call_someone(crew: Object, d: Dictionary) -> void:
	var best: Object = null
	for a in crew.astronauts:
		if a.alive and a.state == "fine" and a.get("job") is Dictionary and a.job.is_empty() \
				and (best == null or a.pos.distance_to(d["cell"]) < best.pos.distance_to(d["cell"])):
			best = a
	if best != null:
		d["sent"] = true
		crew.send_to(best, d["cell"] + Vector2i(1, 1))


func _open(d: Dictionary, who: Object) -> void:
	d["open"] = Sim.time
	for item in d["items"]:
		World.refund(item, int(d["items"][item]), d["cell"])
	var what: String = events.list_items(d["items"])
	World.say("stock", "%s: %s." % ["%s unpacked the capsule" % who.name if who != null else "The capsule is unpacked", what], d["cell"])
	events.log("A capsule brought %s." % what, "stock")


func save() -> Array:
	return list.map(func(d: Dictionary) -> Dictionary:
		var e := d.duplicate(true)
		e["cell"] = World.pack(d["cell"])
		return e)


func restore(saved: Array) -> void:
	list.clear()
	for e in saved:
		var items := {}
		for k in e["items"]:
			items[k] = int(e["items"][k])
		list.append({"cell": World.unpack(e["cell"]), "items": items, "born": float(e["born"]), "left": float(e["left"]),
			"open": float(e["open"]), "sent": bool(e["sent"])})
