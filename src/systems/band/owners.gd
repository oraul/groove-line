extends RefCounted
## Everyone has one favourite instrument (`a.life["favourite"]`, an item id). When storage has one to spare, they
## fetch it and it is theirs for good (`a.owns = {item, day}`); the player can also give it to them. When they
## die it is laid down at the memorial, or goes back to storage when there is none.

const Instruments := preload("res://src/data/instruments.gd")
const Arranger := preload("res://src/systems/band/arranger.gd")

## So many of an instrument stay in storage on top of what the elevator and orbit still want.
const MARGIN := 2
## Nobody sets out for an instrument with less food or water than this, or when it is time for bed.
const FED := 0.45
const GLAD := 0.10
const GLAD_DAYS := 3.0
const REASON := "Has an instrument of their own"

var band: Node
## Item -> how many the elevator and orbit are still waiting for. Looked up once a second.
var _needed: Dictionary = {}
## Names of those whose favourite can be fetched now.
var waiting: Dictionary = {}


func _init(owner: Node) -> void:
	band = owner


func clear() -> void:
	_needed.clear()
	waiting.clear()


static func favourite(a: Object) -> String:
	var life: Variant = a.get("life")
	return String(life.get("favourite", "")) if life is Dictionary else ""


static func item_of(a: Object) -> String:
	var owns: Variant = a.get("owns")
	return String(owns.get("item", "")) if owns is Dictionary else ""


# ---------------------------------------------------------------- what can be spared

func look() -> void:
	_needed.clear()
	var progress := Sim.sys("progress")
	if progress != null and progress.has_method("elevator_status"):
		var now: Dictionary = progress.elevator_status()
		var i := int(now["section"])
		if i < Defs.elevator.size():
			var e: Dictionary = Defs.elevator[i]
			if now["stage"] == "ship":
				# What this cabin still lacks, or all of it while the tower has to wait, and the cabins after it.
				_need(progress.left_now() if now["note"] == "" else progress.load_of(e, int(now["cabin"]) - 1))
				for k in range(int(now["cabin"]), int(now["cabins"])):
					_need(progress.load_of(e, k))
			else:
				# Not asked for yet, but this is what they are being made for.
				_need(e["ship"])
		var small: Dictionary = progress.orbit_status()
		if not small.is_empty():
			_need({small["item"]: small["left"]})
	var events := Sim.sys("events")
	if events != null and events.get("request") is Dictionary and events.request.has("item"):
		_need({events.request["item"]: events.request["n"]})


func _need(list: Dictionary) -> void:
	for item in list:
		_needed[item] = int(_needed.get(item, 0)) + int(list[item])


## How many of an instrument nobody needs just now, of those the crew may take for themselves.
func spare(item: String) -> int:
	return maxi(0, World.stock_free(item) - int(_needed.get(item, 0)) - MARGIN) if item != "" else 0


## Whether one of them has ever been made here, as far as can be seen.
func known(item: String) -> bool:
	return World.stock(item) > 0 or band.seen_items.has(item)


func tick() -> void:
	var crew: Object = band.crew()
	if crew == null:
		return
	if World.tick % 10 == 0:
		look()
		_who_waits(crew)
	if waiting.is_empty() or band.sessions.on():
		return
	for a in crew.astronauts:
		if waiting.has(a.name) and crew.work.is_free(a) and minf(a.water, a.food) >= FED and a.awake < Sim.DAY and a.carry.is_empty():
			var item := favourite(a)
			var b: Building = crew.work._source(item, a.cell())
			if b != null and int(a.avoid.get(b.id, 0)) <= World.tick:
				crew.work.claim(a, "fetch", [{"do": "band", "what": "fetch", "b": b, "item": item}])
				waiting.erase(a.name)


