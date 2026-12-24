extends RefCounted
## Small requests from orbit. From the first tower section on, the elevator also asks for a handful of one
## instrument the colony makes, a different one each time. When they are there a small cabin takes them up and
## plays a few notes. The order of the tower always comes first, and nothing waits for a small request.
##
## `item` and `n` are what orbit asks for now ("" between two requests). How many of them the elevator holds is
## in the elevator's data.orbit_got; data.orbit names the item, so the crew brings it even while the player
## holds the parts of the tower back.

const Instruments := preload("res://src/data/instruments.gd")
const Words := preload("res://src/systems/production/words.gd")

## Seconds between one small cabin and the next request.
const PAUSE := 300.0
## After this long without a delivery another instrument takes its turn, or the cabin leaves with what it has.
const STALE := 300.0
## Every so many small cabins a capsule with parts comes back.
const PARTS_EVERY := 3
const MOOD := 0.04

var item: String = ""
var n: int = 0
var since: float = 0.0
var next: float = 0.0
## Small cabins sent so far.
var sent: int = 0
## Item -> number of the request that last asked for it.
var asked: Dictionary = {}
## Items that have gone up in a small cabin.
var thanked: Dictionary = {}
var _count: int = 0


func clear() -> void:
	item = ""
	n = 0
	since = 0.0
	next = 0.0
	sent = 0
	_count = 0
	asked = {}
	thanked = {}


## Opens a request when it is time. `order` is what the tower asks for now. Returns true when something changed.
func look(order: Dictionary, got: int) -> bool:
	if item != "" and Sim.time - since < STALE:
		return false
	if got > 0:
		n = got
		return true
	if item == "" and Sim.time < next:
		return false
	var pick := _choose(order)
	if pick == "" or pick == item:
		since = Sim.time
		return false
	item = pick
	n = int(Instruments.TABLE[pick]["ask"])
	since = Sim.time
	_count += 1
	asked[pick] = _count
	return true


## The instrument asked for longest ago among those being made; rather one the tower does not want as well.
func _choose(order: Dictionary) -> String:
	var best := ""
	var best_score := 1 << 40
	var made := makeable()
	for i in made:
		var score := int(asked.get(i, 0)) + (1 << 30 if order.has(i) else 0)
		if score < best_score:
			best = i
			best_score = score
	return best


## Instruments a machine of the colony is set to make, or that lie in storage in the number orbit asks for.
static func makeable() -> Array:
	var made := {}
	for b in World.of_class("machine"):
		for i in Defs.recipes.get(b.recipe, {}).get("out", {}):
			made[i] = true
	return Instruments.ids().filter(func(i: String) -> bool: return made.has(i) or World.stock(i) >= int(Instruments.TABLE[i]["ask"]))



## The small cabin is full: thanks, good mood and sometimes parts. The next request comes after a pause.
func done() -> void:
	sent += 1
	var things := Words.many(item)
	var finds := Sim.sys("finds")
	if finds != null:
		finds.add_mood("Orbit has our %s" % things, MOOD, 1.0)
	var events := Sim.sys("events")
	if events != null:
		events.log("A small cabin took %s up." % things, "tower")
		var line: Array = Instruments.TABLE[item]["thanks"] if not thanked.has(item) else Instruments.THANKS[sent % Instruments.THANKS.size()]
		events.say_radio(line[0], String(line[1]).format({"things": things}))
		if sent % PARTS_EVERY == 0:
			events.drops.send(Instruments.PARTS[int(Instruments.TABLE[item]["family"])])
	thanked[item] = true
	item = ""
	n = 0
	next = Sim.time + PAUSE


func save() -> Dictionary:
	return {"item": item, "n": n, "since": since, "next": next, "sent": sent, "count": _count, "asked": asked.duplicate(), "thanked": thanked.keys()}


func restore(d: Dictionary) -> void:
	clear()
	item = d.get("item", "")
	if not Instruments.has(item):
		item = ""
	n = int(d.get("n", 0))
	since = float(d.get("since", 0.0))
	next = float(d.get("next", 0.0))
	sent = int(d.get("sent", 0))
	_count = int(d.get("count", 0))
	for k in d.get("asked", {}):
		asked[k] = int(d["asked"][k])
	for k in d.get("thanked", []):
		thanked[k] = true
