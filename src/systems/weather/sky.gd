extends Node2D
## What the weather looks like on the map. A child of the map view, so everything here is in the view's
## world pixels; layers that cover the screen undo the camera themselves.
##
## Layers, from the ground up (z_index): frost on the ground, then above the map: cloud shadows, the blue of
## the night, lamps (lamps.gd, which add light and so are not darkened by the view's `ambient`), dust,
## meteors. All lie under the view's overlay (z_index 2 * ROWS + 10) and the HUD.
## A layer that shows nothing is hidden and costs nothing.

const Lamps := preload("res://src/systems/weather/lamps.gd")

const TOP := 2 * WorldView.ROWS + 4
const NIGHT_BLUE := Color(0.03, 0.08, 0.26)
const CLOUDS := 6
## Clouds repeat over an area of this size around the camera, in world pixels.
const CLOUD_AREA := Vector2(5600, 5200)
const CLOUD_DRIFT := Vector2(16, 5)
const STREAKS := 44
const FLASH_TIME := 0.45
const BOOM_TIME := 0.9
## Seconds between new pictures of what has been explored, for the frost.
const SEEN_EVERY := 1.0

const FROST_CODE := "shader_type canvas_item;
uniform sampler2D biome : filter_nearest;
uniform sampler2D seen : filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float frost = 3.0;
uniform float cold;
void fragment() {
	float here = 1.0 - step(0.5, abs(texture(biome, UV).r * 255.0 - frost));
	float open = smoothstep(0.6, 1.0, texture(seen, UV).r * 255.0);
	float n = texture(noise, UV * 9.0).r * 0.65 + texture(noise, UV * 31.0).r * 0.35;
	COLOR = vec4(COLOR.rgb, here * open * smoothstep(0.75 - cold * 0.5, 0.95 - cold * 0.2, n) * cold * 0.75);
}"

const DUST_CODE := "shader_type canvas_item;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 wind;
uniform vec2 screen;
uniform vec2 slow;
uniform vec2 quick;
uniform float strength;
uniform float front;
uniform float tail;
varying vec2 px;
void vertex() {
	px = VERTEX;
}
void fragment() {
	vec2 along = vec2(dot(px, wind), dot(px, vec2(-wind.y, wind.x)));
	float a = texture(noise, along * vec2(0.00055, 0.0019) + slow).r;
	float b = texture(noise, along * vec2(0.0011, 0.0062) + quick).r;
	float n = a * 0.62 + b * 0.38;
	float d = dot(px - screen * 0.5, wind) / (length(screen) * 0.5) + (a - 0.5) * 0.5;
	float inside = smoothstep(front, front - 0.3, d) * smoothstep(tail - 0.4, tail, d);
	float wall = smoothstep(front - 0.55, front - 0.1, d) * step(front, 1.6);
	float body = 0.12 + 0.56 * smoothstep(0.40, 0.72, n);
	COLOR = vec4(mix(vec3(0.62, 0.36, 0.17), vec3(0.93, 0.68, 0.40), smoothstep(0.35, 0.75, n)) * COLOR.rgb,
		clamp(body + wall * 0.3, 0.0, 0.8) * inside * strength);
}"

## Brightness of a lightning flash right now, 0..1.
var flash_now: float = 0.0
var lamps: Lamps

var _weather: Node
var _view: WorldView
var _frost: Node2D
var _shade: Node2D
var _night: Node2D
var _dust: Node2D
var _streaks: Node2D
var _meteors: Node2D
var _biome_tex: ImageTexture
var _seen_tex: ImageTexture
var _seen_old: bool = true
var _seen_wait: float = 0.0
var _biome_old: bool = true
var _frost_here: bool = false
var _looked: Rect2i = Rect2i()
var _cloud_tex: ImageTexture
var _soft: GradientTexture2D
var _streak_tex: GradientTexture2D
var _flash_left: float = 0.0
## Recent impacts on show: [cell, seconds left].
var _booms: Array = []
## Seconds of drifting; stands still while the game is paused.
var _drift: float = 0.0
## How far the camera has moved, in screen pixels, for dust that stays with the land.
var _pan: Vector2 = Vector2.ZERO
var _was_at: Vector2 = Vector2.ZERO
var _wind: Vector2 = Vector2.RIGHT
var _strength: float = 0.0


func _init(weather: Node, view: WorldView) -> void:
	_weather = weather
	_view = view