func _who_waits(crew: Object) -> void:
	waiting.clear()
	var left := {}
	for a in crew.astronauts:
		if a.alive and _fetching(a):
			left[favourite(a)] = int(left.get(favourite(a), 0)) - 1
	for a in crew.astronauts:
		var item := favourite(a)
		if not a.alive or item == "" or item_of(a) != "" or _fetching(a):
			continue
		if World.stock(item) > 0:
			band.seen_items[item] = true
		var n: int = spare(item) + int(left.get(item, 0))
		if n > 0:
			waiting[a.name] = true
			left[item] = int(left.get(item, 0)) - 1


static func _fetching(a: Object) -> bool:
	var job: Variant = a.get("job")
	return job is Dictionary and job.get("kind", "") == "fetch"


# ---------------------------------------------------------------- getting one

## They stand at the storage. Someone else may have been quicker.
func collect(a: Object, s: Dictionary) -> void:
	look()
	if item_of(a) == "" and spare(s["item"]) > 0 and World.take(s["b"], s["item"], 1) == 1:
		_give(a, s["item"], "Took home %s of their own." % Instruments.with_a(s["item"]))


## The player hands it over, even the last one. False when there is none.
func gift(a: Object) -> bool:
	if not can_give(a) or not World.stock_take({favourite(a): 1}):
		return false
	_give(a, favourite(a), "Was given %s." % Instruments.with_a(favourite(a)))
	return true


func can_give(a: Object) -> bool:
	return a.alive and favourite(a) != "" and item_of(a) == "" and World.stock(favourite(a)) > 0


func _give(a: Object, item: String, line: String) -> void:
	a.owns = {"item": item, "day": band.today()}
	waiting.erase(a.name)
	var stats := Sim.sys("stats")
	if stats != null:
		stats.note_used(item, 1)
	band.seen_items[item] = true
	band.told["own"] = true
	var crew: Object = band.crew()
	crew.remember(a, line, 4)
	band.cheer(REASON, GLAD, GLAD_DAYS, a)
	band.note("%s has %s now." % [a.name, Instruments.with_a(item)], "good")
	band.say(a, "It is really mine?" if hash(a.name) % 2 == 0 else "Listen to this one ♪")
	band.soft(Arranger.first_notes(item), a.pos)
	var fx := Sim.sys("fx")
	if fx != null and a.inside == 0:
		fx.burst(a.pos, "pop")


# ---------------------------------------------------------------- when someone dies

func died(a: Object) -> void:
	var item := item_of(a)
	if item == "":
		return
	a.owns = {}
	var word := Instruments.word(item)
	var stone := memorial()
	var text := ""
	if stone != null:
		var left: Array = stone.data.get("instruments", [])
		left.append({"item": item, "name": a.name})
		stone.data["instruments"] = left
		text = "Their %s was laid down at the memorial." % word
	else:
		World.refund(item, 1, a.cell())
		text = "Their %s went back to storage, for someone who will play it." % word
	# `remember` is for the living.
	band.crew().diary.write(a, text, 1)
	band.note("%s: %s" % [a.name, text], "info")


static func memorial() -> Building:
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if b.def_id == "memorial" and b.built and not b.remove_marked:
			return b
	return null


## The memorial is taken down: what lay there is not lost.
func removed(b: Building) -> void:
	for e in b.data.get("instruments", []):
		World.refund(e["item"], 1, b.cell)


# ---------------------------------------------------------------- words

## [text, whether it is a wish] for the card of an astronaut or a candidate. `newcomer`: only what they play.
func about(a: Object, newcomer: bool = false) -> Array:
	var item := favourite(a)
	if item == "":
		return ["", false]
	var one := Instruments.with_a(item)
	if item_of(a) != "":
		return ["Owns %s, since day %d." % [Instruments.with_a(item_of(a)), int(a.owns.get("day", 1))], false]
	if newcomer:
		return [("Plays the %s." if a.life.get("plays", false) else "Wants to learn the %s.") % Instruments.word(item), false]
	if waiting.has(a.name) or _fetching(a):
		return ["Would love %s. One is waiting in storage." % one, true]
	if World.stock(item) > 0:
		return ["Would love %s. The colony has none to spare." % one, true]
	return ["Would love %s. %s" % [one, "There is none in storage." if known(item) else "Nobody has made one yet."], true]
