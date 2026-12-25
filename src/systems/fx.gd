extends Node
## System "fx": everything that is only there to be looked at. Particles, footprints, the life of working
## machines, camera shakes, and the show when a shipment goes up. It never changes the simulation.
##
## For others (reach it through Sim.sys("fx") and expect null):
##   burst(cell, kind)          kinds: dust, landing, impact, sparkle, smoke, spark, firework, pop
##   shake(strength, seconds)   strength in screen pixels; fades out and always ends at zero
##   glide_to(cell, seconds)    eases the camera to a cell; any other move of the camera ends it
##   busy() -> bool             a show has the camera
##   holds_win() -> bool        the last show is still running, so the win is announced later
##   reduce_motion, set_reduce_motion(on)   no camera moves, shakes or bobbing; stored on the device
##   save_battery, set_save_battery(on)     draws every second frame only; stored on the device
##
## Real time drives it (not Sim ticks). Without a screen it does nothing unless a test sets `forced`.

const Pool := preload("res://src/systems/fx/pool.gd")
const Ground := preload("res://src/systems/fx/ground.gd")
const Works := preload("res://src/systems/fx/works.gd")
const People := preload("res://src/systems/fx/people.gd")
const Ceremony := preload("res://src/systems/fx/ceremony.gd")
const Score := preload("res://src/systems/audio/score.gd")
const Progress := preload("res://src/systems/progress.gd")
const Instruments := preload("res://src/data/instruments.gd")
const Pictures := preload("res://src/systems/fx/pictures.gd")
const Tower := preload("res://src/systems/progress/tower.gd")
const Stage := preload("res://src/ui/fx/stage.gd")
const CONFIG := "user://fx.cfg"
const MAX_SHAKE := 16.0

var reduce_motion: bool = false
var save_battery: bool = false
var _odd: bool = false
## Tests: run without a screen, and by Sim.step instead of by real time.
var forced: bool = false
var config_path: String = CONFIG

var pool := Pool.new()
var ground := Ground.new()
var works := Works.new(self)
var people := People.new(self)
var ceremony := Ceremony.new(self)

var _stage: Stage = null
## Blueprint id -> tick and frame it was placed in.
var _blueprints: Dictionary = {}
var _rot: int = 0
var _headless: bool = false
var _shake: float = 0.0
var _shake_time: float = 0.0
var _shake_left: float = 0.0
var _clock: float = 0.0
var _glide_to := Vector2(-1, -1)
var _glide_from := Vector2.ZERO
var _glide_time: float = 0.0
var _glide_t: float = 0.0
## The focus this system set last; anything else means the player took over.
var _glide_last := Vector2.ZERO


func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	var cfg := ConfigFile.new()
	if cfg.load(config_path) == OK:
		reduce_motion = bool(cfg.get_value("fx", "reduce_motion", false))
		save_battery = bool(cfg.get_value("fx", "save_battery", false))
	World.building_added.connect(_on_added)
	World.building_changed.connect(_on_changed)
	World.building_removed.connect(_on_removed)
	World.world_reset.connect(_on_reset)
	World.world_loaded.connect(_on_loaded)
	var progress := Sim.sys("progress")
	if progress != null:
		progress.section_built.connect(_on_section)
		progress.shipment_sent.connect(_on_shipment)
		progress.cabin_sent.connect(_on_cabin)
		progress.small_sent.connect(_on_small)
	var weather := Sim.sys("weather")
	if weather != null:
		weather.meteor_fell.connect(func(cell: Vector2i, _item: String) -> void: burst(cell, "impact"))
		weather.lightning.connect(func() -> void: shake(2.5, 0.5))


func view() -> WorldView:
	return Sim.main.view if Sim.main != null else null


func _hud() -> Control:
	return Sim.main.get("hud") if Sim.main != null else null


## Whether anybody can see anything.
func _seen() -> bool:
	return (not _headless or forced) and view() != null


# ---------------------------------------------------------------- what others call

