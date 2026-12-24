extends RefCounted
## One member of the crew. Other systems read the first block; the rest belongs to the crew system.

const Nav := preload("res://src/systems/crew/nav.gd")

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
var warned: float = 0.0
var hub_check: float = 5.0
var cut_off: float = -1.0
var look: String = "astronautA"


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
