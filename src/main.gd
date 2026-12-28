extends Node
## Entry point. Creates the systems, the map view and the HUD, starts or loads a game, and runs
## the command-line hooks used for tests and screenshots.
##
## Command line (after `--`):
##   --test=NAME        run res://tests/NAME.gd (a script with `func run(main) -> bool`, may await), then quit
##   --shot=PATH        save a PNG of the screen to PATH, then quit
##   --after=SECONDS    how long to let the game run before the shot (default 1.5)
##   --scenario=NAME    run res://tests/scenarios/NAME.gd (`func setup(main) -> void`) before the shot
##   --seed=N           world seed (default 1)
##   --fresh            ignore any saved game

const AUTOSAVE_EVERY := 60.0
const SAVE_PATH := "user://groove_line_save.json"
## Systems are optional: any file that exists is loaded. [name, script path, order]
const SYSTEMS := [
	["mapgen", "res://src/systems/mapgen.gd", 5],
	["explore", "res://src/systems/explore.gd", 10],
	["power", "res://src/systems/power.gd", 20],
	["machines", "res://src/systems/machines.gd", 30],
	["belts", "res://src/systems/belts.gd", 40],
	["pipes", "res://src/systems/pipes.gd", 45],
	["crew", "res://src/systems/crew.gd", 50],
	["storage", "res://src/systems/storage.gd", 58],
	["tickets", "res://src/systems/tickets.gd", 58],
	["progress", "res://src/systems/progress.gd", 60],
	["trains", "res://src/systems/trains.gd", 70],
	["stats", "res://src/systems/stats.gd", 59],
	["audio", "res://src/systems/audio.gd", 80],
	["band", "res://src/systems/band.gd", 82],
	["weather", "res://src/systems/weather.gd", 7],
	["finds", "res://src/systems/finds.gd", 12],
	["events", "res://src/systems/events.gd", 85],
	["firsts", "res://src/systems/firsts.gd", 87],
	["fx", "res://src/systems/fx.gd", 88],
	["coach", "res://src/systems/coach.gd", 90],
]

var view: WorldView
var hud: Control
var args: Dictionary = {}
var _autosave: float = 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Sim.set("main", self)
	var holder := Node.new()
	holder.name = "Systems"
	add_child(holder)
	for s in SYSTEMS:
		if ResourceLoader.exists(s[1]):
			var node: Node = load(s[1]).new()
			node.name = s[0]
			holder.add_child(node)
			Sim.register(s[0], node, s[2])
	view = WorldView.new()
	view.name = "WorldView"
	add_child(view)
	var testing := args.has("test") or args.has("shot")
	if testing or args.has("fresh") or not load_game():
		new_game(int(args.get("seed", "1")))
	if ResourceLoader.exists("res://src/ui/hud.gd"):
		var layer := CanvasLayer.new()
		layer.name = "UI"
		add_child(layer)
		hud = load("res://src/ui/hud.gd").new()
		hud.set("view", view)
		hud.set("main", self)
		layer.add_child(hud)
	Sim.running = true
	if args.has("test"):
		_run_test.call_deferred()
	elif args.has("shot"):
		_run_shot.call_deferred()


## Starts a new colony.
func new_game(new_seed: int) -> void:
	World.reset(new_seed)
	Sim.time = 0.0
	var mapgen := Sim.sys("mapgen")
	if mapgen != null:
		mapgen.generate(new_seed)
	else:
		_flat_map()
	Sim.call_all("new_game")
	if Sim.sys("progress") == null:
		for id in Defs.buildings:
			World.unlocked_buildings[id] = true
		for id in Defs.recipes:
			World.unlocked_recipes[id] = true
		if Defs.buildings.has("hub") and World.of_class("hub").is_empty():
			World.place("hub", World.start_cell, 0, 0, true)
	view.reload()
	view.set_focus(Vector2(World.start_cell))


## A plain map for when no map generator is present.
func _flat_map() -> void:
	World.seen.fill(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = World.seed_value
	var kinds := ["iron_ore", "copper_ore", "limestone"]
	for i in 9:
		var c := World.start_cell + Vector2i(rng.randi_range(-12, 12), rng.randi_range(-12, 12))
		if Vector2(c - World.start_cell).length() < 4.0:
			continue
		for dy in 2:
			for dx in 2:
				World.deposits[c + Vector2i(dx, dy)] = {"item": kinds[i % 3], "quality": 1, "found": true, "quality_known": true}


func save_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	var d := World.save_dict()
	d["view"] = {"focus": [view.focus.x, view.focus.y], "zoom": view.zoom, "rot": view.rot}
	f.store_string(JSON.stringify(d))
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY or not World.load_dict(parsed):
		return false
	view.reload()
	var v: Dictionary = parsed.get("view", {})
	view.set_focus(Vector2(v["focus"][0], v["focus"][1]) if v.has("focus") else Vector2(World.start_cell))
	view.set_zoom(float(v.get("zoom", 0.8)))
	view.rot = int(v.get("rot", 0))
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func _process(delta: float) -> void:
	if args.has("test") or args.has("shot"):
		return
	_autosave += delta
	if _autosave > AUTOSAVE_EVERY:
		autosave()


## Saves without being asked: now and then, on pause, in the menu and when the game loses the focus.
func autosave() -> void:
	_autosave = 0.0
	if view != null and not (args.has("test") or args.has("shot")):
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		autosave()


func _run_test() -> void:
	var path := "res://tests/%s.gd" % args["test"]
	var ok := false
	if ResourceLoader.exists(path):
		var t: Object = load(path).new()
		ok = await t.run(self)
	else:
		printerr("No such test: ", path)
	print("TEST %s %s" % [args["test"], "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)


func _run_shot() -> void:
	if args.has("scenario"):
		var s: Object = load("res://tests/scenarios/%s.gd" % args["scenario"]).new()
		await s.setup(self)
	await get_tree().create_timer(float(args.get("after", "1.5"))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args["shot"])
	print("SHOT ", args["shot"])
	get_tree().quit(0)
