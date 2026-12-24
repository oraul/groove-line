extends RefCounted
## One strip that items ride along: a belt has one, a belt bridge has two. Lanes are a cache; the items
## themselves live in Building.data so they are saved with the building.
## An item is [item id, position in cells from the start of the lane, side it came in from, distance moved
## in the last step]. The first item of `items` is the one furthest along.

var b: Building
var items: Array = []
## Length in cells: 1, or the distance to the exit for an underground entrance.
var length: float = 1.0
## Cells travelled in one tick.
var step: float = 0.1
var splits: bool = false
## Where items go. A splitter has three entries (front, left, right), everything else one.
## For each entry either to_lane or to_building is set, or neither.
var to_lane: Array = [null]
var to_building: Array = [null]
var to_side: Array = [0]
## What feeds this lane, by the side it comes in from: 0 behind, 1 and 3 from the sides. Lane or null.
var from_lane: Array = [null, null, null, null]
var from_building: Array = [null, null, null, null]
var feeders: int = 0
var sources: int = 0
## Turn order between feeders: when each side was last let in.
var served: Array = [0, 0, 0, 0]
## Nothing moved in the last step; only the first item needs checking.
var still: bool = false
## A splitter whose first item found no way out.
var stuck: bool = false
var pending: int = 0


## Lanes point at each other, so the links must be cut before a lane is dropped.
func cut() -> void:
	to_lane = [null]
	to_building = [null]
	from_lane = [null, null, null, null]
	from_building = [null, null, null, null]