func burst(cell: Variant, kind: String = "dust") -> void:
	if not _seen():
		return
	var c := Vector2(cell)
	var v := view()
	if not v.is_cell_visible(c):
		return
	var at := v.cell_pos(c)
	var tone: Color = Defs.biomes[World.biome_at(Vector2i(c.round()))]["ground"].lightened(0.35)
	match kind:
		"dust":
			_ring_dust(at, tone, 8, 60.0)
		"pop":
			_ring_dust(at, tone, 7, 80.0)
			_sparkle(at - Vector2(0, 30), Color(1.0, 0.93, 0.7), 6)
		"landing":
			ground.add_ring(c, 0.0, 110.0, 0.7, Color(tone, 0.6))
			_ring_dust(at, tone, 14, 130.0)
			shake(4.0, 0.35)
		"impact":
			ground.add_ring(c, 0.0, 240.0, 0.9, Color(tone, 0.8))
			_ring_dust(at, tone, 22, 240.0)
			for i in 14:
				pool.add(Pictures.CHIP, at, Vector2.from_angle(randf_range(-PI, 0.0)) * randf_range(140, 380), randf_range(0.7, 1.2), Vector2(18, 12), tone.darkened(0.5), Vector2(620, 0.1))
			pool.add(Pictures.SOFT, at, Vector2.ZERO, 0.35, Vector2(420, 260), Color(1.0, 0.8, 0.45, 0.9), Vector2.ZERO, true)
			shake(12.0, 0.8)
		"sparkle":
			_sparkle(at - Vector2(0, 34), Color(1.0, 0.93, 0.7), 14)
		"smoke":
			for i in 7:
				pool.add(Pictures.CLOUD, at + Vector2(randf_range(-20, 20), -20), Vector2(randf_range(-10, 24), randf_range(-60, -30)), randf_range(1.4, 2.2), Vector2(20, 64), Works.SMOKE, Vector2(0, 0.3))
		"spark":
			for i in 10:
				pool.add(Pictures.SPARK, at - Vector2(0, 30), Vector2.from_angle(randf_range(-PI, 0.3)) * randf_range(80, 220), randf_range(0.3, 0.6), Vector2(10, 5), Works.SPARK, Vector2(420, 0.5), true)
		"firework":
			firework(at - Vector2(0, 320), Tower.FAMILY[randi() % Tower.FAMILY.size()])


## Several shakes at once: the strongest wins.
func shake(strength: float, seconds: float = 0.4) -> void:
	if reduce_motion or not _seen() or seconds <= 0.0 or strength <= _shake_now():
		return
	_shake = minf(strength, MAX_SHAKE)
	_shake_time = seconds
	_shake_left = seconds


func stop_shake() -> void:
	if _shake_left > 0.0:
		_shake_left = 0.0
		view().shake = Vector2.ZERO


func glide_to(cell: Variant, seconds: float = 0.8) -> void:
	var v := view()
	if v == null or ceremony.holds_camera():
		return
	var to := Vector2(cell).clamp(Vector2.ZERO, Vector2(World.W - 1, World.H - 1))
	if reduce_motion or not _seen():
		v.set_focus(to)
		return
	_glide_from = v.focus
	_glide_last = v.focus
	_glide_to = to
	_glide_time = maxf(seconds, 0.05)
	_glide_t = 0.0


func busy() -> bool:
	return ceremony.holds_camera()


func holds_win() -> bool:
	return ceremony.active()


func set_reduce_motion(on: bool) -> void:
	reduce_motion = on
	if on:
		stop_shake()
		ceremony.abort()
		_glide_to = Vector2(-1, -1)
	_store()


func set_save_battery(on: bool) -> void:
	save_battery = on
	if not on:
		RenderingServer.render_loop_enabled = true
	_store()


func _store() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("fx", "reduce_motion", reduce_motion)
	cfg.set_value("fx", "save_battery", save_battery)
	if cfg.save(config_path) != OK:
		push_warning("The settings could not be stored.")


