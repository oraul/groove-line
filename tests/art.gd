extends RefCounted
## Our own pictures: the map from art/map.json changes how a building looks, and whatever is missing keeps its
## placeholder. The colour sets for pieces drawn in code are complete.

const Palette := preload("res://src/view/palette.gd")
const Content := preload("res://src/data/content.gd")

var fails: int = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(_main: Node) -> bool:
	var before := Art.sprites.duplicate()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/atlas.json"))
	var shipped: Dictionary = data.get("map", {})
	for id in shipped.get("buildings", {}):
		check(Defs.buildings.has(id) and Art.has(shipped["buildings"][id]["sprite"]), "the map entry '%s' fits a building and a picture" % id)
	# A picture of our own, and two entries that lead nowhere.
	for d in Iso.SUFFIX:
		Art.sprites["t_piece_" + d] = [0, 0, 100, 80, -50.0, -50.0]
	Art.use_map({"buildings": {"t_one": {"sprite": "t_piece"}, "t_two": {"sprite": "t_nothing"},
		"t_three": {"sprite": "t_piece", "sprite_turn": 1.0, "sprite_scale": 0.5, "tint": "ff0000", "draw_door": true}},
		"pictures": {"barrel": {"sprite": "t_piece", "scale": 0.5}, "rock": {"sprite": "t_nothing"}}})
	var old := {"sprite": "barrel", "sprite_turn": 2, "sprite_scale": 1.5, "tint": Color.BLUE, "door": {"cell": Vector2i.ZERO, "dir": 0, "wall": 0.1}}
	var one := old.duplicate(true)
	Art.dress("t_one", one)
	check(one["sprite"] == "t_piece" and one["sprite_turn"] == 0 and one["sprite_scale"] == 1.0 and not one.has("tint"), "an own picture replaces the look")
	check(one["door"] == {"cell": Vector2i.ZERO, "dir": 0}, "the door stays, but is no longer drawn on top")
	for id in ["t_two", "t_other"]:
		var same := old.duplicate(true)
		Art.dress(id, same)
		check(same == old, "'%s' without a picture keeps the placeholder" % id)
	var three := old.duplicate(true)
	Art.dress("t_three", three)
	check(three["sprite_turn"] == 1 and three["sprite_scale"] == 0.5 and three["tint"] == Color.RED and three["door"].has("wall"), "turn, scale, tint and door can be set")
	check(Art.swaps.keys() == ["barrel"], "a swap without a picture is left out")
	check(Art.icon("barrel").region.size == Vector2(100, 80), "icons follow the swap")
	Art.sprites = before
	Art.use_map(shipped)
	check(Art.icon("barrel").region.size != Vector2(100, 80), "and go back")
	_palettes()
	return fails == 0


func _palettes() -> void:
	var now: Dictionary = Palette.SETS["placeholder"]
	var own: Dictionary = Palette.SETS["colony"]
	check(now.keys() == own.keys(), "both sets name the same colours")
	var items := Content.items()
	for id in own["items"]:
		check(items.has(id), "the colony set colours an item '%s' that exists" % id)
		if items.has(id):
			items[id]["color"] = own["items"][id]
	var ids := items.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: Dictionary = items[ids[i]]
			var b: Dictionary = items[ids[j]]
			var ca: Color = a["color"]
			var cb: Color = b["color"]
			if a["shape"] == b["shape"]:
				check(Vector3(ca.r - cb.r, ca.g - cb.g, ca.b - cb.b).length() > 0.12, "'%s' and '%s' look the same in the colony set" % [ids[i], ids[j]])
