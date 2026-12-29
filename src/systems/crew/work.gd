extends RefCounted
## Finds work for idle astronauts and carries it out.
##
## A job is {kind, steps}. Each step is a dictionary with "do":
##   take {b, items}      pick items up from a building
##   give {b, items}      hand items over; on a blueprint that is then complete, also assemble it
##   work {b}             assemble a blueprint
##   dismantle {b}        take a marked building apart
##   consume {b, item}    go in and eat or drink from a canteen, the hub or a storage, or what a machine has ready
##   sleep {b}            go in and use a bed
##   camp {node}, nap {t} walk to a spot by the hub, and rest on the floor right here
##   rest {b}             lie down in a bed or medical bay until well
##   treat {who}          look after someone who is lying down
##   aid {who}            give food and water to a collapsed astronaut
##   lift {who}, admit {b, who}   carry a collapsed astronaut to a medical bay
##   equip {b, slot, item}  put on a piece of gear from a store, or hand one back (item ""), see gear.gd
##   goto {node}, wait {t}        a player's order
##   band {what, b or node}       something the band system asked for with claim(); see systems/band.gd
## Steps for people's own needs happen inside buildings that have a door, see indoors.gd.
## What a job will still take or bring is worked out from the steps left, so nothing has to be
## released when a job is dropped.

const Nav := preload("res://src/systems/crew/nav.gd")
const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Mood := preload("res://src/systems/crew/mood.gd")
const Roles := preload("res://src/systems/crew/roles.gd")
const Reach := preload("res://src/systems/crew/reach.gd")

const CARRY := 4
const SHORT_LOAD := 15.0
const WATER := "drinking_water"
const FOODS := ["meal", "ration"]
## Outputs smaller than a full load are fetched after this many seconds.
const PATIENCE := 8.0
## Nobody carries more of an item to storage than this, or a forgotten dig site would fill every store with
## ore and keep the crew busy for ever. It is a working reserve, not a hoard: a goal or a site that asks for more
## gets more, up to ASKED_MOST, and so does a store whose owner chose the item. Belts have no such limit. With
## little storage it is less, see share().
const ENOUGH_RAW := 40
const ENOUGH := 60
const ASKED_MOST := 200
const ENOUGH_INSTRUMENTS := 8
const ENOUGH_SETS := 4
## Instruments and sets stored beyond what is ordered.
const SPARE_ORDERED := 2
## Each kind of goods may take up one part in this many of the storage the crew fills, one in as many as there are
## kinds when there are more, and never less than SHARE_LEAST.
const SHARE_PARTS := 4
const SHARE_LEAST := 12
## Ticks after which "nobody has room for this" is old news.
const NEWS := 100
## Seconds someone waits with goods that fit nowhere before laying them down.
const HOLD := 5.0
const SPARE_FROM := 20
const SPARE_TO := 100
## Ticks before trying again to reach something that could not be reached.
const AVOID_TICKS := 200
const SITES_PER_PASS := 40
const HAULS_PER_PASS := 30
const HAULS_AT_LEAST := 4
## With this much of a product in storage, the machine that makes it can wait until the others are served.
const PLENTY := 60
## Ticks between looks at what is short.
const RANK_EVERY := 10
const MAX_BUILDERS := 4
## Cells a second on a real way, for guessing how thirsty a long one makes, and the water that should be left.
const TRAVEL := 1.6
const RESERVE := 0.12
## Days of water and food for everyone that a milestone leaves alone.
const KEEP_DAYS := 2.0
## With this much water there is no point in drinking first.
const QUENCHED := 0.9
const ORDER_STAY := 30.0
## Ticks between looks at whether water or food is short.
const NEEDS_EVERY := 10
## Cells further someone walks to a bed to keep away from a rival.
const RIVAL_WALK := 10.0
const SLEEP_TIME := 20.0
## Those who are in the canteen for one thing also take the other when it is this low, and save themselves a way.
const TOP_UP := 0.6
## Without a bed they hold out this many days and are not fully rested afterwards.
const FLOOR_AFTER := 1.5
const FLOOR_LEFT := 0.3
const TREAT_TIME := 5.0
## Levels of a skill gained by a beginner, per second of building, item delivered and person helped.
const BUILD_PRACTICE := 0.05
const HAUL_PRACTICE := 0.008
const CARE_PRACTICE := 0.4
## Classes that never need anything carried to or from them.
const PASSIVE := ["storage", "hub", "pile", "belt", "splitter", "merger", "smart_splitter", "belt_bridge", "underground", "belt_lift",
	"pipe", "valve", "tank", "foundation", "platform", "stairs", "walkway", "deco", "cable", "pole", "switch", "battery",
	"habitat", "landing_pad", "dish", "radar", "track", "station", "music_spot"]
const UNCOUNTED := ["ore", "water", "coal", "limestone", "concrete", "plastic", "wire", "cable", "wood", "quartz",
	"sulfur", "bauxite", "brass", "tubing", "fuel", "steel", "crops"]

var crew: Node
var walker: RefCounted
var reach: Reach
## Building id -> Building. Kept up to date from World's signals.
var sites: Dictionary = {}
var marked: Dictionary = {}
var active: Dictionary = {}
var stores: Dictionary = {}
## Those among the stores that are to be emptied: loose goods on the ground, and what the player wants cleared.
var clearing: Dictionary = {}
## Stores that hold goods the player's choice of items leaves out.
var stray: Dictionary = {}
var canteens: Dictionary = {}
var medbays: Dictionary = {}
var bed_homes: Dictionary = {}
var _ready_to_index: bool = false
## Building id -> tick when a site without parts is looked at again.
var _site_wait: Dictionary = {}
## Building id -> tick when a small output first appeared.
var _output_since: Dictionary = {}
## Building id -> seconds of dismantling done.
var _taken_apart: Dictionary = {}
## Active buildings by how pressing their carrying is, see _rank(), and where each round goes on.
var _ranks: Array = [[], [], [], []]
var _haul_at: Array = [0, 0, 0, 0]
## Which of "water" and "food" is short, and the tick when that was looked up.
var _scarce: Array = []
var _needs_seen: int = -NEEDS_EVERY
var _ranked: int = -RANK_EVERY
## Items a site, the elevator or the hub is waiting for and storage does not have enough of.
var _missed: Dictionary = {}
## Stores the crew brings nothing to, or food and water at most, see World.brings_to().
var _shut: Dictionary = {}
## Machines and miners that make water or food, or hold some.
var _makers: Dictionary = {}
## Building sites somebody found no way to, until somebody gets there: nothing is kept back for these.
var _cut_off: Dictionary = {}
## Room in the stores the crew fills: in those that take anything, and item -> in those meant for it.
var _room: int = 0
var _room_own: Dictionary = {}
var _kinds: int = 0
## Item -> the most that a milestone, the elevator or the sites ask for, and what all the sites lack together.
var _asked: Dictionary = {}
var _sites_ask: Dictionary = {}
## Water, meals and what they are made of while they run short.
var _short_of: Dictionary = {}
## Item -> tick when the crew last left it: as much is stored as it may be, or nothing has room for it.
var _plenty: Dictionary = {}
var _homeless: Dictionary = {}
var _raw: Dictionary = {}
var _raw_for: int = 0
var _sets: Dictionary = {}
var _sets_for: int = 0
## Astronaut -> tick since when they hold goods that fit nowhere.
var _holding: Dictionary = {}
# Totals of what current jobs will still do, refreshed before planning.
var _out: Dictionary = {}
var _in: Dictionary = {}
var _hands: Dictionary = {}


func _init(owner: Node, walk: RefCounted) -> void:
	crew = owner
	walker = walk
	reach = Reach.new(self)


func clear() -> void:
	for d in [sites, marked, active, stores, clearing, stray, canteens, medbays, bed_homes, _site_wait, _output_since, _taken_apart, _out, _in, _hands,
			_shut, _makers, _cut_off, _room_own, _asked, _sites_ask, _plenty, _homeless, _raw, _holding]:
		d.clear()
	_ready_to_index = false
	_ranks = [[], [], [], []]
	_haul_at = [0, 0, 0, 0]
	_ranked = -RANK_EVERY
	_needs_seen = -NEEDS_EVERY
	_missed.clear()