# ---------------------------------------------------------------- time

func _process(delta: float) -> void:
	if _headless or forced:
		return
	if save_battery:
		# Half the pictures are half the work for the phone; the game itself runs on as before.
		_odd = not _odd
		RenderingServer.render_loop_enabled = _odd
	_advance(minf(delta, 0.1))


func tick(dt: float) -> void:
	if forced:
		_advance(dt)


func _advance(dt: float) -> void:
	var v := view()
	if v == null:
		return
	if v.rot != _rot:
		_rot = v.rot
		pool.clear()
	_clock += dt
	_screen_parts()
	ceremony.advance(dt)
	_run_glide(v, dt)
	_run_shake(v, dt)
	works.advance(v, dt)
	people.advance(v, dt)
	pool.advance(dt)
	ground.advance(dt)
	if _stage != null:
		_stage.veil = ceremony.veil
		_stage.advance(dt)


func _shake_now() -> float:
	return _shake * pow(_shake_left / _shake_time, 1.5) if _shake_left > 0.0 else 0.0


func _run_shake(v: WorldView, dt: float) -> void:
	if _shake_left <= 0.0:
		return
	_shake_left -= dt
	if _shake_left <= 0.0:
		_shake_left = 0.0
		v.shake = Vector2.ZERO
		return
	v.shake = Vector2(sin(_clock * 71.0) + 0.5 * sin(_clock * 113.0), cos(_clock * 83.0) + 0.5 * sin(_clock * 97.0)) * _shake_now() * 0.67


func _run_glide(v: WorldView, dt: float) -> void:
	if _glide_to.x < 0.0:
		return
	if ceremony.holds_camera() or not v.focus.is_equal_approx(_glide_last):
		_glide_to = Vector2(-1, -1)
		return
	_glide_t += dt
	v.set_focus(_glide_from.lerp(_glide_to, smoothstep(0.0, 1.0, _glide_t / _glide_time)))
	_glide_last = v.focus
	if _glide_t >= _glide_time:
		_glide_to = Vector2(-1, -1)


## Adds the banner to the HUD once it is there.
func _screen_parts() -> void:
	if _stage != null:
		return
	var hud := _hud()
	if hud == null or not hud.is_inside_tree() or hud.get("dialog") == null or hud.get("alerts") == null:
		return
	_stage = Stage.new(hud)
	_stage.skipped.connect(ceremony.skip)
	hud.add_child(_stage)
	# Dialogs stay on top.
	hud.move_child(_stage, hud.dialog.get_index())


# ---------------------------------------------------------------- shows

func _on_shipment(index: int) -> void:
	var progress := Sim.sys("progress")
	if not _seen() or progress.elevator() == null:
		return
	_screen_parts()
	# A show without a stage would lock the camera with no way to skip it.
	if _stage == null:
		return
	_glide_to = Vector2(-1, -1)
	var hud := _hud()
	if hud.has_method("touch_began"):
		hud.touch_began()
	ceremony.start(index, progress.elevator())


## One load of several: the next one follows, so the player is not taken to the tower.
func _on_cabin(index: int, part: int, parts: int) -> void:
	_quiet_show(Score.part_of(index, Defs.elevator, part, parts), "Cabin %d of %d" % [part + 1, parts],
		"%s left for the whole phrase" % ("One more is" if parts - part == 2 else "%d more are" % (parts - part - 1)), Tower.colour_of(index))


func _on_small(item: String, n: int) -> void:
	_quiet_show(Score.alone(item), "For orbit", Progress.count_item(item, n), Tower.colour_of(Instruments.TABLE[item]["family"]))


func _quiet_show(notes: Array, title: String, line: String, colour: Color) -> void:
	var progress := Sim.sys("progress")
	if not _seen() or progress.elevator() == null or ceremony.active():
		return
	_screen_parts()
	ceremony.start_quiet(notes, progress.elevator(), title, line, colour)


