extends RefCounted
## What each astronaut would rather do. A role never forbids anything: it makes work of their own kind feel nearer
## and other work further away when jobs are handed out (work.gd), so with a small crew everything still gets done.
## Also who is best at what, and the titles and nicknames that come with it.

const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Life := preload("res://src/systems/crew/life.gd")
const Traits := preload("res://src/data/traits.gd")

const ORDER := ["any", "builder", "hauler", "scout", "medic"]
const NAMES := {"any": "Any", "builder": "Builder", "hauler": "Hauler", "scout": "Scout", "medic": "Medic"}
const TEXT := {
	"any": "Does whatever is closest.",
	"builder": "Builds first, carries when there is nothing to build.",
	"hauler": "Carries first, builds when there is nothing to carry.",
	"scout": "The one to send out. Stays near the hub in between.",
	"medic": "Looks after the hurt first and stays near the hub.",
}
## How far a job seems, by role and kind of work ("build", "haul", "care").
const FACTORS := {
	"any": {"build": 1.0, "haul": 1.0, "care": 1.0},
	"builder": {"build": 0.35, "haul": 1.8, "care": 1.3},
	"hauler": {"build": 1.8, "haul": 0.35, "care": 1.3},
	"scout": {"build": 1.3, "haul": 1.3, "care": 1.3},
	"medic": {"build": 1.3, "haul": 1.3, "care": 0.25},
}
const SKILL_OF := {"builder": "building", "hauler": "hauling", "scout": "scouting", "medic": "medicine"}
const SKILL_PULL := 0.05
## A haul that starts further than this from the hub is left to others by a medic, who may be needed.
const MEDIC_REACH := 25.0
const MEDIC_FAR := 3.0
## A scout without work stays within this many cells of the hub.
const SCOUT_HOME := 12.0
## What traits say about a role, in levels of the skill.
const HINTS := {
	"quick_hands": ["builder", 2.0], "two_left_hands": ["builder", -2.0], "strong_back": ["hauler", 2.0], "weak_arms": ["hauler", -2.0],
	"long_legs": ["hauler", 1.0], "slow_walker": ["hauler", -1.0], "pathfinder": ["scout", 2.0], "short_sighted": ["scout", -2.0],
	"homesick": ["scout", -1.5], "medic": ["medic", 4.0],
}
const TITLES := [[10.0, "Legendary"], [8.0, "Master"], [5.0, "Skilled"]]
const NEW_FOR := 5
## A nickname comes with this skill, or with a moment they are this proud of.
const NICK_SKILL := 8.0
const NICK_PROUD := 6
const NICKS := {
	"builder": ["Sparks", "Rivet", "Wrench", "Blueprint", "Anvil", "Bolt"],
	"hauler": ["Freight", "Mule", "Express", "Boxcar", "Atlas", "Cargo"],
	"scout": ["Compass", "Horizon", "Pathfinder", "Dusty", "Comet", "Far-Eye"],
	"medic": ["Doc", "Bandage", "Pulse", "Patch", "Steady", "Angel"],
}
const NICKS_ANY := ["Ace", "Lucky", "Boots", "Rocket", "Coffee", "Captain", "Marble", "Whistle", "Biscuit", "Thunder"]
const NICKS_OFFERED := 6

var crew: Node
## The player has given somebody a role: newcomers get the one that suits them.
var used: bool = false


func _init(owner: Node) -> void:
	crew = owner


func clear() -> void:
	used = false


# ---------------------------------------------------------------- roles

## The player's choice.
func choose(a: Astronaut, role: String) -> void:
	if not FACTORS.has(role) or a.role == role:
		return
	a.role = role
	used = used or role != "any"


func next(a: Astronaut) -> void:
	choose(a, ORDER[(ORDER.find(a.role) + 1) % ORDER.size()])


