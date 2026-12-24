extends RefCounted
## Speech bubbles: now and then somebody in view says a few words about what they are doing or how they are.
## Only for the eye: runs with the drawing, is not saved and changes nothing in the colony. One exchange at a
## time: a thought, or a line and its answer between two friends or two who do not get on.
##
## A bubble is `current`: {who, text, left, age}. Bubbles keep one size on the screen, lie above everything on
## the map and are left out when the map is zoomed far out, when crew.bubbles is off, and wherever a panel of
## the interface would cover them.

const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Chatter := preload("res://src/data/chatter.gd")
const Conditions := preload("res://src/data/conditions.gd")
const Mood := preload("res://src/systems/crew/mood.gd")

const GAP_MIN := 6.0
const GAP_MAX := 10.0
const STAY := 3.6
const STAY_FIRST := 2.6
const STAY_ANSWER := 3.0
const ZOOM_LEAST := 0.5
## Share of exchanges when there are two who could talk.
const CHAT := 0.4
## Cells apart for a talk.
const NEAR := 3.5
## Seconds after a shipment, a landing or first steps on new land in which they talk about it.
const AFTER_SHIPMENT := 60.0
const AFTER_LANDING := 90.0
const NEW_LAND := 60.0
## Lines not said again until this many others were.
const MEMORY := 14

const FONT := 25
const PAPER := Color(0.98, 0.96, 0.92)
const INK := Color(0.16, 0.12, 0.13)
const NOTE := Color("b4682a")

var crew: Node
var current: Dictionary = {}
## The answer that follows: {who, text} or {}.
var answer: Dictionary = {}
## Seconds until the next exchange may begin.
var gap: float = 4.0
var _rng := RandomNumberGenerator.new()
var _said: Array = []
var _last_who: String = ""
var _clock: float = -1.0
var _box: StyleBoxFlat


func _init(owner: Node) -> void:
	crew = owner


func clear() -> void:
	current = {}
	answer = {}
	gap = 4.0
	_said.clear()
	_last_who = ""


# ---------------------------------------------------------------- when

## Called for every frame that is drawn.
func frame(view: WorldView) -> void:
	var dt := clampf(view.clock - _clock, 0.0, 0.25) if _clock >= 0.0 else 0.0
	_clock = view.clock
	if not crew.bubbles or view.zoom < ZOOM_LEAST:
		current = {}
		answer = {}
		return
	if Sim.speed == 0:
		return
	advance(view, dt)


func advance(view: WorldView, dt: float) -> void:
	gap = maxf(0.0, gap - dt)
	if not current.is_empty():
		current["left"] -= dt
		current["age"] += dt
		if current["left"] <= 0.0 or not _can_talk(current["who"]) or not in_sight(view, current["who"]):
			current = {}
			if not answer.is_empty():
				if _can_talk(answer["who"]) and in_sight(view, answer["who"]):
					_say(answer["who"], answer["text"], STAY_ANSWER)
				answer = {}
		return
	if gap > 0.0:
		return
	var here: Array = crew.astronauts.filter(func(a: Astronaut) -> bool: return _can_talk(a) and in_sight(view, a))
	if here.is_empty():
		# Look again in a moment, not every frame.
		gap = 0.5
		return
	gap = _rng.randf_range(GAP_MIN, GAP_MAX)
	if not _begin_chat(here):
		_begin_thought(here)


static func _can_talk(a: Astronaut) -> bool:
	return a.able() and a.inside == 0 and a.landing <= 0.0 and a.carried_by == null


## Whether a bubble over this astronaut would be on the free part of the screen.
func in_sight(view: WorldView, a: Astronaut) -> bool:
	return free_screen(view).has_point(view.cell_to_screen(a.pos, a.height) - Vector2(0, 100.0 * view.zoom))


## The part of the screen no panel covers.
func free_screen(view: WorldView) -> Rect2:
	var size := view.get_viewport_rect().size
	var r := Rect2(30, 130, size.x - 60, size.y - 330)
	var hud: Variant = Sim.main.get("hud") if Sim.main != null else null
	if not hud is Control or not is_instance_valid(hud):
		return r
	if hud.get("sheet") != null or (hud.get("dialog") != null and hud.dialog.visible):
		return Rect2()
	var top := r.position.y
	var bottom := r.end.y
	if hud.get("alerts") != null:
		# The coach card pushes the alerts down, so this is below both.
		top = maxf(top, hud.alerts.global_position.y + hud.alerts.size.y * float(hud.alerts.get_child_count() > 0) + 50.0)
	for p in [hud.get("card"), hud.get("_tool_panel")]:
		if p is Control and p.visible:
			bottom = minf(bottom, p.global_position.y)
	return Rect2(r.position.x, top, r.size.x, maxf(0.0, bottom - top))


# ---------------------------------------------------------------- what

func _say(who: Astronaut, text: String, seconds: float) -> void:
	current = {"who": who, "text": text, "left": seconds, "age": 0.0}
	_last_who = who.name