## The first of its kind: a ring at the bench, and one at the tower where the answer comes from.
func first_rings(at: Vector2, col: Color) -> void:
	if not _seen():
		return
	ground.add_ring(at, 0.0, 180.0, 1.4, Color(col, 0.8))
	var progress := Sim.sys("progress")
	var tower: Building = progress.elevator() if progress != null else null
	if tower != null:
		ground.add_ring(tower.centre(), 0.0, 260.0, 1.6, Color(col, 0.8))


func _on_section(index: int) -> void:
	var progress := Sim.sys("progress")
	if not _seen() or progress.elevator() == null or ceremony.active():
		return
	var at: Vector2 = progress.elevator().centre()
	var foot := view().cell_pos(at)
	ground.add_ring(at, 0.0, 330.0, 1.1, Color(1.0, 0.85, 0.7, 0.75))
	_ring_dust(foot, Color("e0a080"), 22, 300.0)
	var tall: float = progress.tower_height()
	for i in 26:
		pool.add(Pictures.SOFT, foot + Vector2(randf_range(-80, 80), -randf() * tall), Vector2(randf_range(-20, 20), randf_range(-70, -20)),
			randf_range(0.8, 1.8), Vector2(26, 8), Color(1.0, 0.92, 0.65), Vector2(0, 0.3), true)
	if view().is_cell_visible(at):
		shake(7.0, 0.7)
	_screen_parts()
	if _stage != null:
		var sections: int = progress.SECTIONS
		_stage.present(String(Defs.elevator[index]["name"]), "Section %d of %d stands" % [index + 1, sections], Tower.colour_of(index), 3.4, false)


func stage_show(title: String, line: String, colour: Color, seconds: float, cinema: bool) -> void:
	if _stage != null:
		_stage.present(title, line, colour, seconds, cinema)


func stage_hide() -> void:
	if _stage != null:
		_stage.dismiss()


func tower_height() -> float:
	var progress := Sim.sys("progress")
	return progress.tower_height() if progress != null and progress.has_method("tower_height") else 200.0


## The crew near the tower cheers. For the last shipment those not far away come over first.
func crowd(at: Vector2, seconds: float, gather: bool) -> void:
	people.cheer(at, seconds)
	var crew := Sim.sys("crew")
	if crew == null:
		return
	if crew.has_method("watch"):
		crew.watch(at, seconds)
	elif gather and crew.has_method("send_to"):
		var n := 0
		for a in crew.astronauts:
			if a.alive and a.state == "fine" and a.level == 0 and a.pos.distance_to(at) < 26.0:
				var spot := Vector2i((at + Vector2.from_angle(PI * 0.25 + (n + 1) / 2 * (0.42 if n % 2 == 0 else -0.42)) * 3.4).round())
				if World.walk(spot) == World.Walk.FREE:
					crew.send_to(a, spot)
				n += 1


## A cabin lifts off.
func launched(at: Vector2, first: bool, final: bool) -> void:
	var audio := Sim.sys("audio")
	if audio != null:
		if first:
			audio.sfx("launch")
			audio.sfx("cheer")
	var foot := view().cell_pos(at)
	ground.add_ring(at, 0.0, 300.0, 1.2, Color(1.0, 0.85, 0.7, 0.7))
	_ring_dust(foot + Vector2(0, 30), Color("e0a080"), 20 if first else 8, 260.0)
	shake((9.0 if final else 7.0) if first else 4.0, 2.0 if first else 0.9)


## A cabin that leaves beside the player's work: seen and felt only by who looks at the tower.
func launched_quietly(at: Vector2) -> void:
	var v := view()
	if not v.is_cell_visible(at):
		return
	var audio := Sim.sys("audio")
	if audio != null:
		audio.sfx("launch")
	ground.add_ring(at, 0.0, 220.0, 1.0, Color(1.0, 0.85, 0.7, 0.6))
	_ring_dust(v.cell_pos(at) + Vector2(0, 30), Color("e0a080"), 12, 200.0)
	shake(3.0, 0.8)


