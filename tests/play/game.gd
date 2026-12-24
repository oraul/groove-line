extends "res://tests/play/player.gd"
## The order in which the scripted player goes through the game, one function per step.

var refinery: Building
var packer: Building
## When music went up: [seconds, what].
var music: Array = []
var section_one: float = -1.0
var coal_store: Building

const STEPS := ["landing", "first_machines", "moving_goods", "water", "shelter", "workbench", "shaping", "farming",
	"foundation", "instruments", "concrete", "power", "first_shipment", "steel", "assembly", "oil", "drums", "second_shipment"]


func _init(m: Node) -> void:
	super(m)
	progress.section_built.connect(func(i: int) -> void:
		if i == 0:
			section_one = Sim.time)
	progress.cabin_sent.connect(func(i: int, part: int, parts: int) -> void: _music("shipment %d, cabin %d of %d" % [i + 1, part + 1, parts]))
	progress.shipment_sent.connect(func(i: int) -> void: _music("shipment %d complete" % (i + 1)))
	progress.small_sent.connect(func(item: String, n: int) -> void: _music("small cabin: %d %s" % [n, item]))


func _music(what: String) -> void:
	music.append([Sim.time, what])
	if not quiet:
		print("  %7s  * %s" % [clock(), what])


## The longest time without music since the first section stood, in seconds.
func longest_silence() -> float:
	var longest := 0.0
	var from := section_one
	for m in music:
		longest = maxf(longest, m[0] - from)
		from = m[0]
	return longest


## Runs the steps from `from` up to and including `last`. Returns false when one gets stuck.
func play(from: String = STEPS[0], last: String = STEPS[-1]) -> bool:
	for i in range(STEPS.find(from), STEPS.find(last) + 1):
		call("_" + STEPS[i])
		if failed:
			return false
	return true


func _landing() -> void:
	buy("0.1", 1.0)
	var ore := deposit_cells("iron_ore")
	build("pallet", Vector2(ore[0]) + (hub.centre() - Vector2(ore[0])).limit_length(2.0), "", 0)
	mine("iron_ore", "dig_site")
	mine("iron_ore", "dig_site")
	buy("0.2", 240.0)


func _first_machines() -> void:
	for item in ["iron", "iron", "copper"]:
		var m := mine(item + "_ore")
		if failed:
			return
		join("smelter", item + "_ingot", m, m.centre() + (hub.centre() - m.centre()).limit_length(3.0), null, "belt", false)
	# Ingots lie next to the hub until there are belts.
	build("pallet", near_hub(0, -3))
	build("pallet", near_hub(1, -3))
	buy("0.3")


func _moving_goods() -> void:
	for b in World.of_class("machine", false):
		var m: Building = null
		for o in World.of_class("miner", false):
			if o.def_id == "miner" and (m == null or o.centre().distance_to(b.centre()) < m.centre().distance_to(b.centre())):
				m = o
		if failed or connect_up("belt", m, b).is_empty() or connect_up("belt", b, sink(b.centre())).is_empty():
			fail("no belt line through the smelter at %s" % b.cell)
			return
	build("crate", near_hub(-3, 1))
	buy("0.4")


func _water() -> void:
	pump = mine("water", "water_pump")
	if failed:
		return
	var still := join("still", "drinking_water", pump, pump.centre() + (hub.centre() - pump.centre()).limit_length(3.0), null, "pipe")
	if failed or connect_up("belt", still, sink(still.centre())).is_empty():
		fail("no belt from the still")
		return
	build("canteen", near_hub(0, 4))
	finish_building("pump, still and canteen")
	until("drinking water from the still", 120.0, func() -> bool:
		return World.of_class("canteen").any(func(b: Building) -> bool: return int(b.inv.get("drinking_water", 0)) > 0))
	buy("0.5")


func _shelter() -> void:
	build("landing_pad", near_hub(5, 4))
	build("habitat", near_hub(-4, 4))
	finish_building("habitat and landing pad")
	until("a new astronaut", 300.0, func() -> bool: return crew.living() >= 3)
	stage("a new astronaut has landed")
	buy("0.6")


func _workbench() -> void:
	build("workbench", near_hub(-3, -3), "hand_iron_rod")
	build("workbench", near_hub(3, -3), "hand_iron_plate")
	build("crate", near_hub(-3, -1))
	buy("1.1", 900.0)


func _shaping() -> void:
	line_of("iron_ore", [["smelter", "iron_ingot"], ["constructor", "iron_plate"]])
	finish_building("plate line")
	line_of("iron_ore", [["smelter", "iron_ingot"], ["constructor", "iron_rod"]])
	finish_building("rod line")
	line_of("copper_ore", [["smelter", "copper_ingot"], ["constructor", "copper_plate"]])
	finish_building("copper plate line")
	stage("lines for plates, rods and copper plates")
	buy("1.4", 900.0)