func _begin_chat(here: Array) -> bool:
	var pairs: Array = []
	for i in here.size():
		for j in range(i + 1, here.size()):
			var a: Astronaut = here[i]
			var b: Astronaut = here[j]
			if a.pos.distance_to(b.pos) <= NEAR and _awake(a) and _awake(b) and absf(crew.bonds.between(a, b)) >= -crew.bonds.RIVAL:
				if crew.bonds.are_friends(a, b) or crew.bonds.are_rivals(a, b):
					pairs.append([a, b])
	if pairs.is_empty() or _rng.randf() >= CHAT:
		return false
	var p: Array = pairs[_rng.randi() % pairs.size()]
	if _rng.randf() < 0.5:
		p.reverse()
	talk(p[0], p[1])
	return true


## One says something and the other answers, the way they get on.
func talk(a: Astronaut, b: Astronaut) -> void:
	var lines: Array = Chatter.CHATS if crew.bonds.between(a, b) >= 0.0 else Chatter.BICKER
	var l: Array = _fresh(lines)
	_say(a, l[0], STAY_FIRST)
	answer = {"who": b, "text": l[1]}


func _begin_thought(here: Array) -> void:
	var others := here.filter(func(a: Astronaut) -> bool: return a.name != _last_who)
	var from: Array = others if not others.is_empty() else here
	var a: Astronaut = from[_rng.randi() % from.size()]
	var pool := choose_pool(a)
	if pool != "":
		_say(a, line(a, pool), STAY)


## A line from a pool, with the names filled in.
func line(a: Astronaut, pool: String) -> String:
	return String(_fresh(Chatter.SAY[pool])).format({"instrument": a.life.get("instrument", "drums"),
		"lost": a.mourns if a.mourns != "" else crew.grief_name, "star": crew.diary.stars[0] if not crew.diary.stars.is_empty() else "you"})


func _fresh(list: Array) -> Variant:
	var left := list.filter(func(t: Variant) -> bool: return not _said.has(t))
	if left.is_empty():
		left = list
	var t: Variant = left[_rng.randi() % left.size()]
	_said.append(t)
	if _said.size() > MEMORY:
		_said.pop_front()
	return t


func choose_pool(a: Astronaut) -> String:
	var all := contexts(a)
	var sum := 0.0
	for k in all:
		sum += all[k]
	var x := _rng.randf() * sum
	for k in all:
		x -= all[k]
		if x <= 0.0:
			return k
	return ""


static func _awake(a: Astronaut) -> bool:
	return not (a.job.get("kind", "") in ["sleep", "rest"])


## The pools of Chatter.SAY that fit someone right now, and how likely each is.
func contexts(a: Astronaut) -> Dictionary:
	var out := {}
	var kind: String = a.job.get("kind", "")
	var step: Dictionary = a.job["steps"][0] if not a.job.get("steps", []).is_empty() else {}
	if kind == "sleep" and step.has("paused"):
		return {"sleep": 1.0}
	if a.water < crew.SEEK:
		out["thirsty"] = 5.0
	if a.food < crew.SEEK:
		out["hungry"] = 5.0
	if not a.conditions.is_empty():
		out["sick" if Conditions.ALL[a.conditions[0]["id"]]["sick"] else "hurt"] = 4.0
	if kind == "rest":
		return out if not out.is_empty() else {"tired": 1.0}
	if a.awake > Mood.TIRED * Sim.DAY:
		out["tired"] = 4.0
	if crew.is_storm():
		out["storm"] = 4.0
	if World.biome_at(a.cell()) == crew.COLD_BIOME:
		out["cold"] = 3.0
	if (a.mourns_left > 0.0 and a.mourns != "") or crew.grief_left > 0.0:
		out["grief"] = 3.0
	# In trouble nobody makes small talk.
	var trouble := not out.is_empty()
	if (World.tick - a.land_tick) * Sim.TICK < NEW_LAND and not a.lands.is_empty() and Chatter.SAY.has("land_%d" % a.lands[-1]):
		out["land_%d" % a.lands[-1]] = 4.0
	if a.arrived > 1 and a.lands.size() == 1 and (World.tick - a.land_tick) * Sim.TICK < AFTER_LANDING:
		out["new_here"] = 5.0
	if crew.cheer_left > Mood.SHIP_LASTS * Sim.DAY - AFTER_SHIPMENT:
		out["shipment"] = 5.0
	match kind:
		"treat", "rescue": out["care"] = 6.0
		"order": out["waiting" if step.get("do", "") == "wait" else "order"] = 2.0
		"dismantle": out["dismantle"] = 2.0
		"build", "haul", "stow":
			if step.get("do", "") in ["work", "give"] and step.has("at"):
				out["build" if kind == "build" else "carry"] = 2.0
			elif not a.carry.is_empty():
				var to: Building = step.get("b")
				out["tower" if to != null and to.cls() == "elevator" else "carry"] = 2.5
	if trouble:
		return out
	if a.job.is_empty():
		out["look_up" if a.pose == "look" else "idle"] = 2.0
	if crew.is_night():
		out["night"] = 1.5
	if not a.has_bed:
		out["floor"] = 1.0
	if a.mood >= Mood.HIGH:
		out["happy"] = 0.7
	elif a.mood < Mood.LOW:
		out["low"] = 2.0
	if not crew.diary.stars.is_empty():
		out["birthday" if crew.diary.stars.has(a.name) else "party"] = 1.2
	if a.life.has("instrument"):
		out["plays" if a.life["plays"] else "wishes"] = 0.4
	for id in a.traits:
		if Chatter.SAY.has(id):
			out[id] = 1.5 if id in ["gloomy", "cheerful", "music_lover"] else 0.6
	return out


