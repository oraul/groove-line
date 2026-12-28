extends RefCounted
## Checks the content tables: every reference exists, every machine can take its recipes, and the whole
## game can be played from landing to the last shipment without a part that cannot be made yet.

const Content := preload("res://src/data/content.gd")
const Gear := preload("res://src/data/gear.gd")
const Tokens := preload("res://src/view/tokens.gd")
const Instruments := preload("res://src/data/instruments.gd")
const Progress := preload("res://src/systems/progress.gd")
const Score := preload("res://src/systems/audio/score.gd")
## Other ways to make something; ratios and work are counted with the usual one, and keys for the electric
## instruments and the organ are plastic by then.
const OTHER_WAYS := ["hand_iron_plate", "hand_iron_rod", "cured_membrane", "plastic_key", "hearty_meal"]
const PLASTIC_KEYS := ["electric_piano", "synthesizer", "organ"]
const MOST_UGLY := 5
const LEAST_MUSIC := 0.25
## Classes the owning system draws itself.
const SELF_DRAWN := ["pile", "belt", "splitter", "merger", "smart_splitter", "belt_bridge", "underground", "belt_lift", "pipe", "valve", "track", "cable", "pole", "switch"]
## Params each class cannot work without.
const CLASS_PARAMS := {
	"hub": [], "pile": [], "storage": [], "elevator": [], "miner": ["rate"], "machine": [], "generator": ["fuel"], "battery": ["store"],
	"pole": [], "switch": [], "cable": [], "belt": ["speed"], "splitter": [], "merger": [], "smart_splitter": [],
	"belt_bridge": [], "underground": ["range"], "belt_lift": [], "pipe": [], "valve": [], "tank": [], "foundation": [],
	"platform": ["level"], "stairs": [], "walkway": [], "deco": [], "habitat": ["beds"], "canteen": ["stores", "accept"],
	"medbay": ["beds"], "landing_pad": [], "dish": ["radius"], "radar": ["radius"], "station": [], "track": [], "rover_bay": [],
	"music_spot": ["players", "radius"],
}
## Most inputs a recipe of a machine group may have.
const MAX_INPUTS := {"smelter": 1, "workbench": 1, "constructor": 1, "foundry": 2, "assembler": 2, "refinery": 2, "manufacturer": 4}
const FLAGS := {"scanner": "0.2", "power_grid": "2.2", "map_canyons": "2.7", "map_tar": "3.3", "rescue": "3.6",
	"better_meals": "4.6", "map_frost": "5.7", "map_highlands": "6.5"}
## The flag that opens each biome.
const BIOME_FLAGS := ["", "map_canyons", "map_tar", "map_frost", "map_highlands"]
const PER_TIER := [6, 6, 7, 6, 7, 7, 6, 6, 3]
const FIXED_ITEMS := ["iron_ore", "copper_ore", "limestone", "coal", "sulfur", "bauxite", "tin_ore", "quartz", "crude_oil",
	"water", "wood", "crops", "ration", "meal", "drinking_water"]

var fails: int = 0
var done: Dictionary = {}       # milestones bought in the playthrough
var shipped: int = 0            # elevator entries shipped in the playthrough
var item_tier: Dictionary = {}  # item -> tier in which it can first be made


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(_main: Node) -> bool:
	# Other tests may add their own pieces to Defs, so this one reads the tables straight from the source.
	_items()
	_recipes()
	_buildings()
	_milestones()
	_elevator()
	_instruments()
	_ratios()
	_music_share()
	_biomes()
	if fails == 0:
		_playthrough()
	return fails == 0


func _refs(d: Dictionary, where: String) -> void:
	for k in d:
		check(Defs.items.has(k), "%s uses unknown item '%s'" % [where, k])
		check(int(d[k]) > 0, "%s asks for %s of '%s'" % [where, d[k], k])


func _no_fluids(d: Dictionary, where: String) -> void:
	for k in d:
		check(not Defs.items.get(k, {}).get("fluid", false), "%s asks for the fluid '%s', which crews cannot carry as a part" % [where, k])


