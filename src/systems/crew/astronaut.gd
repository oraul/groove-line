extends RefCounted
## One member of the crew. Other systems read the first block; the rest belongs to the crew system.

const Nav := preload("res://src/systems/crew/nav.gd")
const Traits := preload("res://src/data/traits.gd")
const Conditions := preload("res://src/data/conditions.gd")
const Gear := preload("res://src/data/gear.gd")

const SKILLS := ["building", "hauling", "scouting", "medicine"]
const SKILL_TOP := 10.0
## Everything a skill speeds up is this much faster at the top.
const SKILL_GAIN := 0.5

var name: String = ""
## Fractional cell.
var pos: Vector2 = Vector2.ZERO
var level: int = 0
var alive: bool = true
## 0 (empty) to 1 (full).
var food: float = 1.0
var water: float = 1.0
## "fine" | "hungry" | "thirsty" | "collapsed" | "dead"
var state: String = "fine"
var job_text: String = "Looking for work"
## True when there has been no way back to the hub for a while.
var stuck: bool = false
## What they carry: {item: n}.
var carry: Dictionary = {}
## Seconds left before a collapsed astronaut dies.
var countdown: float = 0.0
var has_bed: bool = true
## Trait ids, see src/data/traits.gd.
var traits: Array = []
## building, hauling, scouting and medicine, each 0..10.
var skills: Dictionary = {"building": 0.0, "hauling": 0.0, "scouting": 0.0, "medicine": 0.0}
## 0..1, apart from food and water. See health.gd.
var health: float = 1.0
## [{id, severity}], see src/data/conditions.gd.
var conditions: Array = []
## 0..1, and what moves it: [[text, amount]], the strongest first. See mood.gd.
var mood: float = 0.5
var mood_why: Array = []

## What they would rather do: "any", "builder", "hauler", "scout" or "medic". See roles.gd.
var role: String = "any"
## What they wear, {slot: item id}, and what the player has chosen for a slot, "" for nothing at all. See gear.gd.
var gear: Dictionary = {}
var gear_lock: Dictionary = {}

# --- walking ---
## The node last reached, and the one being walked to (-1 = standing).
var node: int = 0
var next: int = -1
## Progress of the current step, 0..1.
var t: float = 0.0
## Remaining nodes after `next`, read from index `path_i`.
var path := PackedInt32Array()
var path_i: int = 0
## The current step goes to a safe cell and ignores what is in the way.
var forced: bool = false
var search: RefCounted = null
## The last path request found nothing.
var no_path: bool = false
var wait: float = 0.0
var facing: int = 0
## Drawn height as a fraction of the raised level, and extra pixels while hopping.
var height: float = 0.0
var lift: float = 0.0
var prev_pos: Vector2 = Vector2.ZERO
var prev_height: float = 0.0
var prev_lift: float = 0.0

# --- work ---
## {} or {kind: String, steps: Array of Dictionary}; see work.gd.
var job: Dictionary = {}
## Seconds left of a short pause: picking up, eating, resting.
var busy: float = 0.0
## Building id -> tick until which this astronaut does not try to reach it again.
var avoid: Dictionary = {}
var anchor: Vector2i = Vector2i(-1, -1)
var wander_in: float = 1.0
var carried_by: RefCounted = null
## Seconds of a coming-down-from-the-sky animation left after arriving.
var landing: float = 0.0

# --- needs ---
var awake: float = 0.0
var boost: float = 0.0
var need_retry: float = 0.0
## They could not take on a long way for lack of water and drink before anything else.
var drink_first: bool = false
var warned: float = 0.0
var hub_check: float = 5.0
var cut_off: float = -1.0
var look: String = "astronautA"
## The last food, "meal" or "ration", and how long ago.
var ate: String = ""
var ate_ago: float = 0.0
var slept: bool = false
## Seconds of work since the last break.
var toil: float = 0.0
## Seconds spent in the cold.
var cold: float = 0.0
## How well someone has treated them, and for how much longer it helps.
var care: float = 0.0
var care_left: float = 0.0