func _ready() -> void:
	_soft = soft_dot()
	_streak_tex = _make_streak()
	_cloud_tex = _make_cloud()
	var noise := _make_noise()
	_frost = _layer(0, _draw_frost)
	_frost.material = _shader(FROST_CODE, {"noise": noise, "frost": float(_weather.FROST)})
	_shade = _layer(TOP, _draw_shade)
	_night = _layer(TOP + 1, func(ci: CanvasItem) -> void: ci.draw_rect(Rect2(Vector2.ZERO, _screen()), Color.WHITE))
	lamps = Lamps.new(_weather, _view, _soft)
	lamps.z_index = TOP + 2
	add_child(lamps)
	_dust = _layer(TOP + 4, func(ci: CanvasItem) -> void: ci.draw_rect(Rect2(Vector2.ZERO, _screen()), Color.WHITE))
	_dust.material = _shader(DUST_CODE, {"noise": noise})
	_streaks = _layer(TOP + 5, _draw_streaks)
	_meteors = _layer(TOP + 5, _draw_meteors)
	_meteors.material = Lamps.adding()
	World.revealed.connect(func(_c: Array) -> void: _seen_old = true)
	World.world_reset.connect(_forget)
	World.world_loaded.connect(_forget)
	_forget()


func _forget() -> void:
	_booms.clear()
	_flash_left = 0.0
	flash_now = 0.0
	_biome_old = true
	_seen_old = true
	_seen_wait = 0.0
	_looked = Rect2i()


func flash() -> void:
	_flash_left = FLASH_TIME


func impact(cell: Vector2i) -> void:
	_booms.append([cell, BOOM_TIME])


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var day: float = _weather.daylight()
	# What it is like stays the same; it only looks milder while a shipment goes up.
	_strength = _weather.storm_strength() * (1.0 - 0.7 * _weather.calm)
	_drift += delta * mini(Sim.speed, 1)
	# Two quick beats, the second weaker.
	_flash_left = maxf(0.0, _flash_left - delta)
	var f := 1.0 - _flash_left / FLASH_TIME
	flash_now = 0.0 if _flash_left <= 0.0 else maxf(1.0 - absf(f - 0.12) * 9.0, 0.7 * (1.0 - absf(f - 0.55) * 3.0))
	flash_now = clampf(flash_now, 0.0, 1.0)

	_shade.visible = day > 0.05 and _strength < 0.95
	if _shade.visible:
		_shade.modulate.a = day * (1.0 - _strength)
		_shade.queue_redraw()

	_night.visible = day < 0.98
	if _night.visible:
		_cover(_night)
		_night.modulate = Color(NIGHT_BLUE, 0.33 * (1.0 - 0.6 * _weather.calm) * (1.0 - day) * (1.0 - flash_now) * (1.0 - _view.lifted()))
		_night.queue_redraw()

	_show_frost(delta, day)
	_show_dust()
	_meteors.visible = not _weather.falling.is_empty() or not _booms.is_empty() or _weather.weather_text() == "Meteor shower"
	if _meteors.visible:
		for b in _booms:
			b[1] -= delta
		while not _booms.is_empty() and _booms[0][1] <= 0.0:
			_booms.pop_front()
		_meteors.queue_redraw()


func _screen() -> Vector2:
	return _view.get_viewport_rect().size


## Makes a layer's pixels screen pixels.
func _cover(n: Node2D) -> void:
	n.scale = Vector2.ONE / _view.scale
	n.position = -_view.position / _view.scale


func _show_frost(delta: float, day: float) -> void:
	_seen_wait -= delta
	if _looked != _view.visible_cells or _biome_old:
		_looked = _view.visible_cells
		_frost_here = _sees_biome(_weather.FROST)
	_frost.visible = _frost_here
	if not _frost_here:
		return
	if _biome_old:
		_biome_old = false
		_biome_tex = ImageTexture.create_from_image(Image.create_from_data(World.W, World.H, false, Image.FORMAT_R8, World.biome))
		_frost.material.set_shader_parameter("biome", _biome_tex)
	if _seen_old and _seen_wait <= 0.0:
		_seen_old = false
		_seen_wait = SEEN_EVERY
		_seen_tex = ImageTexture.create_from_image(Image.create_from_data(World.W, World.H, false, Image.FORMAT_R8, World.seen))
		_frost.material.set_shader_parameter("seen", _seen_tex)
	_frost.material.set_shader_parameter("cold", clampf(0.25 + 0.75 * (1.0 - day) + 0.3 * _strength, 0.0, 1.0))
	_frost.modulate = _view.ambient.lerp(Color.WHITE, 0.3 * (1.0 - day))
	_frost.modulate.a = 1.0
	_frost.queue_redraw()