## Joins a building to the pump's water, from whichever pipe has room beside it.
func pipe_to(def_id: String, recipe: String) -> Building:
	if failed:
		return null
	var pipes: Array = World.of_class("pipe", false)
	pipes.push_front(pump)
	var away := (pump.centre() - hub.centre()).normalized()
	# Without a free cell all round it when the way is built up.
	for gap in [1, 0]:
		for shift in [Vector2.ZERO, away * 6.0, away.orthogonal() * 7.0, away.orthogonal() * -7.0]:
			for from in pipes:
				var s := _joint(def_id, from, from.centre() + shift, null, "pipe", gap)
				if not s.is_empty():
					var b := place(def_id, s[1], s[2], recipe)
					connect_up("pipe", from, b)
					return b
	return fail("no room for a %s that a pipe reaches" % def_id)


func _farming() -> void:
	pipe_to("crop_dome", "crops")
	pipe_to("kitchen", "meal")
	build("food_store", near_hub(3, 4))
	finish_building("dome and kitchen", 600.0)
	until("the first meal", 300.0, func() -> bool: return crew.supply("meal") > 0)
	stage("the first meal")


func _foundation() -> void:
	buy("1.2", 600.0)
	build("habitat", near_hub(-5, 8))
	line_of("iron_ore", [["smelter", "iron_ingot"], ["constructor", "iron_plate"]])
	buy("1.3", 600.0)
	build("elevator", near_hub(-9, -1))
	buy("1.5", 600.0)


func _instruments() -> void:
	build_fed("constructor", near_hub(6, -2), "tone_bar")
	build_fed("bell_foundry", near_hub(6, -6), "bell")
	build("habitat", near_hub(-5, 12))
	if main.args.has("music"):
		build("music_circle", near_hub(-9, 6))
	finish_building("bell foundry, elevator site and beds", 900.0)
	stage("bell foundry and elevator site stand")
	buy("2.1", 600.0)


func _concrete() -> void:
	line_of("limestone", [["constructor", "concrete"]])
	line_of("limestone", [["constructor", "concrete"]])
	# Bells and cymbals take more copper plates than one line makes.
	line_of("copper_ore", [["smelter", "copper_ingot"], ["constructor", "copper_plate"]])
	finish_building("concrete lines", 600.0)
	build_fed("bell_foundry", near_hub(6, -10), "chime_set")
	until("the first two bells", 600.0, func() -> bool: return have("bell", 2))
	buy("1.6", 900.0)
	build("container", near_hub(-4, -5))
	buy("2.6", 900.0)
	build_fed("bell_foundry", near_hub(10, -8), "cymbal")
	buy("2.2", 900.0)


## A coal miner with a generator of its own beside it.
func coal_power() -> Building:
	var coal := mine("coal")
	if failed:
		return null
	return join("coal_generator", "", coal, coal.centre() + (hub.centre() - coal.centre()).limit_length(4.0))


## Coal, a generator and poles that reach everything.
func _power() -> void:
	prospect("coal")
	var g := coal_power()
	coal_power()
	# What the milestones and foundries need comes to a store the crew can carry it from.
	coal_store = build("crate", near_hub(-2, -7))
	line_of("coal", [], coal_store)
	finish_building("generators and coal miners", 900.0)
	cover_with_poles(g)
	finish_building("power poles", 900.0)
	until("a grid that carries everything", 200.0, func() -> bool:
		var s: Dictionary = Sim.sys("power").summary()
		return s["gen"] > 0.0 and World.buildings.values().all(func(b: Building) -> bool: return b.powered))
	stage("power for every machine")


func _first_shipment() -> void:
	until("elevator section 1", 1200.0, func() -> bool: return section_one >= 0.0)
	stage("elevator section 1 stands")
	for b in World.of_class("machine"):
		if b.recipe == "bell" and have("bell", 16):
			machines.set_recipe(b, "cymbal")
	until("the first shipment", 1500.0, func() -> bool: return progress.section >= 1)
	stage("the first shipment is up")


func _steel() -> void:
	hold_elevator(true)
	build("locker", near_hub(3, 1))
	build_fed("constructor", near_hub(0, 6), "carry_frame")
	buy("2.3", 600.0)
	buy("2.5", 600.0)
	pipe_to("purifier", "drinking_water")
	buy("2.4", 600.0)
	buy("2.7", 600.0)
	lay_out_yard()
	# While there is room: the drums will need copper plates here.
	line_of("copper_ore", [["smelter", "copper_ingot"], ["constructor", "copper_plate"]], build("crate", yard.centre()))
	build("habitat", near_hub(8, 8))
	build("habitat", near_hub(12, 8))
	build("canteen", near_hub(-8, 2))
	buy("3.1", 900.0)
	# More hands by now: everyone does first what suits them.
	for a in crew.astronauts:
		crew.roles.choose(a, crew.roles.suggest(a))
	for i in 2:
		_steel_line()
	supply_yard("iron_ingot")
	coal_power()
	finish_building("foundries", 900.0)
	power_up()
	until("the first steel", 600.0, func() -> bool: return have("steel_ingot", 10))
	stage("the first steel")
	buy("3.2", 1200.0)


