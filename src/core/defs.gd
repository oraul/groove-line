extends Node
## Autoload "Defs": all game content as plain dictionaries, loaded once from res://src/data/content.gd.
##
## items[id] = {
##   name: String, color: Color,
##   shape: "ore" | "ingot" | "plate" | "rod" | "coil" | "box" | "drop" | "gem" | "log" | "food" | ...,
##     or an instrument or set by its own id; the full list is in src/view/tokens.gd
##   fluid: bool (optional, default false) }
##
## recipes[id] = { name: String, machine: String, in: {item: n}, out: {item: n}, time: seconds }
##   `machine` matches a building's `machine` field. A recipe is usable once its id is in World.unlocked_recipes.
##
## buildings[id] = {
##   name: String, category: String (a key of CATEGORIES), desc: String,
##   class: String            behaviour key; the system that owns the class runs the building (see CLASSES)
##   size: Vector2i           footprint at facing 0 (default 1x1)
##   height: "floor" | "low" | "tall" | "buried"   collision class (see World)
##   sprite: String           atlas base name, "" when the owning system draws it itself
##   sprite_turn: int         added to the facing when picking the picture (default 0)
##   sprite_scale: float      default 1.0
##   tint: Color              optional modulate
##   rotatable: bool          default true
##   cost: {item: n}          parts the crew must bring before building
##   build_time: float        seconds of astronaut work (default 3)
##   power: float             power drawn while working (default 0)
##   gen: float               power produced (default 0)
##   machine: String          for class "machine": which recipes it can run
##   ports: [ { io: "in" | "out", kind: "belt" | "pipe", cell: Vector2i, dir: int } ]
##                            cell is local to the unrotated footprint; dir is the side the port faces (0..3 at facing 0)
##   door: {cell: Vector2i, dir: int, shift: float, wall: float, step: float}
##                            where people go in, like a port; shift draws the door that much nearer to the middle of the wall, in cells;
##                            wall draws a door for pictures without one, that far back from the edge, step pixels up.
##                            Classes hub, habitat, canteen and medbay have one in the middle of the front without it
##   capacity: int            total items a storage holds (of each item with params.each = true; params.kinds = how many
##                            different ones, params.accept = the only ones), or per-item buffer size
##   needs_deposit: Array     item ids, for extractors that must stand on a deposit
##   on_rough: bool           may be placed on rough ground without a foundation
##   retired: bool            only stands in old saves: no milestone brings it and it is not offered
##   params: Dictionary       anything else the owning system needs }
##   Defs fills in `id` and `unlock` (the milestone id that unlocks it, "" if available from the start).
##
## milestones[id] = { tier: int, name: String, desc: String, cost: {item: n},
##   buildings: [ids], recipes: [ids], flags: [strings] }   ids like "0.1"; order within a tier by id
## tiers[i] = { name: String, sections: int }   `sections` = elevator sections that must be built and shipped first
## elevator[i] = { name: String, cost: {item: n}, ship: {item: n}, phrase: Array }   one per section, in order
## biomes[i] = { name: String, ground: Color, rock_tint: Color, resources: {item: weight} }

const CATEGORIES := {
	"extraction": "Extraction", "smelting": "Smelting", "production": "Production", "instruments": "Instruments",
	"belts": "Belts", "pipes": "Pipes", "storage": "Storage", "power": "Power", "transport": "Transport",
	"structures": "Structures", "crew": "Crew", "elevator": "Elevator", "base": "Base",
}

var items: Dictionary = {}
var recipes: Dictionary = {}
var buildings: Dictionary = {}
var milestones: Dictionary = {}
var tiers: Array = []
var elevator: Array = []
var biomes: Array = []
## Milestone ids in play order.
var milestone_order: Array = []


func _ready() -> void:
	var content: Script = load("res://src/data/content.gd")
	items = content.items()
	load("res://src/view/palette.gd").paint_items(items)
	recipes = content.recipes()
	buildings = content.buildings()
	milestones = content.milestones()
	tiers = content.tiers()
	elevator = content.elevator()
	biomes = content.biomes()
	for id in buildings.keys():
		Art.dress(id, buildings[id])
		add_building(id, buildings[id])
	for id in recipes:
		recipes[id]["id"] = id
	for id in items:
		items[id]["id"] = id
	milestone_order = milestones.keys()
	milestone_order.sort_custom(func(a: String, b: String) -> bool:
		var pa := a.split("."); var pb := b.split(".")
		return int(pa[0]) < int(pb[0]) or (int(pa[0]) == int(pb[0]) and int(pa[1]) < int(pb[1])))
	for id in milestone_order:
		var m: Dictionary = milestones[id]
		m["id"] = id
		for bid in m.get("buildings", []):
			if buildings.has(bid):
				buildings[bid]["unlock"] = id
			else:
				push_warning("Milestone %s unlocks unknown building %s" % [id, bid])
		for rid in m.get("recipes", []):
			if not recipes.has(rid):
				push_warning("Milestone %s unlocks unknown recipe %s" % [id, rid])


## Registers (or replaces) a building definition and fills in its defaults. Tests use this to try out
## pieces that are not in the content tables.
func add_building(id: String, b: Dictionary) -> void:
	b["id"] = id
	if not b.has("unlock"): b["unlock"] = ""
	if not b.has("name"): b["name"] = id
	if not b.has("category"): b["category"] = "base"
	if not b.has("size"): b["size"] = Vector2i.ONE
	if not b.has("height"): b["height"] = "tall"
	if not b.has("cost"): b["cost"] = {}
	if not b.has("ports"): b["ports"] = []
	if not b.has("params"): b["params"] = {}
	if not b.has("sprite"): b["sprite"] = ""
	buildings[id] = b


func add_item(id: String, d: Dictionary) -> void:
	d["id"] = id
	if not d.has("name"): d["name"] = id
	items[id] = d


func add_recipe(id: String, d: Dictionary) -> void:
	d["id"] = id
	if not d.has("name"): d["name"] = id
	recipes[id] = d


func item_name(id: String) -> String:
	return items.get(id, {}).get("name", id)


## Recipes a machine type can run, unlocked or not.
func recipes_for(machine: String) -> Array:
	var out: Array = []
	for id in recipes:
		if recipes[id]["machine"] == machine:
			out.append(id)
	return out