func _items() -> void:
	for id in FIXED_ITEMS:
		check(Defs.items.has(id), "fixed item '%s' is missing" % id)
	var ids: Array = Content.items().keys()
	for i in ids.size():
		var a: Dictionary = Defs.items[ids[i]]
		check((Tokens.GOODS + Tokens.instruments() + Tokens.CASES.keys()).has(a["shape"]), "item '%s' has unknown shape '%s'" % [ids[i], a["shape"]])
		for j in range(i + 1, ids.size()):
			var b: Dictionary = Defs.items[ids[j]]
			check(a["name"] != b["name"], "items '%s' and '%s' share a name" % [ids[i], ids[j]])
			if a["shape"] == b["shape"]:
				var ca: Color = a["color"]
				var cb: Color = b["color"]
				var gap := Vector3(ca.r - cb.r, ca.g - cb.g, ca.b - cb.b).length()
				check(gap > 0.12, "items '%s' and '%s' look the same (colour gap %.2f)" % [ids[i], ids[j], gap])
	var used := {}
	for r in Content.recipes().values():
		used.merge(r["in"])
	for table in [Content.buildings(), Content.milestones(), Content.elevator()]:
		for e in (table.values() if table is Dictionary else table):
			used.merge(e.get("cost", {}))
			used.merge(e.get("ship", {}))
			for f in e.get("params", {}).get("fuel", {}):
				used[f] = 1
	for id in ids:
		check(used.has(id) or id in ["ration", "meal", "drinking_water"] or Gear.ALL.has(id), "item '%s' has no use" % id)


func _recipes() -> void:
	var recipes := Content.recipes()
	for id in recipes:
		var r: Dictionary = recipes[id]
		_refs(r["in"], "recipe '%s'" % id)
		_refs(r["out"], "recipe '%s'" % id)
		check(not r["in"].is_empty() and not r["out"].is_empty(), "recipe '%s' needs inputs and outputs" % id)
		check(r["in"].size() <= mini(4, int(MAX_INPUTS.get(r["machine"], 4))), "recipe '%s' has too many inputs for a %s" % [id, r["machine"]])
		check(float(r["time"]) > 0.0, "recipe '%s' takes no time" % id)
		if r["machine"] == "manufacturer":
			check(r["in"].size() >= 3, "recipe '%s' is too simple for a manufacturer" % id)
		var hosts := 0
		for bid in Content.buildings():
			var b: Dictionary = Defs.buildings[bid]
			if b.get("machine", "") != r["machine"]:
				continue
			hosts += 1
			for io in ["in", "out"]:
				for kind in ["belt", "pipe"]:
					var need := 0
					for k in r[io]:
						if (kind == "pipe") == bool(Defs.items.get(k, {}).get("fluid", false)):
							need += 1
					var have := 0
					for p in b["ports"]:
						if p["io"] == io and p["kind"] == kind:
							have += 1
					check(have >= need, "'%s' has %d %s %s ports but recipe '%s' needs %d" % [bid, have, kind, io, id, need])
		check(hosts > 0, "recipe '%s' needs a '%s' but no building is one" % [id, r["machine"]])