# ---------------------------------------------------------------- keeping track of buildings

func index(b: Building) -> void:
	forget(b)
	if not b.built:
		sites[b.id] = b
		return
	if b.remove_marked:
		marked[b.id] = b
	var c := b.cls()
	if World.STORAGE_CLASSES.has(c):
		stores[b.id] = b
		if c == "pile" or b.data.get("clearing", false):
			clearing[b.id] = b
		elif not World.strays(b).is_empty():
			stray[b.id] = b
		_ranked = -RANK_EVERY
	if c == "canteen":
		canteens[b.id] = b
	elif c == "medbay":
		medbays[b.id] = b
	if c == "habitat" or c == "hub":
		bed_homes[b.id] = b
	if not PASSIVE.has(c) or not b.wants.is_empty():
		active[b.id] = b
	if _makes_needs(b):
		_makers[b.id] = b


static func _makes_needs(b: Building) -> bool:
	return b.cls() in ["machine", "miner"] and (World.NEEDS.any(func(k: String) -> bool: return b.outbuf.has(k)) \
			or Defs.recipes.get(b.recipe, {}).get("out", {}).keys().any(func(k: String) -> bool: return World.NEEDS.has(k)))


func forget(b: Building) -> void:
	if b.built:
		_cut_off.erase(b.id)
	for d in [sites, marked, active, stores, clearing, stray, canteens, medbays, bed_homes, _makers]:
		d.erase(b.id)


func index_all() -> void:
	if _ready_to_index:
		return
	_ready_to_index = true
	for id in World.buildings:
		index(World.buildings[id])


static func here(b: Building) -> bool:
	return b != null and World.buildings.get(b.id) == b


# ---------------------------------------------------------------- what is promised to whom

func _count_promises() -> void:
	_out.clear(); _in.clear(); _hands.clear()
	for a in crew.astronauts:
		for s in a.job.get("steps", []):
			var b: Building = s.get("b")
			if b == null:
				continue
			match s["do"]:
				"take": _add(_out, b, s["items"])
				"consume", "equip": _add(_out, b, {s["item"]: 1})
				"give":
					_add(_in, b, s["items"])
					if not b.built:
						_hands[b.id] = int(_hands.get(b.id, 0)) + 1
				"work", "dismantle": _hands[b.id] = int(_hands.get(b.id, 0)) + 1


func _add(book: Dictionary, b: Building, items: Dictionary) -> void:
	if not book.has(b.id):
		book[b.id] = {}
	var page: Dictionary = book[b.id]
	for k in items:
		page[k] = int(page.get(k, 0)) + int(items[k])


func _promised(book: Dictionary, b: Building, item: String) -> int:
	return int(book.get(b.id, {}).get(item, 0))


## `ordered`: a building site, the hub or the tower waits for it, which may have it from any store. Else a store for belts
## only keeps its goods, but never water and food: nobody goes thirsty beside a full store.
func available(b: Building, item: String, ordered: bool = false) -> int:
	if not ordered and not World.hauled(b, item):
		return 0
	return int((b.outbuf if b.outbuf.has(item) else b.inv).get(item, 0)) - _promised(_out, b, item)


## Those that are served from any store and get their last parts in a load of any size.
static func _orders(b: Building) -> bool:
	return not b.built or b.cls() in ["hub", "elevator"]


## The nearest machine or miner, emptied by hand, that has at least so much of `item` ready, or null.
func _fresh_from(item: String, to: Building, least: int = 1) -> Building:
	var best: Building = null
	var best_d := 1e12
	for id in active:
		var b: Building = active[id]
		if b.outbuf.has(item) and not b.remove_marked and available(b, item) >= least and Reach.gap(b, to) < best_d and hand_emptied(b):
			best = b
			best_d = Reach.gap(b, to)
	return best


## Nearest storage with something of `item` that nobody else is coming for. One that cannot fill two hands
## counts as SHORT_LOAD cells further away. `within`: none further away than this from the middle of `user`, the
## building it is for.
func _source(item: String, from: Vector2i, a: Astronaut = null, places: Dictionary = stores, within: float = Reach.ANYWHERE, user: Building = null) -> Building:
	var ordered := user != null and _orders(user)
	var best: Building = null
	var best_d := 1e12
	for id in places:
		var b: Building = places[id]
		var n := available(b, item, ordered)
		if b.remove_marked or n <= 0 or (a != null and _avoided(a, b)):
			continue
		if user != null and Reach.gap(b, user) > within:
			continue
		var d := Vector2(b.cell - from).length()
		if n < CARRY:
			d += SHORT_LOAD
		if d < best_d:
			best = b; best_d = d
	return best


## The nearest storage the crew brings `item` to (World.brings_to), one with room for all `n` before one with less, or
## null. Gear goes to a gear locker first.
func _drop_off(item: String, from: Vector2, a: Astronaut = null, n: int = 1, within: float = Reach.ANYWHERE) -> Building:
	var best: Building = null
	var best_d := 1e12
	for id in stores:
		var b: Building = stores[id]
		if (a != null and _avoided(a, b)) or (_shut.has(id) and not (World.NEEDS.has(item) and World.brings_to(b, item))):
			continue
		var room := room_for(b, item)
		if room <= 0 or b.centre().distance_to(from) > within:
			continue
		var d := b.centre().distance_squared_to(from) + (1e9 if room < n else 0.0)
		if crew.gear.is_gear(item) and not crew.gear.is_locker(b):
			d += 1e8
		if d < best_d:
			best = b; best_d = d
	return best


## The store the crew would bring an item to from a place, or null.
func store_for(item: String, from: Vector2) -> Building:
	if _ranked < 0:
		_rank()
	return _drop_off(item, from)


## Room for an item in a storage, less what is already on its way there.
func room_for(b: Building, item: String) -> int:
	var n: int = World.room_in(b, item)
	var coming: Dictionary = _in.get(b.id, {})
	if n <= 0 or coming.is_empty():
		return n
	var params: Dictionary = b.def["params"]
	if params.has("kinds") and not b.inv.has(item) and not coming.has(item):
		var kinds := b.inv.size()
		for k in coming:
			if not b.inv.has(k):
				kinds += 1
		if kinds >= int(params["kinds"]):
			return 0
	for k in coming:
		if k == item or not params.get("each", false):
			n -= int(coming[k])
	return maxi(0, n)


## How much of an item the crew piles up in storage by hand: what is meant for it alone, else a fair part of the
## room there is, and always enough for what the goals and sites ask.
func share(item: String) -> int:
	if _ranked < 0:
		_rank()
	var asked := int(_asked.get(item, 0))
	var most := ENOUGH
	if _is_raw(item):
		most = ENOUGH_RAW
	elif _is_instrument(item):
		most = maxi(ENOUGH_INSTRUMENTS, asked + SPARE_ORDERED)
	elif _is_set(item):
		most = maxi(ENOUGH_SETS, asked + SPARE_ORDERED)
	elif crew.gear.is_gear(item):
		return crew.gear.enough(item)
	var part := maxi(_room / maxi(SHARE_PARTS, _kinds), SHARE_LEAST)
	return maxi(maxi(mini(part, most), mini(asked, ASKED_MOST)), int(_room_own.get(item, 0)))


static func _is_instrument(item: String) -> bool:
	return Art.is_instrument(item)


## Whether an item is packed from instruments, or from such sets.
func _is_set(item: String, deep: int = 0) -> bool:
	if _sets_for != Defs.recipes.size():
		_sets_for = Defs.recipes.size()
		_sets.clear()
	if not _sets.has(item):
		var found := false
		for id in Defs.recipes:
			if Defs.recipes[id]["out"].has(item):
				for k in Defs.recipes[id]["in"]:
					found = found or _is_instrument(k) or (deep < 3 and _is_set(k, deep + 1))
		_sets[item] = found
	return _sets[item]