## A foundry with a belt for the iron and one for the coal, and a crate in the yard for the steel. Without room for
## either belt the crew carries that part.
func _steel_line() -> void:
	var made := line_of("iron_ore", [["smelter", "iron_ingot"], ["foundry", "steel_ingot"]], build("crate", yard.centre()))
	if failed:
		return
	var foundry: Building = made[-1]
	for spot in _miner_spots("coal", "miner", false).slice(0, 12):
		if not _try_line(spot, [], foundry, "miner").is_empty():
			return
	if not _givers("coal").any(func(b: Building) -> bool: return b.centre().distance_to(foundry.centre()) < crew.work.Reach.CELLS - 0.5):
		line_of("coal", [], build("crate", foundry.centre()))


## The crew brings the elevator parts only while nothing else needs them.
func hold_elevator(on: bool) -> void:
	for b in World.of_class("elevator"):
		if b.data.get("hold", false) != on:
			progress.do_action(b, "hold")


## Poles for whatever is new.
func power_up() -> void:
	if failed:
		return
	cover_with_poles(World.of_class("generator")[0])
	finish_building("more poles", 900.0)


func _assembly() -> void:
	supply_yard("iron_plate")
	build_fed("constructor", yard.centre(), "steel_plate")
	build_fed("constructor", yard.centre(), "steel_plate")
	finish_building("steel plate machine", 900.0)
	build_fed("assembler", yard.centre(), "steel_beam")
	build_fed("assembler", yard.centre(), "steel_beam")
	finish_building("assemblers", 1200.0)
	power_up()
	stage("assemblers for beams")
	buy("3.3", 900.0)
	build_fed("assembler", yard.centre(), "frame")
	coal_power()
	finish_building("the frame assembler", 900.0)
	power_up()
	buy("3.4", 900.0)
	buy("4.1", 1200.0)


## A well in the tar basin and a long pipe to a refinery beside the base.
func _oil() -> void:
	buy("4.2", 1800.0)
	stage("refinery known, digging the well")
	hold_elevator(false)
	var well := mine("crude_oil", "oil_well")
	if failed:
		return
	# The crew uncovers the way for the pipe by walking to the well.
	finish_building("the well", 1500.0)
	stage("the well stands")
	var way := (well.centre() - hub.centre()).normalized()
	refinery = null
	# Best in the yard, where the drums will be made. Belts may be in the way close to the base.
	var places: Array = [yard.centre()] + [16.0, 20.0, 25.0, 30.0].map(func(far: float) -> Vector2: return hub.centre() + way * far)
	for at in places:
		for s in spots("refinery", at, 9).slice(0, 25):
			var b := place("refinery", s[1], s[2], "plastic")
			if not connect_up("pipe", well, b).is_empty():
				refinery = b
				break
			World.remove(b, true)
		if refinery != null or failed:
			break
	if refinery == null:
		fail("no pipe from the well to the refinery")
		return
	if crew.work._drop_off("plastic", refinery.centre(), null, 1, 9.0) == null:
		build("crate", refinery.centre() + (hub.centre() - refinery.centre()).limit_length(4.0))
	finish_building("the well, its pipe and the refinery", 1500.0)
	power_up()
	until("the first plastic", 600.0, func() -> bool: return have("plastic", 4))
	stage("the first plastic")
	buy("4.3", 1200.0)


func _drums() -> void:
	var mid := yard.centre()
	supply_yard("copper_plate")
	finish_building("copper for the yard", 600.0)
	until("copper plates in the yard", 600.0, func() -> bool:
		return _givers("copper_plate").any(func(b: Building) -> bool: return b.centre().distance_to(mid) < 9.0))
	build_fed("refinery", mid, "membrane")
	build_fed("assembler", mid, "shell")
	build_fed("drum_workshop", mid, "drum")
	build_fed("constructor", mid, "plastic_hoop")
	build_fed("constructor", mid, "copper_disc")
	build_fed("drum_workshop", mid, "tambourine")
	build_fed("drum_workshop", mid, "drum")
	packer = build_fed("packing_station", mid, "drum_kit")
	finish_building("drum workshops", 1200.0)
	power_up()
	stage("drum workshops stand")


func _second_shipment() -> void:
	until("elevator section 2", 2400.0, func() -> bool: return progress.section > 1 or progress.stage == "ship")
	stage("elevator section 2 stands")
	until("the second shipment", 2400.0, func() -> bool:
		_enough_kits()
		return progress.section >= 2)
	stage("the second shipment is up")
	if not quiet:
		print("  %s; %d carry frames worn" % [crew.roles.count_text(), crew.astronauts.filter(func(a: Object) -> bool: return a.gear.has("pack")).size()])


## Drums go into the shipment themselves once there are kits for all of its cabins.
func _enough_kits() -> void:
	if packer == null or progress.section != 1:
		return
	var left := 0
	for k in range(progress.cabin, 3):
		left += int(progress.load_of(Defs.elevator[1], k).get("drum_kit", 0))
	var got: int = World.stock("drum_kit") + int(packer.outbuf.get("drum_kit", 0)) + int(World.of_class("elevator")[0].inv.get("drum_kit", 0))
	if got >= left:
		World.remove(packer, true)
		packer = null
