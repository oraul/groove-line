extends RefCounted
## The light of one day. `p` is the part of the day that has passed, 0..1; a new day begins at dawn.

const NIGHT_FROM := 0.70
const NIGHT := Color(0.37, 0.50, 0.83)
## [part of the day, light]. The last one meets the first.
const RAMP := [
	[0.0, Color(0.84, 0.62, 0.64)], [0.05, Color(1.0, 0.84, 0.70)], [0.11, Color.WHITE], [0.52, Color.WHITE],
	[0.60, Color(1.0, 0.90, 0.70)], [0.655, Color(1.0, 0.74, 0.60)], [0.70, Color(0.78, 0.56, 0.66)],
	[0.75, NIGHT], [0.94, NIGHT], [0.975, Color(0.56, 0.48, 0.74)], [1.0, Color(0.84, 0.62, 0.64)],
]


static func part_of_day(time: float) -> float:
	return fposmod(time / Sim.DAY, 1.0)


static func is_night(p: float) -> bool:
	return p >= NIGHT_FROM


## 1 by day, 0 in the depth of the night, sliding at dawn and dusk.
static func daylight(p: float) -> float:
	if p > 0.85:
		return smoothstep(0.94, 1.07, p)
	if p < 0.07:
		return smoothstep(0.94, 1.07, p + 1.0)
	return 1.0 - smoothstep(0.58, 0.74, p)


static func colour(p: float) -> Color:
	for i in range(1, RAMP.size()):
		if p <= RAMP[i][0]:
			var a: Array = RAMP[i - 1]
			var b: Array = RAMP[i]
			return a[1].lerp(b[1], smoothstep(a[0], b[0], p))
	return RAMP[0][1]


static func words(p: float) -> String:
	if p < 0.07:
		return "Dawn"
	if p < 0.26:
		return "Morning"
	if p < 0.38:
		return "Midday"
	if p < 0.57:
		return "Afternoon"
	if p < NIGHT_FROM:
		return "Evening"
	return "Night"
