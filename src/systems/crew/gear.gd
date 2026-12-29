extends RefCounted
## Hands out what astronauts wear (src/data/gear.gd): `a.gear` is {slot: item id}. While a gear locker stands, whoever
## can use a piece that lies in it, or in any other store, walks there and puts it on. Who gets what follows from their
## role, unless the player has chosen for a slot: `a.gear_lock` is {slot: item id, or "" for nothing}.
## Gear never wears out. It goes back into storage when it is swapped, handed back or its owner dies.

const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Gear := preload("res://src/data/gear.gd")

const EVERY := 10
const PUT_ON := 1.0
## Pieces the crew stores by hand beyond those somebody is waiting for.
const SPARE := 2

var crew: Node
## Item -> names of those who died with it, the first one first: its next owner thinks of them.
var heirs: Dictionary = {}


func _init(owner: Node) -> void:
	crew = owner


func clear() -> void:
	heirs.clear()


## Lockers from before they were for gear may be set to other goods.
func tidy() -> void:
	for b in World.of_class("storage"):
		if is_locker(b) and b.data.has("filter"):
			World.set_filter(b, b.data["filter"])


# ---------------------------------------------------------------- who wants what

static func is_gear(item: String) -> bool:
	return Gear.ALL.has(item)


static func is_locker(b: Building) -> bool:
	return b.def["params"].get("gear", false)


func lockers() -> Dictionary:
	var out := {}
	for id in crew.work.stores:
		var b: Building = crew.work.stores[id]
		if is_locker(b) and not b.remove_marked:
			out[id] = b
	return out


## Pieces for a slot that a role puts on by itself, the best first.
static func wants(role: String, slot: String) -> Array:
	return Gear.WANTS.get(role, Gear.WANTS["any"]).get(slot, [])


## Whether someone would put this on, going by the player's choice or else by their role.
static func would_wear(a: Astronaut, item: String) -> bool:
	var slot := Gear.slot_of(item)
	if a.gear.get(slot, "") == item:
		return false
	if a.gear_lock.has(slot):
		return a.gear_lock[slot] == item
	var list := wants(a.role, slot)
	var i := list.find(item)
	var now := list.find(a.gear.get(slot, ""))
	return i >= 0 and (now < 0 or i < now)


## What they wear in a slot is not for them any more.
static func hands_back(a: Astronaut, slot: String) -> bool:
	if not a.gear.has(slot):
		return false
	return a.gear_lock[slot] == "" if a.gear_lock.has(slot) else not wants(a.role, slot).has(a.gear[slot])


## How many pieces of a kind the crew keeps in storage.
func enough(item: String) -> int:
	var n := SPARE
	for a in crew.astronauts:
		n += int(a.alive and would_wear(a, item))
	return n


## Those who would wear a piece, the ones who need it most first.
func queue(item: String) -> Array:
	var list: Array = crew.astronauts.filter(func(a: Astronaut) -> bool: return a.able() and would_wear(a, item))
	var order: Array = Gear.FIRST.get(item, [])
	var rank := {}
	for i in list.size():
		var a: Astronaut = list[i]
		var r := order.find(a.role)
		rank[a] = (0.0 if a.gear_lock.has(Gear.slot_of(item)) else 100.0 * (1 + (r if r >= 0 else order.size()))) + i
	list.sort_custom(func(x: Astronaut, y: Astronaut) -> bool: return rank[x] < rank[y])
	return list


# ---------------------------------------------------------------- handing out

## Sends one of those without work to fetch or hand back something.
func assign(free: Array) -> void:
	if World.tick % EVERY != 0:
		return
	var from := lockers()
	if from.is_empty():
		return
	for item in Gear.ALL:
		var n := 0
		for id in crew.work.stores:
			n += maxi(0, crew.work.available(crew.work.stores[id], item))
		if n <= 0:
			continue
		# Who is busy keeps their place: they come for it before long.
		for a in queue(item).slice(0, n):
			if free.has(a) and a.carry.is_empty() and _fetch(a, item, from):
				free.erase(a)
				return
	for a in free:
		for slot in a.gear:
			if hands_back(a, slot) and a.carry.is_empty():
				var b: Building = crew.work._drop_off(a.gear[slot], a.pos, a)
				if b != null:
					crew.work._start(a, "gear", [{"do": "equip", "b": b, "slot": slot, "item": ""}])
					free.erase(a)
					return