func _is_raw(item: String) -> bool:
	if _raw_for != Defs.buildings.size():
		_raw_for = Defs.buildings.size()
		_raw.clear()
		for id in Defs.buildings:
			for k in Defs.buildings[id].get("needs_deposit", []):
				_raw[k] = true
	return _raw.has(item)


## Items the crew brings no more of at present, because enough of them is stored.
func plenty() -> Array:
	return _plenty.keys().filter(func(k: String) -> bool: return World.tick - int(_plenty[k]) < NEWS)


## Items that wait because no storage has room for them.
func homeless() -> Array:
	return _homeless.keys().filter(func(k: String) -> bool: return World.tick - int(_homeless[k]) < NEWS)


func _avoided(a: Astronaut, b: Building) -> bool:
	return int(a.avoid.get(b.id, 0)) > World.tick


# ---------------------------------------------------------------- handing out jobs

static func is_free(a: Astronaut) -> bool:
	return a.able() and a.job.is_empty() and a.landing <= 0.0 and a.carried_by == null


func assign() -> void:
	index_all()
	var free: Array = []
	for a in crew.astronauts:
		if is_free(a):
			free.append(a)
	if free.is_empty():
		return
	_count_promises()
	_assign_rescues(free)
	for a in free.duplicate():
		if personal(a):
			free.erase(a)
	_assign_care(free)
	crew.gear.assign(free)
	if free.is_empty():
		return
	if (World.tick & 1) == 0:
		_assign_needs(free)
		_assign_sites(free)
	if not free.is_empty() and not marked.is_empty():
		_assign_dismantling(free)
	if not free.is_empty() and World.tick % 3 == 0:
		_assign_hauls(free)


func _start(a: Astronaut, kind: String, steps: Array) -> void:
	walker.stop(a)
	a.no_path = false
	a.job = {"kind": kind, "steps": steps}
	for s in steps:
		var b: Building = s.get("b")
		if b == null:
			continue
		match s["do"]:
			"take": _add(_out, b, s["items"])
			"give": _add(_in, b, s["items"])
			"consume", "equip": _add(_out, b, {s["item"]: 1})
		if not b.built or s["do"] == "dismantle":
			_hands[b.id] = int(_hands.get(b.id, 0)) + 1


## Another system gives someone a job, if they are free just now. drop() releases them again.
func claim(a: Astronaut, kind: String, steps: Array) -> bool:
	if not is_free(a):
		return false
	_start(a, kind, steps)
	return true


## Whether what they drank last lasts for a way through all of `places` and home again. If not, they drink next.
func _has_water_for(a: Astronaut, places: Array) -> bool:
	if a.water >= QUENCHED:
		return true
	var at := a.pos
	var way := 0.0
	for p in places:
		way += p.centre().distance_to(at)
		at = p.centre()
	way += at.distance_to(Vector2(World.start_cell))
	if a.water - way / TRAVEL / Sim.DAY * a.mod("water") >= RESERVE:
		return true
	a.drink_first = true
	return false


## The free astronaut closest to a building who can take on something involving all of `places`. `kind` of work,
## "build" or "haul": it seems nearer to those whose role it is, see roles.gd.
func _nearest(free: Array, to: Building, places: Array, kind: String) -> Astronaut:
	var best: Astronaut = null
	var best_d := 1e12
	for a in free:
		# Whoever still holds something puts that down first, see personal().
		var ok: bool = a.carry.is_empty()
		for p in places:
			if _avoided(a, p):
				ok = false
				break
		if ok:
			var w := Roles.haul_weight(a, to.centre()) if kind == "haul" else Roles.weight(a, kind)
			var d: float = (a.pos - to.centre()).length_squared() * w * w
			if d < best_d and _has_water_for(a, places):
				best = a; best_d = d
	return best


## Eating, drinking, putting away what is in hand, sleeping. Returns true when a job was started.
func personal(a: Astronaut) -> bool:
	if a.need_retry <= 0.0:
		var first := "water" if a.water <= a.food else "food"
		for need in [first, "food" if first == "water" else "water"]:
			var low: bool = (a.water if need == "water" else a.food) < crew.SEEK or (need == "water" and a.drink_first)
			if low and _start_consuming(a, need):
				a.drink_first = false
				return true
		a.drink_first = false
		if minf(a.water, a.food) < crew.SEEK:
			a.need_retry = 2.0
	if not a.carry.is_empty():
		var steps: Array = []
		for item in a.carry:
			var s := _drop_off(item, a.pos, a, int(a.carry[item]))
			if s != null:
				steps.append({"do": "give", "b": s, "items": {item: a.carry[item]}})
			else:
				_homeless[item] = World.tick
		if not steps.is_empty():
			_holding.erase(a)
			_start(a, "stow", steps)
			return true
		if not _holding.has(a):
			_holding[a] = World.tick
		elif (World.tick - int(_holding[a])) * Sim.TICK >= HOLD:
			# Nobody can work with full hands.
			_holding.erase(a)
			for item in a.carry:
				World.drop_loose(item, int(a.carry[item]), a.cell())
			a.carry = {}
	else:
		_holding.erase(a)
	if crew.Health.needs_rest(a):
		var bed := _sick_bed(a)
		_start(a, "rest", [{"do": "rest", "b": bed} if bed != null else {"do": "nap", "t": SLEEP_TIME, "ill": true}])
		return true
	if a.has_bed and a.awake >= Sim.DAY:
		var home := _bed_near(a)
		if home != null:
			_start(a, "sleep", [{"do": "sleep", "b": home}])
			return true
	if a.awake >= FLOOR_AFTER * Sim.DAY:
		var steps: Array = [{"do": "nap", "t": _sleep_time(a)}]
		var spot: int = crew.indoors.camp(a)
		if spot >= 0:
			steps[0]["by_hub"] = true
			steps.push_front({"do": "camp", "node": spot})
		_start(a, "sleep", steps)
		return true
	return false


static func _sleep_time(a: Astronaut) -> float:
	return SLEEP_TIME * a.mod("sleep") * Mood.break_length(a)


## Where someone unwell lies down: a medical bay with room, else a bed.
func _sick_bed(a: Astronaut) -> Building:
	var best: Building = null
	var best_d := 1e12
	for id in medbays:
		var b: Building = medbays[id]
		var d := (b.centre() - a.pos).length_squared()
		if d < best_d and not b.remove_marked and not _avoided(a, b) and patients_in(b) < int(b.def["params"].get("beds", 1)):
			best = b; best_d = d
	return best if best != null or not a.has_bed else _bed_near(a)


func patients_in(b: Building) -> int:
	var n := 0
	for a in crew.astronauts:
		for s in a.job.get("steps", []):
			if s["do"] == "rest" and s["b"] == b:
				n += 1
	return n


## Sends someone to look after those lying down with something serious. Good hands come from further away.
func _assign_care(free: Array) -> void:
	for v in crew.astronauts:
		if free.is_empty():
			return
		if v.job.get("kind", "") != "rest" or v.care_left > 0.0 or not crew.Health.needs_rest(v) \
				or crew.health.place_of(v) == "" or _being_helped(v):
			continue
		var helper: Astronaut = null
		var best := 1e12
		for a in free:
			var d: float = (a.pos - v.pos).length() / pow(crew.care_speed(a), 2.0) * (0.5 if crew.bonds.are_friends(a, v) else 1.0) * Roles.weight(a, "care")
			if d < best and int(a.avoid.get(v.name, 0)) <= World.tick:
				helper = a; best = d
		if helper != null:
			_start(helper, "treat", [{"do": "treat", "who": v}])
			free.erase(helper)


func _start_consuming(a: Astronaut, need: String) -> bool:
	var kinds: Array = [WATER] if need == "water" else FOODS
	for places in tables():
		for item in kinds:
			var b := _source(item, a.cell(), a, places)
			if b != null:
				_start(a, "drink" if need == "water" else "eat", [{"do": "consume", "b": b, "item": item}])
				return true
	return false