## Looks at a few spread-out cells: biomes are far larger than the gaps between them.
func _sees_biome(biome: int) -> bool:
	for y in 7:
		for x in 7:
			if World.biome_at(_looked.position + (_looked.size - Vector2i.ONE) * Vector2i(x, y) / 6) == biome:
				return true
	return false


func _show_dust() -> void:
	var on := _strength > 0.0
	_dust.visible = on
	_streaks.visible = on
	var at := Iso.to_screen(_view.focus, _view.rot) * _view.zoom
	if on:
		_pan += at - _was_at
	_was_at = at
	if not on:
		return
	_cover(_dust)
	var storm: Dictionary = _weather.storm()
	_wind = Iso.to_screen(-Vector2(storm["dir"]), _view.rot).normalized()
	var side := _wind.orthogonal() * -1.0
	var along := Vector2(_pan.dot(_wind), _pan.dot(side))
	var m: ShaderMaterial = _dust.material
	m.set_shader_parameter("wind", _wind)
	m.set_shader_parameter("screen", _screen())
	m.set_shader_parameter("slow", (along * Vector2(0.00055, 0.0019) - Vector2(_drift * 0.22, 0.0)).posmod(1.0))
	m.set_shader_parameter("quick", (along * Vector2(0.0011, 0.0062) - Vector2(_drift * 0.62, 0.3)).posmod(1.0))
	m.set_shader_parameter("strength", minf(1.0, _weather.storm_strength() * 3.0) * (1.0 - 0.7 * _weather.calm) * (0.9 if storm["big"] else 0.7) * lerpf(0.72, 1.0, _weather.daylight()))
	# The wall of dust crosses the screen as the storm arrives, and its back edge as it leaves.
	m.set_shader_parameter("front", lerpf(-1.3, 1.9, clampf((Sim.time - storm["start"]) / _weather.SWELL, 0.0, 1.0)))
	m.set_shader_parameter("tail", lerpf(1.6, -1.6, clampf((storm["end"] - Sim.time) / _weather.FADE, 0.0, 1.0)))
	var light: Color = _view.ambient.lerp(Color(1.0, 0.92, 0.86), 0.3)
	light.a = 1.0
	_dust.modulate = light
	_dust.queue_redraw()
	_cover(_streaks)
	_streaks.modulate = Color(light, _strength)
	_streaks.queue_redraw()


# ---------------------------------------------------------------- painting

func _draw_frost(ci: CanvasItem) -> void:
	var w := float(World.W)
	var h := float(World.H)
	var pts := PackedVector2Array()
	for c in [Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]:
		pts.append(Iso.to_screen(c - Vector2(0.5, 0.5), _view.rot))
	ci.draw_polygon(pts, PackedColorArray([Color("eaf6ff")]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))


## Big soft shadows of clouds, drifting over the land.
func _draw_shade(ci: CanvasItem) -> void:
	var mid := Iso.to_screen(_view.focus, _view.rot)
	for i in CLOUDS:
		var h := hash(i * 7919 + 17)
		var size := Vector2(1500 + h % 900, 720 + (h >> 10) % 420)
		var home := Vector2(float((h >> 4) % 5600), (i + 0.5) * CLOUD_AREA.y / CLOUDS)
		var p := home + CLOUD_DRIFT * _drift * (0.8 + 0.1 * (i % 5)) - mid
		p = (p + CLOUD_AREA * 0.5).posmodv(CLOUD_AREA) - CLOUD_AREA * 0.5 + mid
		ci.draw_texture_rect(_cloud_tex, Rect2(p - size * 0.5, size), false, Color(0.07, 0.03, 0.05, 0.36))


## Grit flying past, all in the direction of the wind.
func _draw_streaks(ci: CanvasItem) -> void:
	var screen := _screen()
	var reach := screen.length() + 500.0
	ci.draw_set_transform(screen * 0.5, _wind.angle(), Vector2.ONE)
	var pan := Vector2(_pan.dot(_wind), _pan.dot(_wind.orthogonal() * -1.0))
	for i in STREAKS:
		var h := hash(i * 104729 + 5)
		var speed := 900.0 + h % 900
		var x := fposmod(float((h >> 3) % 9973) + _drift * speed - pan.x, reach) - reach * 0.5
		var y := fposmod(float((h >> 9) % 7919) - pan.y + 14.0 * sin(_drift * 2.0 + i), reach) - reach * 0.5
		var length := 110.0 + (h >> 5) % 240
		ci.draw_texture_rect(_streak_tex, Rect2(x, y, length, 2.5 + i % 5), false, Color(1.0, 0.86, 0.62, 0.34 + 0.08 * (i % 5)))
	ci.draw_set_transform(Vector2.ZERO)