func firework(at: Vector2, col: Color) -> void:
	var big := 1.0 / view().zoom
	pool.add(Pictures.SOFT, at, Vector2.ZERO, 0.3, Vector2(260, 160) * big, Color(col.lightened(0.6), 0.9), Vector2.ZERO, true)
	for i in 26:
		var a := TAU * i / 26.0 + randf() * 0.1
		pool.add(Pictures.SPARK, at, Vector2.from_angle(a) * randf_range(170, 235) * big, randf_range(1.0, 1.4), Vector2(27, 13) * big, col, Vector2(70 * big, 1.5), true)
	for i in 14:
		pool.add(Pictures.SOFT, at, Vector2.from_angle(randf() * TAU) * randf_range(30, 140) * big, randf_range(1.0, 1.7), Vector2(30, 9) * big, col.lightened(0.35), Vector2(50 * big, 1.2), true)


func _ring_dust(at: Vector2, tone: Color, n: int, reach: float) -> void:
	for i in n:
		var a := TAU * i / n + randf() * 0.5
		pool.add(Pictures.CLOUD, at + Vector2(cos(a) * 14.0, sin(a) * 7.0), Vector2(cos(a), sin(a) * 0.5) * reach * randf_range(1.0, 1.7) - Vector2(0, 14), randf_range(0.5, 0.95),
			Vector2(reach * 0.14 + 6.0, reach * 0.3 + 14.0), Color(tone, 0.6), Vector2(0, 2.6))


func _sparkle(at: Vector2, col: Color, n: int) -> void:
	for i in n:
		pool.add(Pictures.SOFT, at + Vector2(randf_range(-26, 26), randf_range(-16, 16)), Vector2.from_angle(randf_range(-PI, 0.0)) * randf_range(30, 110), randf_range(0.5, 0.9), Vector2(20, 5), col, Vector2(60, 1.0), true)


# ---------------------------------------------------------------- the world

func _on_added(b: Building) -> void:
	if not b.built:
		_blueprints[b.id] = [World.tick, Engine.get_process_frames()]


func _on_changed(b: Building) -> void:
	if not b.built or not _blueprints.has(b.id):
		return
	var placed: Array = _blueprints[b.id]
	_blueprints.erase(b.id)
	# What is placed ready-made, such as the hub of a new colony, was not built by anybody.
	if not _seen() or placed == [World.tick, Engine.get_process_frames()]:
		return
	var v := view()
	if v.zoom < Works.NEAR or not v.is_cell_visible(b.centre()):
		return
	var small: bool = b.def["height"] != "tall"
	ground.add_ring(b.centre(), float(b.level), 46.0 * maxi(b.size().x, b.size().y) + (6.0 if small else 26.0), 0.55, Color(1.0, 0.88, 0.75, 0.4 if small else 0.75))
	if not small:
		burst(b.centre(), "pop")
	works.finished(b)


func _on_removed(b: Building) -> void:
	_blueprints.erase(b.id)
	if b.built and _seen() and view().zoom > Works.NEAR:
		burst(b.centre(), "dust")


func _on_reset() -> void:
	ceremony.abort()
	stage_hide()
	stop_shake()
	_glide_to = Vector2(-1, -1)
	_blueprints.clear()
	pool.clear()
	ground.clear()
	works.clear()
	people.clear()


func _on_loaded() -> void:
	for id in World.buildings:
		if not World.buildings[id].built:
			_blueprints[id] = []


func collect_draw(v: WorldView, out: Array) -> void:
	works.collect(v, out)
	people.collect(v, out)
	if not ground.empty():
		v.add_custom(out, Vector2.ZERO, 0.0, ground.paint.bind(v), -1400.0)
	if pool.count > 0:
		# Above the buildings, below the signs.
		v.add_custom(out, Vector2.ZERO, 0.0, pool.paint.bind(v.ambient), 4000.0)