## Where people get water and food, the first of these that has any: canteens, then stores, then straight from what
## makes it.
func tables() -> Array:
	return [canteens, stores, _makers]


## How much of an item people can get at. What is being taken down does not count, nor what none of them finds a way to.
## `stored`: only what lies in canteens and stores.
func in_reach(item: String, stored: bool = false) -> int:
	var n := 0
	for places in tables().slice(0, 2 if stored else 3):
		for id in places:
			var b: Building = places[id]
			if not b.remove_marked and World.hauled(b, item):
				var here := int((b.outbuf if b.outbuf.has(item) else b.inv).get(item, 0))
				if here > 0 and not _lost(b):
					n += here
	return n


## Whether everyone who is on their feet has found no way to a building.
func _lost(b: Building) -> bool:
	var tried := false
	for a in crew.astronauts:
		if a.able():
			if not _avoided(a, b):
				return false
			tried = true
	return tried


func _bed_near(a: Astronaut) -> Building:
	return crew.indoors.bed_for(a)


func _rival_lives_in(a: Astronaut, b: Building) -> bool:
	for o in crew.astronauts:
		if o != a and o.alive and o.home == b.id and crew.bonds.are_rivals(a, o):
			return true
	return false


func _assign_rescues(free: Array) -> void:
	for v in crew.astronauts:
		if free.is_empty():
			return
		if not v.alive or v.state != "collapsed" or v.carried_by != null or v.moving() or _being_helped(v):
			continue
		var helper: Astronaut = null
		var best_d := 1e12
		for a in free:
			var d: float = (a.pos - v.pos).length_squared()
			# A friend comes from twice as far.
			if crew.bonds.are_friends(a, v):
				d *= 0.25
			# Hands must have room for the supplies; others put their load away first.
			if d < best_d and a.carried_count() <= maxi(0, a.hands(CARRY) - 2) and int(a.avoid.get(v.name, 0)) <= World.tick:
				helper = a; best_d = d
		if helper == null:
			continue
		var steps: Array = []
		if World.flags.get("rescue", false) and not medbays.is_empty():
			var bay: Building = null
			var bay_d := 1e12
			for id in medbays:
				var d: float = (medbays[id].centre() - v.pos).length_squared()
				if d < bay_d and not _avoided(helper, medbays[id]):
					bay = medbays[id]; bay_d = d
			if bay != null:
				steps = [{"do": "lift", "who": v}, {"do": "admit", "b": bay, "who": v}]
		if steps.is_empty():
			steps = _supply_run(helper, v)
		if not steps.is_empty():
			_start(helper, "rescue", steps)
			free.erase(helper)


func _being_helped(v: Astronaut) -> bool:
	for a in crew.astronauts:
		for s in a.job.get("steps", []):
			if s.get("who") == v:
				return true
	return false


## Steps to bring one water and one food. Only what the victim has run out of is essential.
func _supply_run(a: Astronaut, v: Astronaut) -> Array:
	var steps: Array = []
	for need in ["water", "food"]:
		var kinds: Array = [WATER] if need == "water" else FOODS
		var found: Building = null
		var what := ""
		for item in kinds:
			if int(a.carry.get(item, 0)) > 0:
				what = item
				break
		if what == "":
			for places in tables():
				for item in kinds:
					if found == null:
						found = _source(item, a.cell(), a, places)
						if found != null:
							what = item
		if what == "":
			if (v.water if need == "water" else v.food) <= 0.0:
				return []
		elif found != null:
			if not steps.is_empty() and steps[0]["b"] == found:
				steps[0]["items"][what] = 1
			else:
				steps.append({"do": "take", "b": found, "items": {what: 1}})
	steps.append({"do": "aid", "who": v})
	return steps


# ---------------------------------------------------------------- building

func _assign_sites(free: Array) -> void:
	var seen := 0
	var complete: Array = []
	for id in sites:
		if free.is_empty() or seen >= SITES_PER_PASS:
			break
		if int(_site_wait.get(id, 0)) > World.tick:
			continue
		seen += 1
		var b: Building = sites[id]
		if _nearest(free, b, [b], "build") == null:
			# Nobody can get there for the moment; do not let it hold up the others.
			_site_wait[id] = World.tick + 20
		elif b.wants.is_empty():
			complete.append(b)
		elif _supply_site(b, free) == 0:
			# Nothing in storage for it now; look again in two seconds or so.
			_site_wait[id] = World.tick + 15 + id % 10
	# Sites that have all their parts: everyone takes the closest, and rather one nobody works on yet. Builders
	# choose first.
	var order := free.duplicate()
	if not complete.is_empty():
		order = free.filter(func(a: Astronaut) -> bool: return a.role == "builder") + free.filter(func(a: Astronaut) -> bool: return a.role != "builder")
	for a in order:
		var best: Building = null
		var best_d := 1e12
		for b in complete:
			var hands := int(_hands.get(b.id, 0))
			var crowd := clampi(ceili(float(b.def.get("build_time", 3.0)) / 1.5), 1, MAX_BUILDERS)
			if hands >= crowd or _avoided(a, b) or not _has_water_for(a, [b]):
				continue
			var d: float = (a.pos - b.centre()).length() + 6.0 * hands
			if d < best_d:
				best = b; best_d = d
		if best != null:
			_start(a, "build", [{"do": "work", "b": best}])
			free.erase(a)


## Sends someone with parts. Returns 0 when storage has none of what is missing, 1 otherwise.
func _supply_site(b: Building, free: Array) -> int:
	var src: Building = null
	var missing := {}
	for item in b.wants:
		var need := int(b.wants[item]) - _promised(_in, b, item)
		if need > 0:
			missing[item] = need
			if src == null:
				src = _source(item, b.cell, null, stores, Reach.ANYWHERE, b)
	if missing.is_empty():
		return 1
	# With nothing in storage it goes straight from where it is made to the site.
	for item in missing:
		if src == null and solid(item):
			src = _fresh_from(item, b)
	if src == null:
		return 0
	var a := _nearest(free, src, [src, b], "build")
	if a == null:
		return 1
	var items := {}
	var load := 0
	for item in missing:
		var n := mini(mini(missing[item], available(src, item, true)), a.hands(CARRY) - load)
		if n > 0:
			items[item] = n
			load += n
	var stops: Array = [{"do": "give", "b": b, "items": items}]
	var total: Dictionary = items.duplicate()
	if load < a.hands(CARRY):
		_add_stops(stops, total, src, b, a, load)
	stops.push_front({"do": "take", "b": src, "items": total})
	_start(a, "build", stops)
	free.erase(a)
	return 1


## Fills spare hands with parts for other sites close by, so a line of belts is built in one trip.
func _add_stops(stops: Array, total: Dictionary, src: Building, first: Building, a: Astronaut, load: int) -> void:
	var looked := 0
	var last := first
	var hands := a.hands(CARRY)
	for id in sites:
		var b: Building = sites[id]
		if b == first or b.wants.is_empty() or _avoided(a, b):
			continue
		if (b.centre() - last.centre()).length_squared() > 36.0:
			continue
		looked += 1
		if looked > 30:
			return
		var items := {}
		for item in b.wants:
			var n := mini(int(b.wants[item]) - _promised(_in, b, item), available(src, item, true) - int(total.get(item, 0)))
			n = mini(n, hands - load)
			if n > 0:
				items[item] = n
				load += n
				total[item] = int(total.get(item, 0)) + n
		if not items.is_empty():
			stops.append({"do": "give", "b": b, "items": items})
			last = b
		if load >= hands:
			return


func _assign_dismantling(free: Array) -> void:
	for id in marked.keys():
		if free.is_empty():
			return
		var b: Building = marked[id]
		if not b.remove_marked:
			marked.erase(id)
			_taken_apart.erase(id)
			continue
		var check: Dictionary = World.can_remove(b)
		if not check["ok"]:
			if not _top_goes_first(b):
				_refuse(b, check["reason"])
			continue
		if int(_hands.get(id, 0)) > 0:
			continue
		var a := _nearest(free, b, [b], "build")
		if a != null:
			_start(a, "dismantle", [{"do": "dismantle", "b": b}])
			free.erase(a)