## How much further a job of a kind seems to someone than it is.
static func weight(a: Astronaut, kind: String) -> float:
	var f: float = FACTORS.get(a.role, FACTORS["any"]).get(kind, 1.0)
	var skill := "building" if kind == "build" else "hauling" if kind == "haul" else ""
	return f / (1.0 + SKILL_PULL * float(a.skills[skill])) if skill != "" else f


## The same for one haul, which starts at `from`.
static func haul_weight(a: Astronaut, from: Vector2) -> float:
	var w := weight(a, "haul")
	return w * MEDIC_FAR if a.role == "medic" and from.distance_to(Vector2(World.start_cell)) > MEDIC_REACH else w


## The role that goes with someone's best skill and traits.
static func suggest(a: Object) -> String:
	var best := "builder"
	var most := -1e9
	for role in SKILL_OF:
		var s := float(a.skills[SKILL_OF[role]])
		for t in a.traits:
			if HINTS.has(t) and HINTS[t][0] == role:
				s += HINTS[t][1]
		if s > most:
			best = role; most = s
	return best


## Someone has landed.
func welcome(a: Astronaut) -> void:
	if used and a.role == "any":
		a.role = suggest(a)


## "2 builders, 3 haulers, 1 scout", or "".
func count_text() -> String:
	var parts: Array = []
	for role in ORDER.slice(1):
		var n := 0
		for a in crew.astronauts:
			n += int(a.alive and a.role == role)
		if n > 0:
			parts.append("%d %s%s" % [n, NAMES[role].to_lower(), "" if n == 1 else "s"])
	return ", ".join(parts)


# ---------------------------------------------------------------- titles and nicknames

## [role, level] of what they do best.
static func best(a: Object) -> Array:
	var out := ["builder", -1.0]
	for role in SKILL_OF:
		var s := float(a.skills[SKILL_OF[role]])
		if s > out[1]:
			out = [role, s]
	return out


## "Skilled hauler", "New here", or "" for someone in between.
static func title(a: Object) -> String:
	var b := best(a)
	for t in TITLES:
		if b[1] >= t[0]:
			return "%s %s" % [t[1], NAMES[b[0]].to_lower()]
	return "New here" if a.arrived > 0 and Life.today() - a.arrived < NEW_FOR else ""


## Their name with the nickname, if they have one.
static func full_name(a: Object) -> String:
	return "%s \"%s\"" % [a.name, a.nick] if a.nick != "" else a.name


static func earned_nick(a: Astronaut) -> bool:
	return best(a)[1] >= NICK_SKILL or (a.proud.size() > 2 and int(a.proud[2]) >= NICK_PROUD)


## The nicknames that go round for someone, always the same ones.
func nicks_for(a: Astronaut) -> Array:
	var pool: Array = NICKS[best(a)[0]] + NICKS_ANY
	var taken := {}
	for o in crew.astronauts:
		if o != a and o.nick != "":
			taken[o.nick] = true
	var out: Array = []
	var from := absi(hash(a.name))
	# Every other one belongs to their trade.
	for i in pool.size() * 2:
		var trade: Array = NICKS[best(a)[0]] if i % 2 == 0 else NICKS_ANY
		var n: String = trade[(from + i / 2) % trade.size()]
		if not taken.has(n) and not out.has(n):
			out.append(n)
		if out.size() >= NICKS_OFFERED:
			break
	return out


## About once a second: the crew finds a name for those who have earned one.
func tick() -> void:
	for a in crew.astronauts:
		if a.alive and not a.nicked and earned_nick(a):
			a.nicked = true
			var list := nicks_for(a)
			if list.is_empty():
				continue
			a.nick = list[0]
			var text := "The crew has started calling %s \"%s\"." % [a.name, a.nick]
			crew.diary.share(text)
			crew.diary.announce(text, a.cell())


## The next nickname, and after the last none at all.
func next_nick(a: Astronaut) -> void:
	var list := nicks_for(a)
	var i := list.find(a.nick)
	a.nick = list[0] if i < 0 and not list.is_empty() else (list[i + 1] if i + 1 < list.size() else "")
