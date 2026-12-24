extends Node
## Autoload "Sim": the fixed-step clock and the registry of game systems.
##
## A system is any object registered here. Optional methods the core calls when present:
##   new_game() -> void                 a fresh world was created (after map generation)
##   tick(dt: float) -> void            one fixed step of TICK seconds; never called while paused
##   collect_draw(view: WorldView, out: Array) -> void   add drawables for this frame (see WorldView)
##   save_state() -> Dictionary         plain data only (JSON-safe via World.pack / World.unpack helpers)
##   load_state(d: Dictionary) -> void
## Systems run in increasing `order`.

const TICK := 0.1
## Seconds in one in-game day at normal speed.
const DAY := 240.0
signal speed_changed(speed: int)

## 0 = paused, 1 = normal, 2 and 3 = fast.
var speed: int = 1
var systems: Array = []
var _by_name: Dictionary = {}
var _acc: float = 0.0
## Total simulated seconds.
var time: float = 0.0
var running: bool = false
## The Main node (res://src/main.gd): new_game(), save_game(), load_game(), view, hud.
var main: Node = null


func register(sys_name: String, obj: Object, order: int = 100) -> void:
	systems.append({"name": sys_name, "obj": obj, "order": order})
	systems.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["order"] < b["order"])
	_by_name[sys_name] = obj


## The system registered under `sys_name`, or null. Always check for null: systems are optional.
func sys(sys_name: String) -> Object:
	return _by_name.get(sys_name)


func set_speed(s: int) -> void:
	speed = clampi(s, 0, 3)
	speed_changed.emit(speed)


func call_all(method: String, args: Array = []) -> void:
	for s in systems:
		if s["obj"].has_method(method):
			s["obj"].callv(method, args)


## Advances the simulation by exactly `n` ticks, regardless of speed. Used by tests.
func step(n: int = 1) -> void:
	for i in n:
		World.tick += 1
		time += TICK
		for s in systems:
			if s["obj"].has_method("tick"):
				s["obj"].tick(TICK)


## How far the current tick has run, 0..1, for smooth drawing between ticks.
func tick_fraction() -> float:
	return clampf(_acc / TICK, 0.0, 1.0)


func _process(delta: float) -> void:
	if not running or speed == 0:
		return
	_acc += delta * speed
	var n := mini(int(_acc / TICK), 6)
	if n > 0:
		_acc -= n * TICK
		if _acc > TICK * 6:
			_acc = 0.0
		step(n)