## A floor and what stands on it may be marked together: the floor waits its turn.
func _top_goes_first(b: Building) -> bool:
	for c in b.cells():
		var top: Building = World.object_at(c, b.level)
		if top != null and not top.remove_marked:
			return false
	return true


func _refuse(b: Building, reason: String) -> void:
	b.remove_marked = false
	marked.erase(b.id)
	_taken_apart.erase(b.id)
	World.say("crew", reason, b.cell)
	World.building_changed.emit(b)


# ---------------------------------------------------------------- hauling

static func _belted(b: Building, i: int) -> bool:
	var belts := Sim.sys("belts")
	return belts != null and belts.has_method("port_connected") and belts.port_connected(b, i)


## No belt takes this building's outputs away.
static func hand_emptied(b: Building) -> bool:
	var list: Array = b.def.get("ports", [])
	for i in list.size():
		if list[i]["io"] == "out" and list[i]["kind"] == "belt" and _belted(b, i):
			return false
	return true


## At least one input is not fed by a belt.
static func hand_fed(b: Building) -> bool:
	var list: Array = b.def.get("ports", [])
	var any := false
	for i in list.size():
		if list[i]["io"] == "in" and list[i]["kind"] == "belt":
			any = true
			if not _belted(b, i):
				return true
	return not any


static func solid(item: String) -> bool:
	return not Defs.items.get(item, {}).get("fluid", false)


## What a building waits for by hand. What orbit asks for goes up even while the player holds the parts of the tower back.
static func _awaited(b: Building) -> Dictionary:
	if not b.data.get("hold", false):
		return b.wants.duplicate()
	var small: String = b.data.get("orbit", "")
	return {small: int(b.wants[small])} if b.wants.has(small) else {}


## What a building could use soon: {item: n}, leaving out what is already on the way.
func demand(b: Building) -> Dictionary:
	var out := {}
	if not b.built or b.remove_marked:
		return out
	out = _awaited(b)
	if b.recipe != "" and Defs.recipes.has(b.recipe):
		var need: Dictionary = Defs.recipes[b.recipe]["in"]
		for k in need:
			if spared(b, k):
				continue
			var room := maxi(int(need[k]) * 3, int(b.def.get("capacity", 0)))
			out[k] = clampi(int(need[k]) * 3, mini(CARRY * 2, room), room) - int(b.inbuf.get(k, 0))
	var params: Dictionary = b.def.get("params", {})
	for k in params.get("fuel", {}):
		if not out.has(k):
			out[k] = CARRY - int(b.inbuf.get(k, 0)) - int(b.inv.get(k, 0))
	if params.get("stores", false):
		var list: Array = params.get("accept", [])
		var each := int(b.def.get("capacity", 0)) / maxi(1, list.size())
		each = mini(each, 4 + 2 * crew.living())
		for k in list:
			if Defs.items.has(k):
				out[k] = each - int(b.inv.get(k, 0))
	for k in out.keys():
		out[k] = int(out[k]) - _promised(_in, b, k)
		if int(out[k]) <= 0 or (b.cls() == "hub" and to_spare(k) < 0) or not solid(k) or not World.accepts(b, k):
			out.erase(k)
	return out


## How much of what is stored the crew would bring to the hub for a milestone. What building sites lack stays for them, and so
## do water and food for KEEP_DAYS days. Below 0 there is not even enough for that.
func to_spare(item: String) -> int:
	var n: int = World.stock(item) - int(_sites_ask.get(item, 0))
	if item == WATER or FOODS.has(item):
		n = mini(n, _larder(item))
	return n


## How much more water or food lies in canteens and stores than everyone needs for KEEP_DAYS days and the next newcomer asks for. Below 0 it
## runs short.
func _larder(item: String) -> int:
	var next: int = crew.living() + 1
	if item == WATER:
		return floori(in_reach(WATER, true) - maxf(crew.needs.drinks_a_day() * KEEP_DAYS, crew.WATER_EACH * next))
	var food: float = in_reach("meal", true) + in_reach("ration", true) * crew.RATION_FOOD
	return floori(food - maxf(crew.needs.meals_a_day() * KEEP_DAYS, crew.FOOD_EACH * next))


## The crew does not feed the last of an item to a machine whose product is already plentiful: with a pile of
## frames and no beams, the beams go to storage, where builders and milestones can have them.
func spared(b: Building, item: String) -> bool:
	if b.cls() != "machine" or not Defs.recipes.has(b.recipe):
		return false
	var least := 1 << 30
	for p in Defs.recipes[b.recipe]["out"]:
		var have := World.stock_free(p)
		if have < int(_asked.get(p, 0)):
			return false
		least = mini(least, have)
	# With little storage an item may never pile up beyond its share.
	return least >= SPARE_FROM and World.stock_free(item) < mini(mini(least, SPARE_TO), share(item) - CARRY)


## With less than this at hand a building is supplied at once; with more it waits until a full load fits.
static func _low(b: Building, item: String) -> int:
	if b.cls() in ["elevator", "hub"]:
		return 1 << 20
	if Defs.recipes.has(b.recipe):
		return int(Defs.recipes[b.recipe]["in"].get(item, 0)) + 1
	return CARRY - 1


## Water and food come before all building while less than a day of them is left: the machines that make them are
## emptied and get what they need.
func _assign_needs(free: Array) -> void:
	if absi(World.tick - _needs_seen) >= NEEDS_EVERY:
		_needs_seen = World.tick
		_scarce = ["water", "food"].filter(func(need: String) -> bool: return crew.needs.scarce(need, true) > 0)
	for need in _scarce:
		for id in active:
			if free.is_empty():
				return
			var b: Building = active[id]
			if b.cls() != "machine" or b.remove_marked:
				continue
			var out: Dictionary = Defs.recipes.get(b.recipe, {}).get("out", {})
			if ([WATER] if need == "water" else FOODS).any(func(item: String) -> bool: return out.has(item)):
				if not _haul_from(b, free, true):
					_haul_to(b, free)


## What is short comes first: with a few hands and many machines, storage would otherwise fill up with what
## nobody asked for while a site waits for one kind of part.
func _assign_hauls(free: Array) -> void:
	if World.tick - _ranked >= RANK_EVERY or World.tick < _ranked:
		_ranked = World.tick
		_rank()
	if not clearing.is_empty() or not stray.is_empty():
		_assign_clearing(free)
	var left := HAULS_PER_PASS
	for r in _ranks.size():
		var ids: Array = _ranks[r]
		# Even what is least pressing gets a look now and then.
		for i in mini(maxi(left, HAULS_AT_LEAST), ids.size()):
			if free.is_empty():
				return
			left -= 1
			_haul_at[r] = (_haul_at[r] + 1) % ids.size()
			var b: Building = active.get(ids[_haul_at[r]])
			if b == null or b.remove_marked:
				continue
			if not b.outbuf.is_empty() and _haul_from(b, free):
				continue
			_haul_to(b, free)


## Puts goods from the ground, and from storage the player wants empty, where there is room. No more than half the
## crew does this at once.
func _assign_clearing(free: Array) -> void:
	var busy := 0
	for a in crew.astronauts:
		if a.job.has("clear"):
			busy += 1
	if busy * 2 >= crew.living():
		return
	for id in stray.keys():
		if World.strays(stray[id]).is_empty():
			stray.erase(id)
	for id in clearing.keys() + stray.keys():
		if free.is_empty():
			return
		var b: Building = clearing[id] if clearing.has(id) else stray[id]
		for item in (b.inv.keys() if clearing.has(id) else World.strays(b)):
			var n := available(b, item)
			if n <= 0:
				continue
			var a := _nearest(free, b, [b], "haul")
			if a == null:
				break
			n = mini(n, a.hands(CARRY))
			var dest := _drop_off(item, b.centre(), a, n)
			if dest == null:
				_homeless[item] = World.tick
				continue
			n = mini(n, room_for(dest, item))
			_start(a, "haul", [{"do": "take", "b": b, "items": {item: n}}, {"do": "give", "b": dest, "items": {item: n}}])
			a.job["clear"] = true
			free.erase(a)
			return