func _buildings() -> void:
	var buildings := Content.buildings()
	for id in ["hub", "elevator", "landing_pad", "crate", "miner", "smelter", "belt", "foundation"]:
		check(buildings.has(id), "fixed building '%s' is missing" % id)
	check(Defs.buildings["elevator"]["size"] == Vector2i(3, 3), "the elevator is 3x3")
	var looks := {}
	for id in buildings:
		var b: Dictionary = Defs.buildings[id]
		var c: String = b["class"]
		check(CLASS_PARAMS.has(c), "building '%s' has unknown class '%s'" % [id, c])
		for p in CLASS_PARAMS.get(c, []):
			check(b["params"].has(p), "building '%s' (%s) needs params.%s" % [id, c, p])
		check(Defs.CATEGORIES.has(b["category"]), "building '%s' has unknown category '%s'" % [id, b["category"]])
		check(["floor", "low", "tall", "buried"].has(b["height"]), "building '%s' has unknown height '%s'" % [id, b["height"]])
		check(String(b.get("desc", "")).ends_with("."), "building '%s' needs a description" % id)
		_refs(b["cost"], "building '%s'" % id)
		_no_fluids(b["cost"], "building '%s'" % id)
		if c == "machine":
			check(not Defs.recipes_for(b.get("machine", "")).is_empty(), "machine '%s' has no recipe" % id)
		if c == "miner":
			_miner(id, b)
		if ["storage", "tank", "canteen"].has(c):
			check(int(b.get("capacity", 0)) > 0, "building '%s' needs a capacity" % id)
		if c == "generator":
			check(float(b.get("gen", 0)) > 0.0, "generator '%s' makes no power" % id)
			_refs(b["params"].get("fuel", {}), "generator '%s'" % id)
		if SELF_DRAWN.has(c) or id == "pallet":
			check(b["sprite"] == "", "'%s' is drawn by its system and must not have a sprite" % id)
		else:
			check(Art.has(b["sprite"]), "building '%s' uses unknown sprite '%s'" % [id, b["sprite"]])
			var look := "%s %s %.2f %s" % [b["sprite"], b.get("tint", Color.WHITE).to_html(), b.get("sprite_scale", 1.0), b["size"]]
			check(not looks.has(look), "buildings '%s' and '%s' look the same" % [id, looks.get(look, "")])
			looks[look] = id
		var sides := {}
		for p in b["ports"]:
			var cell: Vector2i = p["cell"]
			var to: Vector2i = cell + Iso.DIRS[p["dir"]]
			var box := Rect2i(Vector2i.ZERO, b["size"])
			check(box.has_point(cell), "'%s' has a port outside its footprint" % id)
			check(not box.has_point(to), "'%s' has a port facing its own middle" % id)
			check(["belt", "pipe"].has(p["kind"]) and ["in", "out"].has(p["io"]), "'%s' has a port of unknown kind" % id)
			var side := "%s/%d" % [cell, p["dir"]]
			check(not sides.has(side), "'%s' has two ports on the same side of a cell" % id)
			sides[side] = true


func _miner(id: String, b: Dictionary) -> void:
	check(b.has("needs_deposit") and not b["needs_deposit"].is_empty(), "miner '%s' needs a list of deposits" % id)
	var kinds := {}
	for item in b.get("needs_deposit", []):
		check(Defs.items.has(item), "miner '%s' digs unknown item '%s'" % [id, item])
		kinds["pipe" if Defs.items.get(item, {}).get("fluid", false) else "belt"] = true
	check(kinds.size() == 1, "miner '%s' mixes solids and fluids" % id)
	var outs := 0
	for p in b["ports"]:
		if p["io"] == "out" and kinds.has(p["kind"]):
			outs += 1
	check(outs > 0, "miner '%s' has no matching out port" % id)


func _milestones() -> void:
	var ms := Content.milestones()
	var counts := [0, 0, 0, 0, 0, 0, 0, 0, 0]
	var by_building := {}
	var by_recipe := {}
	var by_flag := {}
	for id in ms:
		var m: Dictionary = ms[id]
		counts[m["tier"]] += 1
		check(String(m["desc"]).ends_with("."), "milestone %s needs a description" % id)
		_refs(m["cost"], "milestone %s" % id)
		_no_fluids(m["cost"], "milestone %s" % id)
		for b in m["buildings"]:
			check(Content.buildings().has(b), "milestone %s unlocks unknown building '%s'" % [id, b])
			check(not by_building.has(b), "building '%s' is unlocked by both %s and %s" % [b, by_building.get(b, ""), id])
			by_building[b] = id
		for r in m["recipes"]:
			check(Content.recipes().has(r), "milestone %s unlocks unknown recipe '%s'" % [id, r])
			check(not by_recipe.has(r), "recipe '%s' is unlocked by both %s and %s" % [r, by_recipe.get(r, ""), id])
			by_recipe[r] = id
		for f in m["flags"]:
			by_flag[f] = id
	check(counts == PER_TIER, "milestones per tier are %s, expected %s" % [counts, PER_TIER])
	check(by_flag == FLAGS, "flags are set at %s, expected %s" % [by_flag, FLAGS])
	for b in Content.buildings():
		# The crew system unlocks the memorial when someone has died.
		check(by_building.has(b) or b in ["hub", "memorial", "loose_pile"] or Defs.buildings[b].get("retired", false), "building '%s' is never unlocked" % b)
	for r in Content.recipes():
		check(by_recipe.has(r), "recipe '%s' is never unlocked" % r)
	var tiers := Content.tiers()
	var gates: Array = []
	for t in tiers:
		gates.append(t["sections"])
	check(gates == [0, 0, 0, 1, 1, 2, 3, 4, 5], "tier gates are %s" % [gates])


