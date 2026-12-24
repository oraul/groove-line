extends RefCounted
## How far the crew carries goods for machines by hand. Belts take over from there: once they are unlocked, a machine,
## a miner or a generator is only fed from and emptied into stores within CELLS, and the larger machines (from tier
## TRICKLE_TIER on) get one trip at a time. Building sites, the elevator and all that people eat and drink are
## carried any distance.

const CELLS := 12.0
const ANYWHERE := 1e9
const TRICKLE_TIER := 3
const CLASSES := ["machine", "miner", "generator"]
const PEOPLE := ["drinking_water", "meal", "ration"]

## Not held on to: the work holds on to this.
var work: RefCounted:
	get: return _work.get_ref()
var _work: WeakRef
var _vital: Dictionary = {}
var _vital_for: int = -1


func _init(w: RefCounted) -> void:
	_work = weakref(w)


static func belts_known() -> bool:
	for id in World.unlocked_buildings:
		if Defs.buildings.get(id, {}).get("class", "") == "belt":
			return true
	return false


## Food, water, and what they are made of.
func vital(item: String) -> bool:
	if _vital_for != Defs.recipes.size():
		_vital_for = Defs.recipes.size()
		_vital.clear()
		for id in Defs.recipes:
			var r: Dictionary = Defs.recipes[id]
			if r["out"].keys().any(func(k: String) -> bool: return PEOPLE.has(k)):
				for k in r["in"]:
					_vital[k] = true
	return PEOPLE.has(item) or _vital.has(item)


func _makes_vital(b: Building) -> bool:
	return keeps_alive(b.recipe)


func keeps_alive(recipe_id: String) -> bool:
	return Defs.recipes.get(recipe_id, {}).get("out", {}).keys().any(vital)


## How far away what a building needs may lie.
func to_feed(b: Building) -> float:
	return CELLS if CLASSES.has(b.cls()) and belts_known() and not _makes_vital(b) else ANYWHERE


## How far away `item` out of a building may be brought.
func to_empty(b: Building, item: String) -> float:
	return CELLS if CLASSES.has(b.cls()) and belts_known() and not vital(item) else ANYWHERE


static func gap(a: Building, b: Building) -> float:
	return a.centre().distance_to(b.centre())


## Large machines are fed by hand only a little at a time.
func trickle(b: Building) -> bool:
	return b.cls() == "machine" and String(b.def.get("unlock", "")).to_int() >= TRICKLE_TIER and not _makes_vital(b)


## A large machine that somebody is on the way to already.
func served(b: Building, book: Dictionary) -> bool:
	return trickle(b) and not book.get(b.id, {}).is_empty()


# ---------------------------------------------------------------- the card

func text(b: Building) -> String:
	if not b.built or not CLASSES.has(b.cls()):
		return ""
	if too_far(b):
		return "Too far to carry. Bring a belt."
	if b.cls() != "machine" or not belts_known() or not _has_open_input(b):
		return ""
	return "Fed by hand, one trip at a time. A belt is faster." if trickle(b) else "Fed by hand."


func _has_open_input(b: Building) -> bool:
	if not Defs.recipes.get(b.recipe, {}).get("in", {}).keys().any(work.solid):
		return false
	var list: Array = b.def.get("ports", [])
	var open := false
	for i in list.size():
		open = open or (list[i]["io"] == "in" and list[i]["kind"] == "belt" and not work._belted(b, i))
	return open


## Something it waits for, or what it has made, is in the colony's reach but not in that of the crew's hands.
func too_far(b: Building) -> bool:
	var most := to_feed(b)
	if most < ANYWHERE and work.hand_fed(b):
		var need: Dictionary = work.demand(b)
		for item in need:
			if int(b.inbuf.get(item, 0)) < work._low(b, item) and World.stock(item) > 0 and not _store_near(b, func(s: Building) -> bool: return int(s.inv.get(item, 0)) > 0):
				return true
	if not work.hand_emptied(b):
		return false
	for item in b.outbuf:
		if to_empty(b, item) < ANYWHERE and work.solid(item) and int(b.outbuf[item]) >= work.CARRY and World.stock(item) < work.share(item) \
				and work._drop_off(item, b.centre(), null, 1, CELLS) == null and work._drop_off(item, b.centre()) != null:
			return true
	return false


func _store_near(b: Building, fits: Callable) -> bool:
	for id in work.stores:
		var s: Building = work.stores[id]
		if gap(s, b) <= CELLS and fits.call(s):
			return true
	return false