## Looks up how much room there is, for how many kinds of goods, and how much of each the colony is after.
func _survey() -> void:
	_shut.clear()
	_room_own.clear()
	_asked.clear()
	_room = 0
	var kinds := {}
	for id in stores:
		var b: Building = stores[id]
		if b.cls() != "storage":
			continue
		var only: Array = World.filter_of(b)
		if not World.brings_to(b):
			_shut[id] = true
			continue
		if b.remove_marked or b.data.get("clearing", false):
			continue
		var cap := int(b.def.get("capacity", 0))
		if only.is_empty():
			_room += cap
			for k in b.inv:
				kinds[k] = true
		else:
			for k in only:
				_room_own[k] = int(_room_own.get(k, 0)) + ceili(float(cap) / only.size())
	_kinds = kinds.size()
	var ask := func(cost: Dictionary) -> void:
		for k in cost:
			_asked[k] = maxi(int(_asked.get(k, 0)), int(cost[k]))
	var progress := Sim.sys("progress")
	_sites_ask.clear()
	for id in sites:
		if _cut_off.has(id):
			continue
		for k in sites[id].wants:
			_sites_ask[k] = int(_sites_ask.get(k, 0)) + int(sites[id].wants[k])
	ask.call(_sites_ask)
	for id in active:
		# The milestone that is being collected; for one that nobody started nothing is piled up.
		if active[id].cls() == "hub":
			ask.call(active[id].wants)
		elif active[id].cls() == "elevator":
			ask.call(active[id].wants)
			# What goes up next can be made while the tower still grows.
			if progress != null and progress.get("stage") == "build" and progress.section < Defs.elevator.size():
				ask.call(Defs.elevator[progress.section].get("ship", {}))


## Sorts active buildings: first what keeps the colony alive and what leads to a part some site is waiting for,
## then whatever makes something storage has little of, then the rest.
func _rank() -> void:
	_ranked = World.tick
	_makers.clear()
	for id in active:
		if _makes_needs(active[id]):
			_makers[id] = active[id]
	_survey()
	var stock := {}
	for id in stores:
		var inv: Dictionary = stores[id].inv
		for item in inv:
			stock[item] = int(stock.get(item, 0)) + int(inv[item])
	_missed.clear()
	var waiting: Array = sites.values().filter(func(b: Building) -> bool: return not _cut_off.has(b.id))
	for id in active:
		if active[id].cls() in ["elevator", "hub"]:
			waiting.append(active[id])
	for b in waiting:
		var wants := _awaited(b)
		for item in wants:
			if int(stock.get(item, 0)) < int(wants[item]):
				_missed[item] = true
	var wanted := _missed.duplicate()
	# What goes into a missing part is wanted too, unless there is enough of it already.
	for step in 3:
		if wanted.is_empty():
			break
		for id in active:
			var r: Dictionary = Defs.recipes.get(active[id].recipe, {})
			if not r.is_empty() and r["out"].keys().any(func(item: String) -> bool: return wanted.has(item)):
				for item in r["in"]:
					if int(stock.get(item, 0)) < PLENTY:
						wanted[item] = true
	_ranks = [[], [], [], []]
	_short_of.clear()
	if _larder(WATER) < 0:
		_short_of[WATER] = true
	if _larder("meal") < 0:
		_short_of["meal"] = true
		for id in Defs.recipes:
			if Defs.recipes[id]["out"].has("meal"):
				_short_of.merge(Defs.recipes[id]["in"])
	for id in active:
		_ranks[_rank_of(active[id], wanted, stock)].append(id)


## 0 for what the elevator and the hub have ordered and for water and food that run short, 1 for what keeps people and machines going and what leads to a missing
## part, 3 for machines whose goods lie about in plenty.
func _rank_of(b: Building, wanted: Dictionary, stock: Dictionary) -> int:
	var makes: Array = []
	match b.cls():
		"machine": makes = Defs.recipes.get(b.recipe, {}).get("out", {}).keys()
		"miner": makes = b.outbuf.keys()
		"elevator", "hub": return 0
		"generator", "canteen": return 1
		_: return 2
	if makes.any(func(item: String) -> bool: return _short_of.has(item)):
		return 0
	var rank := 3
	for item in makes:
		if wanted.has(item):
			return 1
		if int(stock.get(item, 0)) < mini(maxi(PLENTY, int(_asked.get(item, 0))), share(item)):
			rank = 2
	return rank


## With `now` a few pieces are worth the way as well. A machine only gets a load that fits, but the last parts the hub or
## the tower waits for are brought however few they are.
func _haul_from(b: Building, free: Array, now: bool = false) -> bool:
	for item in b.outbuf:
		if not solid(item):
			continue
		var n := int(b.outbuf[item]) - _promised(_out, b, item)
		if n <= 0:
			continue
		if n < CARRY and not now:
			if not _output_since.has(b.id):
				_output_since[b.id] = World.tick
			if (World.tick - int(_output_since[b.id])) * Sim.TICK < PATIENCE:
				continue
		if not hand_emptied(b):
			return false
		var a := _nearest(free, b, [b], "haul")
		if a == null:
			return false
		n = mini(n, a.hands(CARRY))
		var far := reach.to_empty(b, item)
		var dest: Building = null
		var best_d := 1e12
		for id in active:
			var c: Building = active[id]
			if c == b or not c.built or _avoided(a, c):
				continue
			if _missed.has(item) and c.cls() == "machine" and not _makes_missed(c):
				continue
			var d := (c.centre() - b.centre()).length_squared()
			if Reach.CLASSES.has(c.cls()) and d > far * far:
				continue
			if d < best_d and int(demand(c).get(item, 0)) >= (1 if _orders(c) else n) and hand_fed(c):
				dest = c; best_d = d
		if dest != null and _orders(dest):
			n = mini(n, int(demand(dest)[item]))
		if dest == null:
			if World.stock_free(item) >= share(item):
				_plenty[item] = World.tick
				continue
			dest = _drop_off(item, b.centre(), a, n, far)
			if dest == null:
				if far == Reach.ANYWHERE or _drop_off(item, b.centre(), a, n) == null:
					_homeless[item] = World.tick
				continue
			_homeless.erase(item)
			n = mini(n, room_for(dest, item))
		_output_since.erase(b.id)
		_start(a, "haul", [{"do": "take", "b": b, "items": {item: n}}, {"do": "give", "b": dest, "items": {item: n}}])
		free.erase(a)
		return true
	return false


func _haul_to(b: Building, free: Array) -> void:
	var need := demand(b)
	if need.is_empty() or not hand_fed(b):
		return
	var far := reach.to_feed(b)
	# Bring first what it has least of.
	var pick := ""
	var src: Building = null
	var least := 1 << 30
	var missing := need.duplicate()
	for item in need:
		var has := int(b.inbuf.get(item, 0)) + int(b.inv.get(item, 0)) + _promised(_in, b, item)
		if b.cls() == "hub":
			need[item] = mini(int(need[item]), to_spare(item))
			if int(need[item]) <= 0:
				continue
		if int(need[item]) < CARRY and has >= _low(b, item):
			continue
		# A part somebody is waiting for is not worked into something else, unless that is waited for as well.
		if _missed.has(item) and b.cls() == "machine" and not _makes_missed(b):
			continue
		if has < least:
			var s := _source(item, b.cell, null, stores, far, b)
			if s != null:
				pick = item; src = s; least = has
	if src == null and _orders(b):
		# With none in storage the last parts are fetched straight from where they are made. More than one load is left to
		# _haul_from(), which brings it here as well and in its turn: a large order would else take all hands.
		need = missing
		for item in need:
			if src == null and int(need[item]) <= CARRY and int(_sites_ask.get(item, 0)) <= 0 and not (World.NEEDS.has(item) and _larder(item) < int(need[item])):
				src = _fresh_from(item, b, int(need[item]))
				pick = item
	if src == null:
		return
	var a := _nearest(free, src, [src, b], "haul")
	if a == null:
		return
	var n := mini(mini(int(need[pick]), available(src, pick, _orders(b))), a.hands(CARRY))
	_start(a, "haul", [{"do": "take", "b": src, "items": {pick: n}}, {"do": "give", "b": b, "items": {pick: n}}])
	free.erase(a)