func _elevator() -> void:
	var el := Content.elevator()
	check(el.size() == 7, "the elevator has five sections, a rehearsal and a final shipment")
	for i in el.size():
		var e: Dictionary = el[i]
		_refs(e["cost"], "elevator '%s'" % e["name"])
		_refs(e["ship"], "elevator '%s'" % e["name"])
		_no_fluids(e["cost"], "elevator '%s'" % e["name"])
		check(e["cost"].is_empty() == (i >= 5), "elevator '%s' has the wrong kind of cost" % e["name"])
		check(not e["ship"].is_empty(), "elevator '%s' ships nothing" % e["name"])
		if i >= 5:
			check(Content.milestones().has(e.get("milestone", "")), "elevator '%s' needs its milestone" % e["name"])
		var beats := 0.0
		for n in e["phrase"]:
			beats += float(n[1])
			check([0, 2, 4, 5, 7, 9, 11].has(int(n[0]) % 12), "elevator '%s' has a note outside C major" % e["name"])
		check(is_equal_approx(beats, 16.0), "the phrase of '%s' lasts %s beats, expected 16" % [e["name"], beats])
		check(e["phrase"].size() >= 8 and e["phrase"].size() <= 16, "the phrase of '%s' needs 8 to 16 notes" % e["name"])


## Every instrument has notes of its own and goes up somewhere, and all of them play in the final shipment.
func _instruments() -> void:
	var makers := _makers()
	var final := {}
	_unpack(Content.elevator()[-1]["ship"], final)
	for id in Content.items():
		check(Art.is_instrument(id) == Instruments.has(id), "the drawing and the table agree whether '%s' is an instrument" % id)
	for id in Instruments.TABLE:
		var about: Dictionary = Instruments.TABLE[id]
		check(Content.items().has(id) and makers.has(id), "instrument '%s' cannot be made" % id)
		check(final.has(id), "instrument '%s' does not play in the final shipment" % id)
		check(Score.INSTRUMENTS.has(about["inst"]) and ResourceLoader.exists("res://assets/audio/%s.wav" % about["inst"]), "instrument '%s' has no sound" % id)
		check(int(about["ask"]) > 0 and String(about["thanks"][1]).ends_with("."), "orbit can ask for '%s'" % id)
		for n in Score.alone(id):
			var base := int(Score.INSTRUMENTS[n["inst"]]["base"])
			check(base == 0 or absi(int(n["midi"]) - base) <= 12, "'%s' stays within an octave of its sample" % id)
			check(base == 0 or [0, 2, 4, 5, 7, 9, 11].has(int(n["midi"]) % 12), "'%s' plays in C major" % id)
	for e in Content.elevator():
		var sum := {}
		for k in Progress.cabins_of(e):
			var load := Progress.load_of(e, k)
			check(not load.is_empty(), "every cabin of '%s' takes something" % e["name"])
			for item in load:
				sum[item] = int(sum.get(item, 0)) + int(load[item])
		check(sum == e["ship"], "the cabins of '%s' add up to its order" % e["name"])


## Item -> id of the recipe that usually makes it.
func _makers() -> Dictionary:
	var out := {}
	var recipes := Content.recipes()
	for id in recipes:
		if not OTHER_WAYS.has(id):
			for item in recipes[id]["out"]:
				out[item] = id
	return out


## What is inside sets, down to the single instruments.
func _unpack(d: Dictionary, into: Dictionary) -> void:
	for item in d:
		into[item] = true
		var r: Dictionary = Content.recipes().get(item, {})
		if r.get("machine", "") == "packing_station":
			_unpack(r["in"], into)