# --- who they are, see life.gd ---
## {line: a sentence or two, job, hobby, instrument (the word for it), favourite (its item id), plays: bool}. Empty
## until life.give().
var life: Dictionary = {}
## Their own instrument, {item, day} or {}; how well they play (0..10) and how many evenings they played. See band.gd.
var owns: Dictionary = {}
var music: float = 0.0
var sessions: int = 0
## The day of the colony's year they have their birthday on.
var born: int = 0
## Which of Suit.COLORS the trim of their suit has.
var trim: int = 0
## Which of Looks.HAIR their hair is.
var hair: int = 0
## What the crew calls them, and whether they have been given a nickname already.
var nick: String = ""
var nicked: bool = false
## Days (1 is the first): 0 when nobody remembers, or for `died` when they live.
var arrived: int = 0
var died: int = 0
## How it ended, a sentence. And what their friends say: [[name, text]].
var cause: String = ""
var farewell: Array = []
## What happened to them: [[day, text, weight]], oldest first; and the entry they are proudest of. See diary.gd.
var story: Array = []
var proud: Array = []
## Buildings finished, and biomes walked in.
var builds: int = 0
var lands: Array = []
## Id of the building with their bed, or -1.
var home: int = -1
## Id of the building they are in, or 0; and how far they have stepped in, 0..1. See indoors.gd.
var inside: int = 0
var indoor: float = 0.0
var prev_indoor: float = 0.0
## A lost friend, and for how many seconds more they are missed.
var mourns: String = ""
var mourns_left: float = 0.0
## What someone without work does: "", "sit", "stretch", "look" or "chat"; where they went to do it, and what
## they look at. See pastime.gd.
var pose: String = ""
var plan: Dictionary = {}
## Tick when they came to a kind of land for the first time, for what they say about it.
var land_tick: int = -100000
## Top of their picture in world pixels, where a bubble points.
var head: Vector2 = Vector2.ZERO

## The track cell seen without a train while crossing it.
var clear_node: int = -1
## Effects of traits, conditions and gear put together; emptied by changed().
var _mods: Dictionary = {}
var _mods_known: bool = false


## A number with everything that traits, conditions and gear do to it.
func mod(key: String, base: float = 1.0) -> float:
	if not _mods_known:
		_mods_known = true
		_mods.clear()
		for id in traits:
			_gather(Traits.ALL[id]["effects"])
		for c in conditions:
			_gather(Conditions.ALL[c["id"]]["effects"])
		for slot in gear:
			_gather(Gear.ALL.get(gear[slot], {}).get("effects", {}))
	if not _mods.has(key):
		return base
	return base + _mods[key] if Traits.ADDED.has(key) else base * _mods[key]


func _gather(effects: Dictionary) -> void:
	for k in effects:
		if Traits.ADDED.has(k):
			_mods[k] = float(_mods.get(k, 0.0)) + float(effects[k])
		else:
			_mods[k] = float(_mods.get(k, 1.0)) * float(effects[k])


## Call after changing `traits`, `conditions` or `gear`.
func changed() -> void:
	_mods_known = false


## 1 for a beginner, 1.5 at the top.
func skill(what: String) -> float:
	return 1.0 + SKILL_GAIN * float(skills[what]) / SKILL_TOP


## Skills rise with practice, slower the higher they are. `amount` is in levels for a beginner.
func practise(what: String, amount: float) -> void:
	var now := float(skills[what])
	skills[what] = minf(SKILL_TOP, now + amount * mod("learn") / (1.0 + 0.5 * now))


## How many items fit in their hands.
func hands(base: int) -> int:
	return maxi(1, int(mod("carry", base)))


## Cells of shadow lifted around them.
func sight(base: float) -> float:
	return maxf(2.0, mod("sight", base * skill("scouting")))


func condition(id: String) -> Dictionary:
	for c in conditions:
		if c["id"] == id:
			return c
	return {}


func put_at(n: int) -> void:
	node = n
	next = -1
	t = 0.0
	path = PackedInt32Array()
	path_i = 0
	forced = false
	level = Nav.level(n)
	pos = Vector2(Nav.cell(n))
	height = float(level)
	if level == 0 and Nav.stairs_at(Nav.cell(n)) != null:
		height = 0.5
	lift = 0.0
	prev_pos = pos
	prev_height = height
	prev_lift = 0.0


func moving() -> bool:
	return next >= 0 or path_i < path.size()


## Where they will be standing once the current path is done.
func destination() -> int:
	if path_i < path.size():
		return path[path.size() - 1]
	return next if next >= 0 else node


func able() -> bool:
	return alive and state != "collapsed"


func cell() -> Vector2i:
	return Vector2i(roundi(pos.x), roundi(pos.y))


func carried_count() -> int:
	var n := 0
	for k in carry:
		n += int(carry[k])
	return n