func _fetch(a: Astronaut, item: String, from: Dictionary) -> bool:
	for places in [from, crew.work.stores]:
		var b: Building = crew.work._source(item, a.cell(), a, places)
		if b != null:
			crew.work._start(a, "gear", [{"do": "equip", "b": b, "slot": Gear.slot_of(item), "item": item}])
			return true
	return false


## They stand in front of it: the step "equip" of work.gd is done.
func put_on(a: Astronaut, s: Dictionary) -> bool:
	var item: String = s["item"]
	var slot: String = s["slot"]
	if item != "" and World.take(s["b"], item, 1) < 1:
		return false
	take_off(a, slot)
	if item != "":
		a.gear[slot] = item
		var before: Array = heirs.get(item, [])
		if not before.is_empty():
			crew.diary.write(a, String(Gear.ALL[item].get("used", "Uses what {name} left behind.")).format({"name": before.pop_front()}), 2)
	a.changed()
	return true


func take_off(a: Astronaut, slot: String) -> void:
	if a.gear.has(slot):
		var old: String = a.gear[slot]
		a.gear.erase(slot)
		a.changed()
		World.refund(old, 1, a.cell())


func died(a: Astronaut) -> void:
	for slot in a.gear.keys():
		var item: String = a.gear[slot]
		if not heirs.has(item):
			heirs[item] = []
		heirs[item].append(a.name)
		take_off(a, slot)
	a.gear_lock = {}


# ---------------------------------------------------------------- the player's choice

## `item` "" keeps the slot empty.
func lock(a: Astronaut, slot: String, item: String) -> void:
	a.gear_lock[slot] = item


## The crew decides again.
func unlock(a: Astronaut, slot: String) -> void:
	a.gear_lock.erase(slot)


## What the player can choose from: pieces in storage, and what they wear.
static func offer(a: Object, slot: String) -> Array:
	return Gear.ALL.keys().filter(func(id: String) -> bool:
		return Gear.slot_of(id) == slot and Defs.items.has(id) and (World.stock(id) > 0 or a.gear.get(slot, "") == id))


## One short line on what is going on in a slot.
func slot_text(a: Object, slot: String) -> String:
	var now: String = a.gear.get(slot, "")
	if a.gear_lock.has(slot) and a.gear_lock[slot] != now:
		if now != "" and a.gear_lock[slot] == "":
			return "Hands back the %s at the next chance." % Defs.item_name(now).to_lower()
		return "Fetches the %s at the next chance." % Defs.item_name(a.gear_lock[slot]).to_lower() if World.stock_free(a.gear_lock[slot]) > 0 \
				else "Waits until there is one: %s." % Defs.item_name(a.gear_lock[slot]).to_lower()
	if now != "":
		return "%s: %s" % [Defs.item_name(now), Gear.ALL.get(now, {}).get("text", "")]
	return "Nothing, as you asked." if a.gear_lock.has(slot) else "Nothing yet."


## For the card of the gear locker.
func at_locker(_b: Building) -> String:
	var missing: Array = []
	for slot in Gear.SLOTS:
		var n := 0
		for a in crew.astronauts:
			n += int(a.alive and not a.gear.has(slot) and not a.gear_lock.has(slot) and not wants(a.role, slot).is_empty())
		if n > 0:
			missing.append("%d no %s" % [n, String(Gear.SLOT_NAMES[slot]).to_lower()])
	return "Of the crew, %s." % ", ".join(missing).replace("no ", "have no ") if not missing.is_empty() else "Everyone has what suits their role."
