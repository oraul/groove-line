class_name Building
extends RefCounted
## One placed piece on the map: a machine, a belt segment, a foundation, a blueprint waiting to be built.

var id: int = 0
var def_id: String = ""
## The entry of Defs.buildings for def_id.
var def: Dictionary = {}
## Minimum corner of the footprint.
var cell: Vector2i = Vector2i.ZERO
var facing: int = 0
## 0 = ground, 1 = raised level.
var level: int = 0
## False while it is a blueprint the crew still has to supply and assemble.
var built: bool = false
## Assembly work done, 0..1. Work can only start once `wants` is empty.
var progress: float = 0.0
## Marked for removal; the crew dismantles it.
var remove_marked: bool = false
## Items this building is still waiting for: {item: n}. A blueprint starts with its cost here;
## the elevator uses it for section orders. World.insert() counts deliveries down.
var wants: Dictionary = {}
## Parts delivered to a blueprint so far.
var delivered: Dictionary = {}
## Stored items, for storage-like buildings: {item: n}.
var inv: Dictionary = {}
## Input and output buffers, for machines and extractors: {item: n}.
var inbuf: Dictionary = {}
var outbuf: Dictionary = {}
## Current recipe id, for machines. "" = none chosen.
var recipe: String = ""
## False when the power grid cannot supply it. Buildings that draw no power stay true.
var powered: bool = true
## Free space for the owning system. Must hold plain data only (numbers, strings, arrays, dictionaries,
## Vector2i via World.pack) so the building can be saved.
var data: Dictionary = {}


func cls() -> String:
	return def.get("class", "")


func size() -> Vector2i:
	return def.get("size", Vector2i.ONE)


func cells() -> Array[Vector2i]:
	return Iso.cells(cell, size(), facing)


## Fractional cell at the middle of the footprint.
func centre() -> Vector2:
	return Iso.centre(cell, size(), facing)


## Ports with map positions: [{io, kind, cell: Vector2i (the footprint cell the port is on), dir: int (map facing it points to),
## to: Vector2i (the neighbouring cell it connects to)}]
func ports() -> Array:
	var out: Array = []
	for p in def.get("ports", []):
		var c := Iso.local_to_cell(cell, size(), facing, p["cell"])
		var d: int = (int(p["dir"]) + facing) & 3
		out.append({"io": p["io"], "kind": p["kind"], "cell": c, "dir": d, "to": c + Iso.DIRS[d]})
	return out


func count(buf: Dictionary) -> int:
	var n := 0
	for k in buf:
		n += int(buf[k])
	return n
