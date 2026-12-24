extends RefCounted
## A working base under a chosen sky. --part=0..1 sets the time of day (0.3 noon, 0.66 dusk, 0.85 night).
## --storm=SECONDS shows a storm that began that long ago, --way=0..7 where it comes from, --meteor=1 sends
## a meteor down in view, --flash=1 holds a flash of lightning, --lamps=N puts up N lamps. --until, --turn, --zoom, --at and --show as in play_base.gd.

const PlayBase := preload("res://tests/scenarios/play_base.gd")


func setup(main: Node) -> void:
	PlayBase.new().setup(main)
	var weather := Sim.sys("weather")
	# Two days on, clear of the storms and showers on the calendar.
	Sim.time += 2.0 * Sim.DAY
	set_part(float(main.args.get("part", "0.3")))
	main.hud.alerts.clear()
	Sim.sys("coach").fold(true)
	if main.args.has("storm"):
		weather.force_storm(-float(main.args["storm"]), 80.0, int(main.args.get("way", "2")))
	for i in int(main.args.get("lamps", "0")):
		for n in 40:
			var c := World.start_cell + Vector2i(hash(i * 40 + n) % 17 - 6, hash(i * 77 + n * 5) % 17 - 6)
			if World.place("lamp", c, 0, 0, true) != null:
				break
	if main.args.has("meteor"):
		Sim.step(1)
		var c: Vector2i = weather.force_meteor(int(main.args["meteor"]))
		World.reveal(c, 9.0)
		main.view.set_focus(Vector2(c))
	if main.args.has("flash"):
		await main.get_tree().create_timer(0.5).timeout
		weather._sky._flash_left = weather._sky.FLASH_TIME * 0.88
		weather._sky._process(0.0)
		weather._sky.set_process(false)


## Moves the clock to a time of the same day, without the weather noticing the jump.
static func set_part(part: float) -> void:
	Sim.time = (floorf(Sim.time / Sim.DAY) + part) * Sim.DAY
	Sim.sys("weather")._last = -1.0