func _makes_missed(b: Building) -> bool:
	for item in Defs.recipes.get(b.recipe, {}).get("out", {}):
		if _missed.has(item):
			return true
	return false


# ---------------------------------------------------------------- doing the job

## Gives up the current job. What was carried stays in hand and is put away next.
func drop(a: Astronaut) -> void:
	for v in crew.astronauts:
		if v.carried_by == a:
			crew.set_down(v, a)
	a.job = {}
	a.busy = 0.0
	a.no_path = false
	walker.stop(a)


func order(a: Astronaut, to: int) -> void:
	drop(a)
	a.job = {"kind": "order", "steps": [{"do": "goto", "node": to}, {"do": "wait", "t": ORDER_STAY}]}


func act(a: Astronaut, dt: float) -> void:
	if a.job.is_empty():
		return
	var steps: Array = a.job["steps"]
	if steps.is_empty():
		a.job = {}
		return
	var s: Dictionary = steps[0]
	var b: Building = s.get("b")
	if s.has("b") and not here(b):
		_skip(a, s)
		return
	var verb: String = s["do"]
	if verb == "goto":
		a.job_text = "Walking where you asked"
		if _go(a, s, {s["node"]: true}) != 0:
			steps.pop_front()
		return
	if verb == "wait":
		a.job_text = "Waiting here"
		s["t"] = float(s["t"]) - dt
		var thirsty: bool = a.water < crew.SEEK and crew.anything_for("thirsty")
		var hungry: bool = a.food < crew.SEEK and crew.anything_for("hungry")
		if s["t"] <= 0.0 or thirsty or hungry or a.health < 0.3:
			a.job = {}
		return
	if verb == "camp":
		a.job_text = crew.needs.step_text(a, s)
		if _go(a, s, {s["node"]: true}) != 0:
			steps.pop_front()
		return
	if verb == "nap":
		_nap(a, s, dt)
		return
	if verb == "band" and s.has("node"):
		a.job_text = _describe_step(a, s)
		match _go(a, s, {s["node"]: true}):
			-1: drop(a)
			1: _do_band(a, s, dt)
		return
	if verb == "treat":
		# Only while they still lie there.
		if crew.health.place_of(s["who"]) == "":
			_skip(a, s)
			return
	elif s.has("who") and not s["who"].able() and s["who"].alive:
		pass
	elif s.has("who"):
		_skip(a, s)
		return
	a.job_text = _describe_step(a, s)
	var arrived := 0
	var room: Building = crew.indoors.room_of(s)
	if (s.get("at", -1) == a.node and not a.moving()) or (room != null and a.inside == room.id):
		arrived = 1
	elif room != null:
		arrived = _go(a, s, crew.indoors.way_in(room, int(s.get("tier", 0))))
	else:
		arrived = _go(a, s, _around(s["who"].node) if b == null else Nav.reach(b, int(s.get("tier", 0))))
	if arrived == 0:
		return
	if arrived < 0:
		a.avoid[b.id if b != null else s["who"].name] = World.tick + AVOID_TICKS
		if b != null and not b.built and not _cut_off.has(b.id):
			_cut_off[b.id] = true
			_ranked = -RANK_EVERY
		drop(a)
		return
	if not s.has("at"):
		if b != null:
			_cut_off.erase(b.id)
			_face(a, b.centre())
			a.anchor = Nav.cell(a.node)
		else:
			_face(a, s["who"].pos)
	s["at"] = a.node
	if room != null and not crew.indoors.enter(a, room, dt):
		return
	call("_do_" + verb, a, s, dt)


## A step that no longer makes sense: go on with the rest unless it was where the items came from.
func _skip(a: Astronaut, s: Dictionary) -> void:
	if s["do"] == "take" or s["do"] == "admit":
		drop(a)
	else:
		_next(a)


func _next(a: Astronaut) -> void:
	a.busy = 0.0
	a.no_path = false
	a.job["steps"].pop_front()
	if a.job["steps"].is_empty():
		a.job = {}


## 1 = there, 0 = on the way, -1 = cannot get there.
func _go(a: Astronaut, s: Dictionary, goals: Dictionary) -> int:
	if a.moving() or a.search != null:
		return 0
	if goals.has(a.node):
		return 1
	var is_order: bool = s["do"] == "goto"
	if a.no_path:
		a.no_path = false
		var tier := int(s.get("tier", 0)) + 1
		# One more for places with a door, which is tried before the other sides.
		if is_order or not s.has("b") or tier > (1 if crew.indoors.room_of(s) == null else 2):
			return -1
		s["tier"] = tier
		return 0
	if is_order:
		if s.has("asked"):
			s["asked"] = int(s["asked"]) + 1
			# As close as they can get after a few tries.
			if int(s["asked"]) > 12 or a.node == int(s.get("last", -1)):
				return 1
		else:
			s["asked"] = 1
		s["last"] = a.node
	walker.request(a, goals, walker.ORDER_CAP if is_order else walker.NODE_CAP, is_order)
	return 0


func _around(n: int) -> Dictionary:
	var out := {}
	for d in 4:
		var to := Nav.neighbour(n, d)
		if Nav.can_rest(to):
			out[to] = true
	if out.is_empty():
		out[n] = true
	return out


func _face(a: Astronaut, at: Vector2) -> void:
	var v := at - a.pos
	if v.length_squared() > 0.01:
		a.facing = (0 if v.x > 0 else 2) if absf(v.x) >= absf(v.y) else (1 if v.y > 0 else 3)


## Runs a short pause; true once it is over.
func _pause(a: Astronaut, s: Dictionary, seconds: float, dt: float) -> bool:
	if not s.has("paused"):
		s["paused"] = true
		a.busy = seconds
	a.busy -= dt
	return a.busy <= 0.0001


func _do_take(a: Astronaut, s: Dictionary, dt: float) -> void:
	if not _pause(a, s, 0.3, dt):
		return
	var got_any := false
	for item in s["items"]:
		# What a rescue needs always fits.
		var room := maxi(0, (CARRY if a.job["kind"] == "rescue" else a.hands(CARRY)) - a.carried_count())
		var got: int = World.take(s["b"], item, mini(room, int(s["items"][item])))
		if got > 0:
			a.carry[item] = int(a.carry.get(item, 0)) + got
			got_any = true
	if got_any:
		_note_trip(s["b"])
		_next(a)
	else:
		drop(a)


func _do_equip(a: Astronaut, s: Dictionary, dt: float) -> void:
	if not _pause(a, s, crew.gear.PUT_ON, dt):
		return
	if crew.gear.put_on(a, s):
		_next(a)
	else:
		drop(a)


## Storage counts how often somebody comes.
static func _note_trip(b: Building) -> void:
	if World.STORAGE_CLASSES.has(b.cls()):
		var storage := Sim.sys("storage")
		if storage != null:
			storage.trip(b)


func _do_give(a: Astronaut, s: Dictionary, dt: float) -> void:
	var b: Building = s["b"]
	if not s.has("given"):
		if not _pause(a, s, 0.2, dt):
			return
		s["given"] = true
		_note_trip(b)
		for item in s["items"]:
			var has := mini(int(a.carry.get(item, 0)), int(s["items"][item]))
			var took: int = World.insert(b, item, has) if has > 0 else 0
			a.practise("hauling", HAUL_PRACTICE * took)
			if took > 0 and b.wants.is_empty():
				crew.diary.last_part(a, b, item)
			if took >= int(a.carry.get(item, 0)):
				a.carry.erase(item)
			else:
				a.carry[item] = int(a.carry[item]) - took
		s["items"] = {}
	if not b.built and b.wants.is_empty():
		_do_work(a, s, dt)
	else:
		_next(a)


