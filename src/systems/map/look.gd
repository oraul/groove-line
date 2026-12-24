extends RefCounted
## Picks the picture for a rock, cliff or pit cell. The choice depends only on the cell, its terrain and
## its biome, so it can be repeated at any time.

const WALLS := ["rock_largeA", "rock_largeB"]
const CRYSTAL_WALLS := ["rock_largeA", "rock_largeB", "rock_largeA", "rock_crystalsLargeA", "rock_crystalsLargeB"]
const ROCKS := [
	["rock", "rock", "rock_largeA", "rock_largeB", "rocks_smallB", "meteor_half"],
	["rock", "rock_largeA", "rock_largeB", "rocks_smallA"],
	["rock", "rock", "rock_largeB", "meteor_half", "rocks_smallA", "bones"],
	["rock", "meteor_half", "rock_largeA", "rock_largeB", "rocks_smallA", "rocks_smallB", "meteor_half"],
	["rock_crystals", "rock_crystals", "rock_crystalsLargeA", "rock_crystalsLargeB", "rock"],
]
const PITS := ["crater", "craterLarge"]
## Average colour of the rock pictures before tinting.
const ROCK_COLOUR := Color(0.93, 0.56, 0.42)
const TAR := Color(0.10, 0.10, 0.17)

var _cache: Dictionary = {}
var _tints: Array = []


func _init() -> void:
	for b in 5:
		_tints.append(_tint(b))


## The biome's rock tint. The pictures are orange, so on cold ground the red and green are held back
## until the rock is no warmer than the land around it.
func _tint(b: int) -> Color:
	var def: Dictionary = Defs.biomes[b] if b < Defs.biomes.size() else {}
	var t: Color = def.get("rock_tint", Color.WHITE)
	var g: Color = def.get("ground", ROCK_COLOUR)
	var blue := ROCK_COLOUR.b * t.b / maxf(g.b, 0.01)
	t.r = minf(t.r, blue * g.r / ROCK_COLOUR.r * 1.12)
	t.g = minf(t.g, blue * g.g / ROCK_COLOUR.g * 1.06)
	return t


func pick(terrain: int, biome: int, x: int, y: int) -> Dictionary:
	var h := absi(hash(x * 73856093 ^ y * 19349663 ^ 0x5bd1e995))
	var facing := h & 3
	h = h >> 2
	var tint: Color = _tints[biome]
	var list: Array = ROCKS[biome]
	if terrain == World.T.CLIFF:
		list = CRYSTAL_WALLS if biome == 4 else WALLS
	elif terrain == World.T.PIT:
		if biome == 2:
			list = ["terrain"]
			tint = TAR
		else:
			list = PITS
	var sprite: String = list[h % list.size()]
	if sprite == "bones":
		tint = Color.WHITE
	var key := sprite + str(biome * 4 + facing)
	if not _cache.has(key):
		_cache[key] = {"sprite": sprite, "facing": facing, "tint": tint}
	return _cache[key]
