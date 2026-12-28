extends RefCounted
## A player who knows nothing and does exactly what the coach says, through the HUD: opens what "Show me"
## opens, takes the piece it names, taps the ends it marks, picks the recipe it asks for. From a new game until the
## first meal is cooked and the first shipment has gone up. It fails when a step cannot be carried out, when the
## coach asks for something without naming it or keeps changing its mind, and when anyone collapses.
## Arguments: --seeds=1,2,3 --verbose

const LIMIT := 110.0 * 60.0
## Seconds a player needs to read a card and do what it says.
const THINK := 4
## A step that can be done is done over and over this long before the bot gives up on it.
const PATIENCE := 420.0

var fails: int = 0
var main: Node
var hud: Control
var coach: Node
var crew: Node
var verbose: bool = false
var step: Dictionary = {}
var shipped: float = -1.0
var fed: float = -1.0
## "id time" of every milestone.
var reached_at: Array = []


func fail(what: String) -> void:
	fails += 1
	printerr("  FAIL at %s: %s | step %s: %s | %s | %s" % [_clock(Sim.time), what, step.get("id", ""), step.get("title", ""), step.get("text", ""), step.get("hint", "")])


static func _clock(t: float) -> String:
	return "never" if t < 0.0 else "%d:%02d" % [int(t) / 60, int(t) % 60]


func run(m: Node) -> bool:
	main = m
	hud = m.hud
	coach = Sim.sys("coach")
	crew = Sim.sys("crew")
	verbose = m.args.has("verbose")
	Sim.running = false
	var sent := func(_i: int) -> void:
		if shipped < 0.0:
			shipped = Sim.time
	Sim.sys("progress").shipment_sent.connect(sent)
	var reached := func(id: String) -> void: reached_at.append("%s %s" % [id, _clock(Sim.time)])
	Sim.sys("progress").milestone_bought.connect(reached)
	var ok := true
	for s in String(m.args.get("seeds", "1,2,3")).split(","):
		fails = 0
		reached_at.clear()
		_play(int(s))
		print("  seed %s: first meal %s, first shipment %s, %d people, %s" % [s, _clock(fed), _clock(shipped), crew.living(), "ok" if fails == 0 else "failed"])
		print("    milestones: ", ", ".join(reached_at))
		ok = ok and fails == 0
	Sim.sys("progress").shipment_sent.disconnect(sent)
	Sim.sys("progress").milestone_bought.disconnect(reached)
	return ok


func _play(map_seed: int) -> void:
	main.new_game(map_seed)
	crew.auto_choose = false
	shipped = -1.0
	fed = -1.0
	var last := ""
	var since := 0.0
	var trail: Array = []
	while (fed < 0.0 or shipped < 0.0) and fails == 0:
		if Sim.time > LIMIT:
			fail("it takes too long")
			return
		step = coach.current()
		if step["id"] != last:
			last = step["id"]
			since = Sim.time
			if verbose:
				print("  %s %s%s | %s | %s | %s | %s" % [_clock(Sim.time), "" if step["act"] else "(wait) ", step["id"], step["title"], step["text"], step["hint"], step.get("tower", "")])
				print("      %d people, %s %s" % [crew.living(), [crew.supply("drinking_water"), crew.supply("meal"), crew.supply("ration")], crew.arrival_block()])
				print("      ", " | ".join(crew.astronauts.map(func(a: Object) -> String: return a.job_text)))
			_named()
			# The same problem with another machine or store is something new, and a wait under the same title is not.
			trail.append([Sim.time, step["title"] if not step["act"] else ("%s at %s" % [last, step["target_cell"]] if step["building"] != 0 or last == "storage_full" else last)])
			_steady(trail)
		if not crew.candidates.is_empty():
			crew.choose_candidate(0)
		if step["act"]:
			_do()
			if Sim.time - since > PATIENCE:
				fail("the same thing is asked for %d seconds" % PATIENCE)
		_wait(THINK)


func _wait(seconds: int) -> void:
	for i in seconds:
		Sim.step(10)
		if fed < 0.0 and World.stock("meal") > 0:
			fed = Sim.time
		for a in crew.astronauts:
			if a.state == "collapsed" or not a.alive:
				fail("%s has collapsed" % a.name)
				return


## Whatever is asked for has a name.
func _named() -> void:
	var words: String = step["title"] + " " + step["text"]
	if words.contains("what to make") or words.contains("what the ") and step["id"].begins_with("recipe"):
		fail("it does not say what to choose")


## Going to and fro between the same two things within moments.
func _steady(trail: Array) -> void:
	var n := trail.size()
	if n < 5:
		return
	if trail[n - 1][1] == trail[n - 2][1]:
		trail.pop_back()
	elif trail[n - 1][1] == trail[n - 3][1] and trail[n - 3][1] == trail[n - 5][1] and trail[n - 2][1] == trail[n - 4][1] \
			and trail[n - 1][0] - trail[n - 5][0] < 40.0:
		fail("it changes its mind all the time: %s and %s" % [trail[n - 1][1], trail[n - 2][1]])


func _do() -> void:
	if hud.sheet != null:
		hud.close_sheet()
	if hud.tool != null:
		hud.end_tool()
	hud.clear_selection()
	if not coach.can_show():
		fail("there is nothing to show")
		return
	coach.show_me()
	var id: String = step["id"]
	if step["sheet"] == "build":
		_build()
	elif step.get("lift", false):
		if hud.tool == null or hud.tool_confirm() == 0:
			fail("it cannot be moved: %s" % ("" if hud.tool == null else hud.tool.status()[0]))
	elif step["sheet"] == "goals":
		if id.begins_with("start:") and not Sim.sys("progress").collect(id.trim_prefix("start:")):
			fail("Start does not work")
	elif step["sheet"] == "scan":
		if not Sim.sys("explore").scannable().has(step["item"]):
			fail("it cannot be scanned for")
			return
		Sim.sys("explore").scan(crew.astronauts[0], step["item"])
	elif step["building"] != 0 and step["item"] != "":
		_choose()
	elif step["text"].contains("then Go here"):
		crew.send_to(crew.astronauts[0], step["target_cell"])
	elif step["text"].contains("Use Remove on") and World.object_at(step["target_cell"]) != null:
		World.mark_remove(World.object_at(step["target_cell"]))
	elif step["sheet"] == "":
		fail("the bot does not know how to do this")
	if hud.sheet != null:
		hud.close_sheet()


func _build() -> void:
	var piece: String = step["def_id"]
	if hud.sheet_name != "build" or not World.is_unlocked(piece) or hud.sheet.card_of(piece) == null:
		fail("the piece is not in Build")
		return
	hud.close_sheet()
	hud.start_tool(piece)
	if step["ends"].size() == 2:
		for e in step["ends"]:
			hud.tool_tap(e)
	elif step["target_cell"].x >= 0:
		hud.tool_move(Iso.centre(step["target_cell"], Defs.buildings[piece]["size"], 0))
	if hud.tool == null or not hud.tool.can_confirm():
		fail("it cannot be placed: %s" % ("" if hud.tool == null else hud.tool.status()[0]))
		return
	hud.tool_confirm()
	hud.end_tool()


func _choose() -> void:
	var card: Control = hud.card
	if card.building == null or card.building.id != step["building"] or not card._choosing:
		fail("the list of recipes is not open")
		return
	for r in card.recipe_ids(card.building):
		if Defs.recipes[r]["out"].has(step["item"]):
			card.choose_recipe(r)
			return
	fail("it cannot make that")