func _do_work(a: Astronaut, s: Dictionary, dt: float) -> void:
	var b: Building = s["b"]
	if b.built or not b.wants.is_empty():
		_next(a)
		return
	var time := float(b.def.get("build_time", 3.0))
	a.practise("building", BUILD_PRACTICE * dt)
	b.progress = 1.0 if time <= 0.0 else b.progress + dt * crew.work_speed(a) / time
	if b.progress >= 0.9999:
		World.finish(b)
		crew.diary.built(a, b)
		_next(a)


func _do_dismantle(a: Astronaut, s: Dictionary, dt: float) -> void:
	var b: Building = s["b"]
	if not b.remove_marked:
		_taken_apart.erase(b.id)
		_next(a)
		return
	var check: Dictionary = World.can_remove(b)
	if not check["ok"]:
		if not _top_goes_first(b):
			_refuse(b, check["reason"])
		drop(a)
		return
	var done: float = float(_taken_apart.get(b.id, 0.0)) + dt * crew.work_speed(a)
	_taken_apart[b.id] = done
	a.practise("building", BUILD_PRACTICE * dt)
	if done >= float(b.def.get("build_time", 3.0)) * 0.5 - 0.0001:
		_taken_apart.erase(b.id)
		World.remove(b, true)
		_next(a)


func _do_consume(a: Astronaut, s: Dictionary, dt: float) -> void:
	if not s.has("taken"):
		if World.take(s["b"], s["item"], 1) < 1:
			drop(a)
			return
		s["taken"] = true
		_count_meal(s["item"])
	# Stepping in is part of it.
	if _pause(a, s, 2.0 * Mood.break_length(a) - (crew.indoors.STEP if a.inside != 0 else 0.0), dt):
		crew.nourish(a, s["item"])
		_also(a, s)
		_next(a)


## For the production page.
func _count_meal(item: String) -> void:
	var stats := Sim.sys("stats")
	if stats != null:
		stats.note_used(item, 1)


## The other thing they will want before long, while they are here.
func _also(a: Astronaut, s: Dictionary) -> void:
	if a.job["steps"].size() > 1 or crew.indoors.room_of(s) == null:
		return
	var drank: bool = s["item"] == WATER
	if (a.food if drank else a.water) >= TOP_UP:
		return
	_count_promises()
	for item in (FOODS if drank else [WATER]):
		if available(s["b"], item) > 0:
			a.job["steps"].append({"do": "consume", "b": s["b"], "item": item})
			return


func _do_sleep(a: Astronaut, s: Dictionary, dt: float) -> void:
	if _pause(a, s, _sleep_time(a), dt):
		a.awake = 0.0
		a.slept = true
		_next(a)


func _nap(a: Astronaut, s: Dictionary, dt: float) -> void:
	a.job_text = crew.needs.step_text(a, s)
	if a.moving():
		return
	if _pause(a, s, float(s["t"]), dt):
		a.awake = minf(a.awake, FLOOR_LEFT * Sim.DAY)
		a.slept = false
		_next(a)
	elif s.has("ill") and _must_eat(a):
		a.job = {}


## Too hungry or thirsty to stay lying down.
func _must_eat(a: Astronaut) -> bool:
	return a.need_retry <= 0.0 and ((a.water < crew.SEEK and crew.anything_for("thirsty")) or (a.food < crew.SEEK and crew.anything_for("hungry")))


func _do_rest(a: Astronaut, s: Dictionary, dt: float) -> void:
	s["paused"] = true
	a.busy = 1.0
	a.awake = maxf(0.0, a.awake - dt * Sim.DAY / SLEEP_TIME)
	a.slept = true
	if crew.Health.rested(a) or _must_eat(a):
		_next(a)


func _do_treat(a: Astronaut, s: Dictionary, dt: float) -> void:
	if _pause(a, s, TREAT_TIME / crew.care_speed(a), dt):
		crew.health.treat(s["who"], crew.care_speed(a))
		a.practise("medicine", CARE_PRACTICE)
		crew.bonds.add(a, s["who"], crew.bonds.CARE)
		_next(a)


func _do_aid(a: Astronaut, s: Dictionary, dt: float) -> void:
	if not _pause(a, s, 1.5 / crew.care_speed(a), dt):
		return
	var v: Astronaut = s["who"]
	var given: Array = []
	for item in a.carry.keys():
		if item == WATER and not given.has(WATER):
			given.append(WATER)
		elif FOODS.has(item) and not given.has("food"):
			given.append("food")
		else:
			continue
		a.carry[item] = int(a.carry[item]) - 1
		if int(a.carry[item]) <= 0:
			a.carry.erase(item)
	if (v.water <= 0.0 and not given.has(WATER)) or (v.food <= 0.0 and not given.has("food")):
		# Lost the supplies on the way, or the need changed: start over.
		drop(a)
		return
	crew.revive(v, 0.3)
	crew.diary.rescued(a, v)
	a.practise("medicine", CARE_PRACTICE)
	_next(a)


func _do_band(a: Astronaut, s: Dictionary, dt: float) -> void:
	var band := Sim.sys("band")
	if band == null or band.work(a, s, dt):
		_next(a)


func _do_lift(a: Astronaut, s: Dictionary, dt: float) -> void:
	if _pause(a, s, 0.8, dt):
		s["who"].carried_by = a
		_next(a)


func _do_admit(a: Astronaut, s: Dictionary, dt: float) -> void:
	if s["who"].carried_by != a:
		drop(a)
		return
	if _pause(a, s, 2.0 / crew.care_speed(a), dt):
		crew.set_down(s["who"], a)
		if a.inside != 0:
			# They get up in there and walk out by themselves.
			crew.indoors.put_in(s["who"], s["b"], a.node)
		crew.revive(s["who"], 1.0)
		crew.diary.rescued(a, s["who"])
		a.practise("medicine", CARE_PRACTICE)
		_next(a)


# ---------------------------------------------------------------- words

func _describe_step(a: Astronaut, s: Dictionary) -> String:
	var b: Building = s.get("b")
	var what: String = String(b.def["name"]).to_lower() if b != null else ""
	match s["do"]:
		"take": return "Fetching " + amounts(s["items"])
		"give":
			if s.has("given") and not b.built:
				return "Building " + what
			return "Carrying %s to the %s" % [amounts(s["items"]), what] if not s["items"].is_empty() else "Unloading"
		"work": return "Building " + what
		"dismantle": return "Taking down " + what
		"equip": return "Handing back gear" if s["item"] == "" else "Fetching " + Defs.item_name(s["item"]).to_lower()
		"consume", "sleep", "rest": return crew.needs.step_text(a, s)
		"treat": return "Looking after " + s["who"].name
		"aid", "lift": return "Rescuing " + s["who"].name
		"admit": return "Carrying %s to the %s" % [s["who"].name, what]
		"band": return Sim.sys("band").words(a, s) if Sim.sys("band") != null else ""
	return ""


static func amounts(items: Dictionary) -> String:
	var parts: Array = []
	for k in items:
		parts.append(amount(k, int(items[k])))
	return " and ".join(parts)


## "3 iron plates", "4 iron ore".
static func amount(item: String, n: int) -> String:
	var word: String = Defs.item_name(item).to_lower()
	var last: String = word.get_slice(" ", word.get_slice_count(" ") - 1)
	if n != 1 and not UNCOUNTED.has(last) and not last.ends_with("s"):
		word += "es" if last.ends_with("x") or last.ends_with("ch") or last.ends_with("sh") else "s"
	return "%d %s" % [n, word]


func site_status(b: Building) -> String:
	if b.built:
		return "Waiting to be taken down." if b.remove_marked else ""
	for a in crew.astronauts:
		if a.able() and int(a.avoid.get(b.id, 0)) > World.tick:
			return "Nobody can reach it."
	if b.wants.is_empty():
		return "Being built."
	return "Waiting for %s." % amounts(b.wants)