## Makers per user for every part made by a machine. A ratio is easy when it is 1:n, n:1 or has no number above 4.
func _ratios() -> void:
	var recipes := Content.recipes()
	var makers := _makers()
	var ugly: Array = []
	var all := 0
	for id in recipes:
		for item in recipes[id]["in"]:
			if not makers.has(item):
				continue
			all += 1
			var way: String = "plastic_key" if item == "key" and PLASTIC_KEYS.has(id) else makers[item]
			# Times are whole tenths, so this stays exact.
			var p := roundi(int(recipes[id]["in"][item]) * float(recipes[way]["time"]) * 10.0)
			var q := roundi(int(recipes[way]["out"][item]) * float(recipes[id]["time"]) * 10.0)
			var g := _divisor(p, q)
			p /= g
			q /= g
			if p != 1 and q != 1 and maxi(p, q) > 4:
				ugly.append("%s for %s %d:%d" % [item, id, p, q])
	print("  %d of %d ratios are ugly: %s" % [ugly.size(), all, ", ".join(ugly)])
	check(ugly.size() <= MOST_UGLY, "too many ugly ratios: %s" % [ugly])


static func _divisor(a: int, b: int) -> int:
	while b != 0:
		var r := a % b
		a = b
		b = r
	return maxi(a, 1)


## Minutes of work of machines at speed 1, from the ground up.
func _work(d: Dictionary, makers: Dictionary) -> float:
	var sum := 0.0
	for item in d:
		if not makers.has(item):
			continue
		var r: Dictionary = Defs.recipes[makers[item]]
		var runs := float(d[item]) / float(r["out"][item])
		var need := {}
		for k in r["in"]:
			need[k] = runs * float(r["in"][k])
		sum += runs * float(r["time"]) / 60.0 + _work(need, makers)
	return sum


## How much of all work in the game goes into what is sent up. Small requests come on top.
func _music_share() -> void:
	var makers := _makers()
	var goals := 0.0
	var tower := 0.0
	var music := 0.0
	for m in Content.milestones().values():
		goals += _work(m["cost"], makers)
	for e in Content.elevator():
		tower += _work(e["cost"], makers)
		music += _work(e["ship"], makers)
	var share := music / (goals + tower + music)
	print("  work in machine minutes: milestones %d, tower %d, shipments %d: music is %.1f%%" % [goals, tower, music, share * 100.0])
	check(share >= LEAST_MUSIC, "music is only %.1f%% of all work" % (share * 100.0))


func _biomes() -> void:
	var bs := Content.biomes()
	check(bs.size() == 5, "there are five biomes")
	for b in bs:
		_refs(b["resources"], "biome '%s'" % b["name"])
		for item in b["resources"]:
			check(Content.milestones().has(Defs.items[item].get("scan", "")), "raw item '%s' does not say when it can be scanned" % item)


# ---------------------------------------------------------------- playthrough

func _tier_open(t: int) -> bool:
	if t > 0:
		for id in Content.milestones():
			if id.begins_with("0.") and not done.has(id):
				return false
	return mini(shipped, 5) >= int(Content.tiers()[t]["sections"])


## Everything that can be made again and again with the milestones in `done`. The starting stock counts
## only for building tier 0 pieces (they stay, and removing one returns its parts), and never as
## something that can be made.
func _makeable() -> Dictionary:
	var ms := Content.milestones()
	var flags := {}
	var blds: Array = []
	var recs: Array = []
	for id in done:
		blds.append_array(ms[id]["buildings"])
		recs.append_array(ms[id]["recipes"])
		for f in ms[id]["flags"]:
			flags[f] = true
	var have := {}
	var grew := true
	while grew:
		grew = false
		var machines := {}
		for bid in blds:
			var b: Dictionary = Defs.buildings[bid]
			if not _covered(b["cost"], have, Content.start_stock() if b["unlock"].begins_with("0.") else {}):
				continue
			if b.has("machine"):
				machines[b["machine"]] = true
			for item in b.get("needs_deposit", []):
				if have.has(item) or not (bid == "dig_site" or done.has(Defs.items[item]["scan"])):
					continue
				for i in 5:
					if (i == 0 or flags.has(BIOME_FLAGS[i])) and Defs.biomes[i]["resources"].has(item):
						have[item] = true
						grew = true
		for rid in recs:
			var r: Dictionary = Defs.recipes[rid]
			if machines.has(r["machine"]) and _covered(r["in"], have):
				for k in r["out"]:
					if not have.has(k):
						have[k] = true
						grew = true
	return have


