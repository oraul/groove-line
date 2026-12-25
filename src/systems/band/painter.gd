extends RefCounted
## How the music looks: the lamp in the middle of the circle and its light, instruments in the hands and on the
## back, people swaying to the beat, notes rising, and what lies at the memorial.

const Shapes := preload("res://src/systems/band/shapes.gd")
const Instruments := preload("res://src/data/instruments.gd")
const Owners := preload("res://src/systems/band/owners.gd")
const Pictures := preload("res://src/systems/fx/pictures.gd")
const Tower := preload("res://src/systems/progress/tower.gd")

const HELD := 46.0
const STANDING := 54.0
const CARRIED := 38.0
const LAMP := Color(1.0, 0.78, 0.42)
const POST := Color("4a3b3a")
const RUG := [Color("a8442f"), Color("e6b25a"), Color("7c2f2c")]
const CRATE := Color("a9713f")
const GLOVE := Color("f3efe8")

var band: Node
## The last bar that let notes rise, so each lets them rise once.
var _bar: int = -1


func _init(owner: Node) -> void:
	band = owner


static func _calm() -> bool:
	var fx := Sim.sys("fx")
	return fx != null and fx.get("reduce_motion") == true


func collect(view: WorldView, out: Array) -> void:
	for b in view.visible_buildings:
		if not b.built:
			continue
		if b.def["class"] == "music_spot":
			view.add_custom(out, b.centre(), float(b.level), _floor.bind(view, b), 0.02)
			view.add_custom(out, b.centre(), float(b.level), _lamp.bind(view, b), 0.05)
		elif b.data.has("instruments"):
			view.add_custom(out, b.centre(), float(b.level), _left_there.bind(view, b), 0.05)
	_rising_notes(view)


## 0..1 on each beat, dying away.
func _pulse() -> float:
	return pow(1.0 - fposmod(band.sessions.beat(), 1.0), 2.0) if band.sessions.playing() and not _calm() else 0.0


func _here(b: Building) -> bool:
	return band.sessions.on() and band.sessions.now["b"] == b


func _floor(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var at := view.cell_pos(b.centre(), b.level) - Vector2(0, 9)
	var wide := 34.0 * b.size().x
	ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
	for i in 3:
		ci.draw_circle(Vector2.ZERO, wide * (1.0 - 0.18 * i), RUG[i])
	ci.draw_set_transform(Vector2.ZERO)
	# Crates to put things on, at the corners.
	var half := b.size().x * 0.5 - 0.28
	for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_crate(ci, view.cell_pos(b.centre() + d * half, b.level) - Vector2(0, 7), 13.0)


static func _crate(ci: CanvasItem, at: Vector2, w: float) -> void:
	var up := Vector2(0, -w * 0.9)
	var l := Vector2(-w, 0)
	var f := Vector2(0, w * 0.5)
	ci.draw_colored_polygon(PackedVector2Array([at + l, at + f, at + f + up, at + l + up]), CRATE.darkened(0.2))
	ci.draw_colored_polygon(PackedVector2Array([at + f, at - l, at - l + up, at + f + up]), CRATE.darkened(0.4))
	ci.draw_colored_polygon(PackedVector2Array([at + l + up, at + f + up, at - l + up, at - f + up]), CRATE)


func _lamp(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var foot := view.cell_pos(b.centre(), b.level) - Vector2(0, 9)
	var tall := 34.0 + 14.0 * b.size().x
	var top := foot - Vector2(0, tall)
	var bright := 0.55 + 0.3 * float(_here(b)) + 0.15 * _pulse()
	ci.draw_circle(foot, 9.0, POST)
	ci.draw_line(foot, top, POST, 6.0)
	ci.draw_circle(top, 30.0, Color(LAMP, 0.16 * bright))
	ci.draw_circle(top, 20.0, Color(LAMP, 0.28 * bright))
	ci.draw_rect(Rect2(top - Vector2(9, 11), Vector2(18, 22)), LAMP.lerp(Color.WHITE, 0.55 * bright))
	ci.draw_rect(Rect2(top - Vector2(9, 11), Vector2(18, 22)), POST, false, 3.0)
	ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-13, -11), top + Vector2(0, -22), top + Vector2(13, -11)]), POST)


