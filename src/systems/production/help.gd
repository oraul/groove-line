extends RefCounted
## Tap to help: a miner or machine the player keeps tapping runs faster for a few seconds.
##
## Building.data.helped holds the seconds left, so it is saved and runs out with the simulation. A tap only adds
## time. The work itself is done by the machines system, which still needs inputs and room for the output.

## How much faster a helped building works.
const BOOST := 1.5
## Seconds one tap adds, and the most that can be saved up.
const PER_TAP := 2.0
const MOST := 6.0


static func left(b: Building) -> float:
	return float(b.data.get("helped", 0.0))


static func factor(b: Building) -> float:
	return BOOST if b.data.has("helped") else 1.0


static func add(b: Building) -> void:
	b.data["helped"] = minf(left(b) + PER_TAP, MOST)


static func pass_time(b: Building, dt: float) -> void:
	if not b.data.has("helped"):
		return
	var t := left(b) - dt
	if t > 0.0001:
		b.data["helped"] = t
	else:
		b.data.erase("helped")


## How much of the next item or of the running cycle is done, 0..1.
static func part_done(b: Building) -> float:
	var prog := float(b.data.get("prog", 0.0))
	if b.cls() == "machine":
		if not b.data.get("busy", false) or not Defs.recipes.has(b.recipe):
			return 0.0
		prog /= maxf(0.05, float(Defs.recipes[b.recipe]["time"]))
	return clampf(prog, 0.0, 1.0)