func _covered(cost: Dictionary, have: Dictionary, start: Dictionary = {}) -> bool:
	return _missing(cost, have, start).is_empty()


func _missing(cost: Dictionary, have: Dictionary, start: Dictionary = {}) -> Array:
	var out: Array = []
	for k in cost:
		if not have.has(k) and int(start.get(k, 0)) < int(cost[k]):
			out.append(k)
	return out


## Buys milestones in order whenever their cost can be made, builds and ships the sections, and checks on
## the way that everything a milestone unlocks can be built within its own tier.
func _playthrough() -> void:
	var ms := Content.milestones()
	var el := Content.elevator()
	var tier := 0
	while true:
		var have := _makeable()
		for k in have:
			if not item_tier.has(k):
				item_tier[k] = tier
		var next := ""
		for id in Defs.milestone_order:
			if done.has(id) or not ms.has(id) or not _tier_open(ms[id]["tier"]):
				continue
			if _covered(ms[id]["cost"], have):
				next = id
				break
			if ms[id]["tier"] == 0:
				break
		if next != "":
			done[next] = true
			tier = ms[next]["tier"]
			var after := _makeable()
			for rid in ms[next]["recipes"]:
				check(_covered(Defs.recipes[rid]["in"], after), "recipe '%s' comes with milestone %s before %s can be made" % [rid, next, _missing(Defs.recipes[rid]["in"], after)])
			if tier == 0:
				var now := _makeable()
				for bid in ms[next]["buildings"]:
					var miss := _missing(Defs.buildings[bid]["cost"], now, Content.start_stock())
					check(miss.is_empty(), "building '%s' cannot be built right after milestone %s: no %s yet" % [bid, next, miss])
			continue
		if shipped < el.size():
			var e: Dictionary = el[shipped]
			if done.has("1.3") and _tier_open(e["tier"]) and (not e.has("milestone") or done.has(e["milestone"])) \
					and _covered(e["cost"], have) and _covered(e["ship"], have):
				shipped += 1
				continue
			if done.size() == ms.size():
				check(false, "elevator '%s' cannot be finished: no %s" % [e["name"], _missing(e["cost"], have) + _missing(e["ship"], have)])
		break
	if done.size() < ms.size():
		var have := _makeable()
		for id in Defs.milestone_order:
			if ms.has(id) and not done.has(id) and _tier_open(ms[id]["tier"]):
				check(false, "milestone %s can never be bought: no %s" % [id, _missing(ms[id]["cost"], have)])
		if shipped < el.size():
			check(false, "stuck with %d sections shipped: '%s' still misses %s" % [shipped, el[shipped]["name"],
				_missing(el[shipped]["cost"], have) + _missing(el[shipped]["ship"], have)])
		check(false, "the game stops after %d of %d milestones" % [done.size(), ms.size()])
		return
	check(shipped == el.size(), "every shipment can be sent")
	for id in Content.items():
		check(item_tier.has(id) or Content.start_stock().has(id), "item '%s' can never be made or found" % id)
	for bid in Content.buildings():
		var unlock: String = Defs.buildings[bid]["unlock"]
		if unlock == "":
			continue
		for k in Defs.buildings[bid]["cost"]:
			check(int(item_tier.get(k, 99)) <= int(ms[unlock]["tier"]), "building '%s' (tier %d) costs '%s', first made in tier %s" % [
				bid, ms[unlock]["tier"], k, item_tier.get(k, "never")])
	for rid in Content.recipes():
		for k in Defs.recipes[rid]["in"]:
			check(item_tier.has(k), "recipe '%s' needs '%s', which can never be made" % [rid, k])
	print("  %d items, %d recipes, %d buildings, %d milestones" % [Content.items().size(), Content.recipes().size(), Content.buildings().size(), ms.size()])