func _left_there(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var foot := view.cell_pos(b.centre(), b.level) + Vector2(0, 8)
	var list: Array = b.data["instruments"]
	for i in mini(4, list.size()):
		var x: float = [-26.0, 26.0, -8.0, 10.0][i]
		Shapes.paint(ci, list[i]["item"], foot + Vector2(x, 2.0 + 5.0 * (i / 2) - 12.0), CARRIED, -0.35 if x < 0.0 else 0.35)


# ---------------------------------------------------------------- people

## Everyone who sits there leans the same way on the same beat.
func sway(a: Object) -> Vector2:
	if not band.sessions.playing() or _calm():
		return Vector2.ZERO
	var g: Dictionary = band.sessions.guest(a)
	if g.is_empty() or not g["here"]:
		return Vector2.ZERO
	return Vector2(sin(band.sessions.beat() * PI) * (2.4 if g["role"] == "player" else 1.6), 0.0)


func paint_on(ci: CanvasItem, view: WorldView, a: Object, feet: Vector2, front: bool) -> void:
	var item := Owners.item_of(a)
	var g: Dictionary = band.sessions.guest(a)
	var seated: bool = not g.is_empty() and g["here"]
	if item == "" and not (seated and g["role"] == "player"):
		return
	var ahead := Iso.to_screen(Vector2(Iso.DIRS[a.facing]), view.rot).normalized()
	var to_us := ahead.y >= 0.0
	# Half of what the night takes away is given back, or dark wood would vanish.
	var lift := Color.WHITE.lerp(Pictures.lit(Color.WHITE, view.ambient), 0.5)
	if seated and g["role"] == "player":
		if front != to_us:
			return
		_playing(ci, g, feet, ahead, to_us, lift)
	elif not seated and front != to_us:
		# Over the shoulder, on the back.
		var side := -signf(ahead.x) if ahead.x != 0.0 else 1.0
		var at := feet + (Vector2(side * 15.0, -46.0) if to_us else Vector2(side * 3.0, -36.0))
		Shapes.paint(ci, item, at, CARRIED, side * (0.55 if to_us else 0.35), Shapes.RIM, lift)


func _playing(ci: CanvasItem, g: Dictionary, feet: Vector2, ahead: Vector2, to_us: bool, lift: Color) -> void:
	var beat: float = band.sessions.beat()
	var moving: float = sin(beat * TAU) if band.sessions.playing() and not _calm() else 0.0
	if g["item"] == "":
		for i in [-1.0, 1.0]:
			ci.draw_circle(feet + Vector2(ahead.x * 12.0 + i * (6.0 + 4.0 * moving), -28.0), 5.5, GLOVE)
		return
	if Instruments.of(g["item"]).get("ground", false):
		Shapes.paint(ci, g["item"], feet + ahead * 30.0 - Vector2(0, 14), STANDING, 0.0, Shapes.RIM, lift)
	elif to_us:
		Shapes.paint(ci, g["item"], feet + Vector2(ahead.x * 9.0, -26.0), HELD, 0.45 * signf(ahead.x) + 0.05 * moving, Shapes.RIM, lift)
	else:
		# Seen from behind it shows beside them.
		Shapes.paint(ci, g["item"], feet + Vector2(ahead.x * 30.0, -30.0), HELD, 0.45 * signf(ahead.x) + 0.05 * moving, Shapes.RIM, lift)


## One note from every player on the first beat of a bar.
func _rising_notes(view: WorldView) -> void:
	if not band.sessions.playing():
		_bar = -1
		return
	var bar := int(band.sessions.beat() / 4.0) + int(band.sessions.now["phrase"]) * 4
	if bar == _bar:
		return
	_bar = bar
	var fx := Sim.sys("fx")
	if fx == null or _calm() or fx.get("works") == null or Sim.speed == 0:
		return
	for g in band.sessions.players():
		var a: Object = g["a"]
		if g["part"] != "" and view.is_cell_visible(a.pos):
			var family := Instruments.family(g["item"]) if g["item"] != "" else -1
			fx.works.note(view.cell_pos(a.pos, a.height) - Vector2(0, 84), Tower.FAMILY[family] if family >= 0 else Color.WHITE, 26.0)