func _draw_meteors(ci: CanvasItem) -> void:
	# Far ones, only for show: a new set of lines every second or so.
	if _weather.weather_text() == "Meteor shower":
		var part := _view._view_px
		for i in 3:
			var t := _drift * 0.55 + i * 0.37
			var h := hash(int(t) * 31 + i * 977)
			var f := fposmod(t, 1.0) * 2.6
			if f < 1.0:
				var from := part.position + part.size * Vector2(0.25 + (h % 100) * 0.009, ((h >> 8) % 100) * 0.007)
				_trail(ci, from + Vector2(-520, 900) * f, Vector2(0.5, -0.866), 330.0 * sin(f * PI), 7.0, Color(0.75, 0.85, 1.0, 0.75 * sin(f * PI)))
	for m in _weather.falling:
		var left: float = m["at"] - Sim.time - Sim.tick_fraction() * Sim.TICK
		var f := clampf(left / _weather.FALL, 0.0, 1.0)
		var p := _view.cell_pos(Vector2(m["cell"])) + Vector2(560, -1250) * f
		_trail(ci, p, Vector2(0.41, -0.912), 620.0, 26.0, Color(1.0, 0.62, 0.28, 0.95))
		_glow(ci, p, 90.0, 90.0, Color(1.0, 0.72, 0.4))
		_glow(ci, p, 34.0, 34.0, Color(1.0, 0.95, 0.85))
		var spot := _view.cell_pos(Vector2(m["cell"]))
		_glow(ci, spot, 260.0 * (1.2 - f), 130.0 * (1.2 - f), Color(1.0, 0.5, 0.2, 0.7 * (1.0 - f)))
	for b in _booms:
		var f: float = 1.0 - b[1] / BOOM_TIME
		var p := _view.cell_pos(Vector2(b[0]))
		var fade := (1.0 - f) * (1.0 - f)
		_glow(ci, p, 700.0, 420.0, Color(1.0, 0.75, 0.45, fade))
		_glow(ci, p, 240.0, 200.0, Color(1.0, 0.95, 0.85, fade))
		var r := 60.0 + 420.0 * sqrt(f)
		var ring := Art._ellipse(p, r, r * 0.5, 32)
		ring.append(ring[0])
		ci.draw_polyline(ring, Color(1.0, 0.7, 0.4, 0.7 * fade), 16.0 * (1.0 - f) + 2.0)


## A line that is bright at `head` and fades towards `back`.
func _trail(ci: CanvasItem, head: Vector2, back: Vector2, length: float, wide: float, col: Color) -> void:
	var side := back.orthogonal() * wide * 0.5
	ci.draw_polygon(PackedVector2Array([head + side, head - side, head + back * length]), PackedColorArray([col, col, Color(col, 0.0)]))


func _glow(ci: CanvasItem, p: Vector2, rx: float, ry: float, col: Color) -> void:
	ci.draw_texture_rect(_soft, Rect2(p - Vector2(rx, ry), Vector2(rx, ry) * 2.0), false, col)


# ---------------------------------------------------------------- pictures made once

func _layer(z: int, painter: Callable) -> Node2D:
	var n := _Layer.new()
	n.painter = painter
	n.z_index = z
	n.visible = false
	add_child(n)
	return n


class _Layer extends Node2D:
	var painter: Callable
	func _draw() -> void:
		painter.call(self)


func _shader(code: String, values: Dictionary) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	for k in values:
		m.set_shader_parameter(k, values[k])
	return m


## A white dot that fades softly to nothing.
static func soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.26), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _make_streak() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 4
	return t


func _make_noise() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 11
	n.frequency = 0.02
	n.fractal_octaves = 4
	return ImageTexture.create_from_image(n.get_seamless_image(256, 256))


## One ragged soft cloud.
func _make_cloud() -> ImageTexture:
	const N := 48
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.05
	n.fractal_octaves = 3
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := Vector2(x - (N - 1) * 0.5, y - (N - 1) * 0.5).length() / (N * 0.5)
			var a := smoothstep(0.0, 0.5, 1.05 - d + n.get_noise_2d(x, y) * 0.8 - 0.25) * smoothstep(1.0, 0.75, d)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)