# ---------------------------------------------------------------- drawing

## In the overlay, above everything on the map.
func paint(ci: CanvasItem, view: WorldView) -> void:
	if current.is_empty() or not crew.bubbles or view.zoom < ZOOM_LEAST:
		return
	var a: Astronaut = current["who"]
	if not in_sight(view, a):
		return
	# Drawn in screen pixels, whatever the zoom.
	var k := 1.0 / view.zoom
	var pop := clampf(current["age"] / 0.16, 0.0, 1.0)
	var fade := clampf(minf(pop, current["left"] / 0.25), 0.0, 1.0)
	ci.draw_set_transform(a.head - Vector2(0, 6), 0.0, Vector2.ONE * k * (0.7 + 0.3 * pop))
	var at := view.position + a.head * view.zoom
	bubble(ci, current["text"], at.x, view.get_viewport_rect().size.x, fade)
	ci.draw_set_transform(Vector2.ZERO)


## A bubble whose tail ends at the origin, `x` pixels from the left edge of a screen `wide` pixels across.
func bubble(ci: CanvasItem, text: String, x: float, wide: float, alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var parts := _parts(text)
	var w := 0.0
	for p in parts:
		w += _width(p, font)
	var size := Vector2(maxf(w + 32.0, 56.0), 46.0)
	var left := clampf(-size.x * 0.5, 12.0 - x, maxf(12.0 - x, wide - 12.0 - x - size.x))
	var box := Rect2(Vector2(left, -size.y - 14.0), size)
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.set_corner_radius_all(18)
		_box.shadow_size = 5
		_box.shadow_offset = Vector2(0, 2)
	_box.bg_color = Color(PAPER, 0.97 * alpha)
	_box.shadow_color = Color(0, 0, 0, 0.35 * alpha)
	ci.draw_style_box(_box, box)
	var foot := clampf(0.0, box.position.x + 28.0, box.end.x - 28.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(foot - 9, box.end.y - 1.0), Vector2(foot + 9, box.end.y - 1.0), Vector2(clampf(0.0, foot - 14, foot + 14), 0)]),
		Color(PAPER, 0.97 * alpha))
	var pen := Vector2(box.position.x + (size.x - w) * 0.5, box.position.y + 32.0)
	for p in parts:
		if p == "♪" or p == "♫":
			_note(ci, pen + Vector2(11, 0), p == "♫", Color(NOTE, alpha))
		elif p == Chatter.TUNE:
			var tune := _tune()
			for i in tune.size():
				_note(ci, pen + Vector2(11 + i * 22, 5.0 - tune[i] * 12.0), false, Color(NOTE, alpha))
		else:
			ci.draw_string(font, pen, p, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, Color(INK, alpha))
		pen.x += _width(p, font)


## Cuts a text into plain pieces and notes, which the font may not have.
static func _parts(text: String) -> Array:
	if text == Chatter.TUNE:
		return [text]
	var out: Array = []
	var run := ""
	for c in text:
		if c == "♪" or c == "♫":
			if run != "":
				out.append(run)
			run = ""
			out.append(c)
		else:
			run += c
	if run != "":
		out.append(run)
	return out


func _width(part: String, font: Font) -> float:
	match part:
		"♪": return 20.0
		"♫": return 30.0
		Chatter.TUNE: return _tune().size() * 22.0
	return font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x


## The first notes of the last phrase the elevator played, as heights from 0 to 1.
func _tune() -> Array:
	var progress := Sim.sys("progress")
	var at: int = clampi(int(progress.get("section")) - 1, 0, Defs.elevator.size() - 1) if progress != null and progress.get("section") != null else 0
	if Defs.elevator.is_empty():
		return [0.0, 0.5, 1.0]
	var notes: Array = Defs.elevator[at]["phrase"].slice(0, 6).map(func(n: Array) -> float: return float(n[0]))
	var low: float = notes.min()
	var span: float = maxf(notes.max() - low, 1.0)
	return notes.map(func(n: float) -> float: return (n - low) / span)


func _note(ci: CanvasItem, foot: Vector2, twin: bool, col: Color) -> void:
	for i in 2 if twin else 1:
		var c := foot + Vector2(i * 13 - (2 if twin else 0), -2)
		ci.draw_circle(c, 5.0, col, true, -1.0, true)
		ci.draw_line(c + Vector2(4, -1), c + Vector2(4, -20), col, 2.5, true)
	if twin:
		ci.draw_line(foot + Vector2(1, -21), foot + Vector2(16, -21), col, 5.0, true)
	else:
		ci.draw_line(foot + Vector2(4, -21), foot + Vector2(10, -14), col, 3.0, true)
