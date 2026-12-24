extends RefCounted
## Draws the discoveries on the map and, smaller, in the interface.
##
## Most are put together from atlas pictures: PARTS holds, per look, [picture, offset in cells, scale, facing,
## tint]. What the atlas has no picture for (ice, tar, a cave mouth, an arch, the harp) is drawn in code.

const DUST := Color(0.84, 0.7, 0.64)
const BURNT := Color(0.66, 0.55, 0.53)
const COLD := Color(0.58, 0.82, 1.0)
const ROCK := Color(0, 0, 0, 0)          # stands for the rock tint of the land it is on
const AMBER := Color("f2a63c")
const DARK := Color(0.1, 0.08, 0.09, 0.95)
const STRINGS := 20

const PARTS := {
	"lander0": [["craft_cargoA", Vector2(0, 0), 0.92, 1, BURNT], ["barrel", Vector2(0.9, 0.5), 1.0, 0, DUST], ["barrel", Vector2(1.0, 0.1), 0.9, 1, DUST]],
	"lander1": [["craft_cargoB", Vector2(0, 0), 0.82, 0, BURNT], ["barrels", Vector2(0.9, -0.5), 0.8, 0, DUST]],
	"lander2": [["craft_speederA", Vector2(0, 0), 1.05, 3, BURNT], ["barrel", Vector2(-0.2, 1.0), 1.0, 0, DUST]],
	"lander3": [["craft_miner", Vector2(0, 0), 0.86, 2, BURNT], ["rocks_smallA", Vector2(0.9, 0.6), 0.7, 0, ROCK]],
	"probe0": [["satelliteDish_large", Vector2(0, 0), 1.25, 1, DUST], ["rocks_smallB", Vector2(0.7, 0.6), 0.6, 1, ROCK]],
	"probe1": [["satelliteDish_detailed", Vector2(0, 0), 1.35, 2, DUST], ["machine_wireless", Vector2(0.9, 0.3), 0.7, 0, DUST]],
	"rover0": [["rover", Vector2(0, 0), 2.0, 1, DUST], ["rocks_smallB", Vector2(0.8, -0.2), 0.6, 0, ROCK]],
	"ruin0": [["corridor_window", Vector2(-0.45, 0), 0.85, 0, DUST], ["corridor_end", Vector2(0.5, 0), 0.85, 0, DUST], ["barrels", Vector2(0.2, 1.0), 0.8, 0, BURNT]],
	"ruin1": [["structure_diagonal", Vector2(0, 0), 0.8, 0, DUST], ["satelliteDish", Vector2(0.9, 0.7), 1.0, 1, BURNT], ["barrel", Vector2(0.4, 1.0), 1.0, 0, DUST]],
	"ruin2": [["hangar_roundB", Vector2(0, 0), 0.95, 0, DUST], ["machine_barrel", Vector2(1.05, 0.2), 0.75, 0, BURNT]],
	"ruin3": [["corridor_open", Vector2(0, -0.3), 0.95, 0, DUST], ["barrels", Vector2(-0.6, 0.7), 0.95, 1, DUST], ["barrels", Vector2(0.4, 0.8), 0.95, 0, BURNT]],
	"ruin4": [["supports_high", Vector2(0, 0), 0.8, 0, DUST], ["desk_computer", Vector2(0.8, 0.5), 1.0, 0, DUST]],
	"garden": [["rock_crystalsLargeB", Vector2(-0.7, -0.6), 1.3, 0, COLD], ["rock_crystalsLargeA", Vector2(0.7, -0.6), 1.05, 1, COLD],
		["rock_crystals", Vector2(-0.8, 0.6), 1.0, 2, COLD], ["rock_crystals", Vector2(0.9, 0.7), 0.85, 0, COLD], ["rock_crystalsLargeA", Vector2(0.0, 0.1), 0.8, 3, COLD]],
	"lookout": [["rock_largeB", Vector2(-0.8, 0.5), 1.4, 1, ROCK], ["rock_largeA", Vector2(0.8, -0.3), 1.5, 2, ROCK], ["rock_largeA", Vector2(0, 0), 2.5, 0, ROCK],
		["rocks_smallA", Vector2(0.9, 0.8), 0.9, 0, ROCK]],
	"cave": [["rock_largeA", Vector2(-0.75, 0.2), 1.35, 1, ROCK], ["rock_largeB", Vector2(0.55, -0.6), 1.35, 0, ROCK], ["rock_largeA", Vector2(-0.1, -0.1), 1.85, 0, ROCK]],
	"beacon": [["rocket_topB", Vector2(0, 0), 1.0, 0, DUST], ["barrel", Vector2(0.8, 0.4), 1.0, 0, DUST]],
	"beacon_wait": [["rocket_topB", Vector2(0, 0), 1.0, 0, DUST], ["astronautB", Vector2(0.75, 0.55), 1.05, 0, Color.WHITE]],
}

var finds: Node


func _init(owner: Node) -> void:
	finds = owner


func collect(view: WorldView, out: Array) -> void:
	var area := view.visible_cells.grow(2)
	for s in finds.sites:
		if s["state"] == "hidden" or not area.has_point(s["cell"]) or not World.is_seen(s["cell"]) or World.object_at(s["cell"]) != null:
			continue
		view.add_custom(out, Vector2(s["cell"]), 0.0, _site.bind(view, s))
		if s["state"] != "done" or s.has("region"):
			view.add_custom(out, Vector2(s["cell"]), 0.0, _sign.bind(view, s), 40.0)
	if finds.harp.x >= 0 and area.has_point(finds.harp):
		view.add_custom(out, Vector2(finds.harp), 0.0, func(ci: CanvasItem) -> void:
			harp(ci, view.cell_pos(Vector2(finds.harp)), view.clock))


func _site(ci: CanvasItem, view: WorldView, s: Dictionary) -> void:
	var ground := view.cell_pos(Vector2(s["cell"]))
	var age: float = Sim.time - float(s.get("seen_at", -100.0))
	if age < 4.0:
		var ring := Art._ellipse(ground, 230.0 * age / 4.0, 115.0 * age / 4.0, 36)
		ring.append(ring[0])
		ci.draw_polyline(ring, Color(AMBER, 1.0 - age / 4.0), 7.0)
	paint(ci, s, ground, view.rot, view.clock)


## A mark over what nobody has been to yet, and the name of a place that has one.
func _sign(ci: CanvasItem, view: WorldView, s: Dictionary) -> void:
	var at := view.cell_pos(Vector2(s["cell"]))
	var font := ThemeDB.fallback_font
	if s["state"] == "done":
		var px := 30
		var wide := font.get_string_size(s["region"], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var p := at + Vector2(-wide * 0.5, 96)
		ci.draw_string_outline(font, p, s["region"], HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0.1, 0.07, 0.07, 0.75))
		ci.draw_string(font, p, s["region"], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1.0, 0.94, 0.86, 0.95))
		return
	at.y -= (190.0 if s["type"] in ["arch", "lookout", "geyser"] else 146.0) + sin(view.clock * 2.4) * 6.0
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-9, 19), at + Vector2(9, 19), at + Vector2(0, 34)]), DARK)
	ci.draw_circle(at, 24.0, DARK, true, -1.0, true)
	ci.draw_arc(at, 22.0, 0.0, TAU, 32, AMBER, 3.0, true)
	var sign_text := "..." if finds.visitor(s["id"]) != "" or s["state"] == "waiting" else ("!" if s["state"] == "choice" else "?")
	var w := font.get_string_size(sign_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	ci.draw_string(font, at + Vector2(-w * 0.5, 11), sign_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, AMBER)


static func look_of(s: Dictionary) -> String:
	var t: String = s["type"]
	match t:
		"lander": return "lander%d" % (int(s["variant"]) % 4)
		"probe": return "probe%d" % (int(s["variant"]) % 2)
		"rover": return "rover0"
		"ruin": return "ruin%d" % (int(s["variant"]) % 5)
		"beacon": return "beacon_wait" if s["state"] == "waiting" else "beacon"
	return t


static func _rock_tint(biome: int) -> Color:
	return Defs.biomes[biome].get("rock_tint", Color.WHITE) if biome < Defs.biomes.size() else Color.WHITE


## Draws a site with the middle of its patch at `at`. The interface uses this too, with a scaled canvas.
static func paint(ci: CanvasItem, s: Dictionary, at: Vector2, rot: int, clock: float) -> void:
	var look := look_of(s)
	var rock := _rock_tint(World.biome_at(s["cell"]))
	match s["type"]:
		"lander":
			ci.draw_colored_polygon(Art._ellipse(at + Vector2(-14, 4), 118.0, 52.0, 24), Color(0.09, 0.05, 0.05, 0.28))
			ci.draw_colored_polygon(Art._ellipse(at + Vector2(-6, 4), 82.0, 36.0, 24), Color(0.09, 0.05, 0.05, 0.3))
		"rover":
			for side in [-1.0, 1.0]:
				var a: Vector2 = Iso.to_screen(Vector2(-0.1, 0.16 * side), rot)
				var b: Vector2 = Iso.to_screen(Vector2(-1.6, 0.16 * side), rot)
				ci.draw_line(at + a, at + b, Color(0.1, 0.05, 0.05, 0.35), 7.0)
			ci.draw_colored_polygon(Art._ellipse(at + Vector2(0, 4), 46.0, 20.0), Color(0.09, 0.05, 0.05, 0.3))
		"lake":
			_lake(ci, at, clock)
			return
		"geyser":
			_geyser(ci, at, clock)
			return
		"arch":
			_arch(ci, at, rot, rock)
			return
	var parts: Array = PARTS.get(look, [])
	var drawn: Array = parts.map(func(p: Array) -> Array: return [Iso.depth(p[1], rot), p])
	drawn.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for d in drawn:
		var p: Array = d[1]
		var tint: Color = p[4] if p[4] != ROCK else rock
		var foot := at + Iso.to_screen(p[1], rot)
		# On soft ground a small shadow keeps the pieces from floating.
		if p[4] != ROCK and s["type"] != "garden":
			ci.draw_colored_polygon(Art._ellipse(foot + Vector2(0, 2), 34.0 * p[2], 15.0 * p[2]), Color(0.09, 0.05, 0.05, 0.22))
		Art.draw_sprite(ci, p[0], p[3], rot, foot, tint, p[2])
	match s["type"]:
		"cave": _mouth(ci, at)
		"lookout": _flag(ci, at + Vector2(-8, -146), clock, s["state"] == "done")
		"garden": _glints(ci, at, clock)
		"beacon":
			var blink := maxf(0.0, sin(clock * 4.0))
			ci.draw_circle(at + Vector2(0, -92), 26.0 * blink, Color(1.0, 0.45, 0.35, 0.25))
			ci.draw_circle(at + Vector2(0, -92), 7.0, Color(1.0, 0.45, 0.35, 0.35 + 0.65 * blink))


static func _mouth(ci: CanvasItem, at: Vector2) -> void:
	var p := at + Vector2(6, 26)
	var edge := PackedVector2Array([p + Vector2(-36, 6), p + Vector2(-33, -26), p + Vector2(-18, -48), p + Vector2(4, -53), p + Vector2(24, -42), p + Vector2(35, -18), p + Vector2(36, 9)])
	ci.draw_colored_polygon(edge, Color(0.3, 0.17, 0.15))
	var hole := PackedVector2Array()
	for v in edge:
		hole.append(p + (v - p) * Vector2(0.8, 0.84) + Vector2(2, 1))
	ci.draw_colored_polygon(hole, Color(0.07, 0.045, 0.06))
	ci.draw_colored_polygon(Art._ellipse(p + Vector2(2, 9), 36.0, 8.0), Color(0.07, 0.045, 0.06, 0.55))


static func _flag(ci: CanvasItem, top: Vector2, clock: float, named: bool) -> void:
	if not named:
		return
	ci.draw_line(top + Vector2(0, 8), top + Vector2(0, -50), Color(0.85, 0.86, 0.9), 4.0)
	var w := sin(clock * 3.0) * 4.0
	ci.draw_colored_polygon(PackedVector2Array([top + Vector2(2, -50), top + Vector2(40, -42 + w), top + Vector2(2, -28)]), AMBER)


static func _glints(ci: CanvasItem, at: Vector2, clock: float) -> void:
	for i in 7:
		var h := float(i)
		var p := at + Vector2(sin(h * 2.1) * 92.0, cos(h * 3.7) * 34.0 - 34.0)
		var g := maxf(0.0, sin(clock * 1.7 + h * 1.9))
		var r := 3.0 + 9.0 * g
		var col := Color(0.75, 1.0, 0.95, 0.9 * g)
		ci.draw_line(p + Vector2(-r, 0), p + Vector2(r, 0), col, 2.0, true)
		ci.draw_line(p + Vector2(0, -r), p + Vector2(0, r), col, 2.0, true)


static func _lake(ci: CanvasItem, at: Vector2, clock: float) -> void:
	var rim := PackedVector2Array()
	var ice := PackedVector2Array()
	var light := PackedVector2Array()
	for i in 30:
		var a := TAU * i / 30.0
		var wob := 1.0 + 0.09 * sin(a * 3.0 + 0.6) + 0.05 * sin(a * 7.0)
		var v := Vector2(cos(a) * 172.0, sin(a) * 82.0) * wob
		rim.append(at + v * 1.07 + Vector2(0, -3))
		ice.append(at + v)
		light.append(at + v * 0.8 + Vector2(-8, -6))
	ci.draw_colored_polygon(rim, Color("f1f8fc"))
	ci.draw_colored_polygon(ice, Color("7fb4d6"))
	ci.draw_colored_polygon(light, Color("98cae6"))
	var crack := Color(0.93, 0.98, 1.0, 0.75)
	for line in [[-120, 6, -62, -12, -20, 4, 34, -20], [-20, 4, 6, 34, 52, 40], [34, -20, 92, -8, 132, 12], [-62, -12, -48, -44]]:
		var pts := PackedVector2Array()
		for i in range(0, line.size(), 2):
			pts.append(at + Vector2(line[i], line[i + 1]))
		ci.draw_polyline(pts, crack, 3.0, true)
	# Stars that seem to lie under the ice.
	for i in 9:
		var p := at + Vector2(sin(i * 2.4) * 110.0, cos(i * 4.1) * 40.0)
		ci.draw_circle(p, 2.6, Color(1, 1, 1, 0.35 + 0.5 * absf(sin(clock * 0.9 + i))))


static func _geyser(ci: CanvasItem, at: Vector2, clock: float) -> void:
	ci.draw_colored_polygon(Art._ellipse(at, 128.0, 62.0, 28), Color(0.2, 0.17, 0.21))
	ci.draw_colored_polygon(Art._ellipse(at + Vector2(0, -3), 108.0, 50.0, 28), Color(0.06, 0.055, 0.09))
	ci.draw_colored_polygon(Art._ellipse(at + Vector2(-34, -16), 40.0, 11.0, 18), Color(0.24, 0.23, 0.34, 0.65))
	for i in 3:
		var s := fmod(clock * 0.35 + i * 0.37, 1.0)
		var p := at + Vector2([-58.0, 46.0, 12.0][i], [12.0, 16.0, 30.0][i])
		ci.draw_colored_polygon(Art._ellipse(p, 5.0 + 13.0 * s, 3.0 + 7.0 * s), Color(0.3, 0.28, 0.4, 0.6 * (1.0 - s)))
	# It sighs every eight seconds.
	var t := fmod(clock, 8.0)
	var up := 0.32 + 0.12 * sin(clock * 2.0)
	if t < 3.0:
		up = maxf(up, sin(t / 3.0 * PI))
	var tall := 160.0 * up
	var column := PackedVector2Array([at + Vector2(-24, 2), at + Vector2(-12, -tall * 0.6), at + Vector2(-16, -tall), at + Vector2(0, -tall - 14.0),
		at + Vector2(16, -tall), at + Vector2(12, -tall * 0.6), at + Vector2(24, 2)])
	ci.draw_colored_polygon(column, Color(0.1, 0.09, 0.13))
	ci.draw_line(at + Vector2(-7, -4), at + Vector2(-5, -tall * 0.9), Color(0.36, 0.34, 0.48, 0.8), 5.0, true)
	for i in 6:
		var s := fmod(clock * 0.8 + i / 6.0, 1.0)
		var dir := -1.0 if i % 2 == 0 else 1.0
		ci.draw_circle(at + Vector2(dir * (10.0 + 34.0 * s), -tall + (tall + 6.0) * s * s), 6.5 * (1.0 - s * 0.4), Color(0.1, 0.09, 0.13))


static func _arch(ci: CanvasItem, at: Vector2, rot: int, rock: Color) -> void:
	var base := Color(0.84, 0.46, 0.35) * rock
	base.a = 1.0
	var far := base.darkened(0.3)
	ci.draw_colored_polygon(Art._ellipse(at + Vector2(0, 6), 150.0, 46.0, 24), Color(0.09, 0.04, 0.04, 0.3))
	# The front of the arch, its opening and the lit edge on top.
	var out := [-138, 18, -146, -40, -128, -104, -88, -150, -24, -172, 46, -168, 104, -142, 138, -92, 148, -34, 140, 18]
	var hole := [72, 22, 76, -34, 62, -82, 28, -108, -14, -110, -50, -90, -70, -46, -68, 22]
	var front := PackedVector2Array()
	var back := PackedVector2Array()
	for list in [out, hole]:
		for i in range(0, list.size(), 2):
			front.append(at + Vector2(list[i], list[i + 1]))
			back.append(at + Vector2(list[i] + 16, list[i + 1] - 12))
	ci.draw_colored_polygon(back, far)
	ci.draw_colored_polygon(front, base)
	var top := PackedVector2Array()
	for i in range(4, 16, 2):
		top.append(at + Vector2(out[i], out[i + 1]))
	for i in range(14, 2, -2):
		top.append(at + Vector2(out[i] + 6, out[i + 1] + 20))
	ci.draw_colored_polygon(top, base.lightened(0.16))
	for y in [-24.0, -62.0]:
		ci.draw_line(at + Vector2(-142, y), at + Vector2(-76, y + 8), far, 4.0, true)
		ci.draw_line(at + Vector2(80, y + 8), at + Vector2(144, y), far, 4.0, true)
	for p in [["rock_largeB", Vector2(-126, 26), 1.0], ["rocks_smallA", Vector2(120, 30), 1.0], ["rocks_smallB", Vector2(-60, 34), 0.7]]:
		Art.draw_sprite(ci, p[0], 0, rot, at + p[1], rock, p[2])


## Two old posts, a curved neck and twenty strings that shiver now and then.
static func harp(ci: CanvasItem, at: Vector2, clock: float) -> void:
	ci.draw_colored_polygon(Art._ellipse(at + Vector2(0, 2), 44.0, 17.0), Color(0.05, 0.03, 0.03, 0.35))
	var foot_l := at + Vector2(-30, 0)
	var foot_r := at + Vector2(32, 0)
	var top_l := at + Vector2(-34, -118)
	var top_r := at + Vector2(36, -78)
	var wood := Color("8a5a34")
	var neck := PackedVector2Array()
	for i in 13:
		var f := i / 12.0
		neck.append(top_l.lerp(top_r, f) + Vector2(0, sin(f * PI) * 16.0 - sin(f * TAU) * 6.0))
	var sway := maxf(0.0, sin(clock * 0.7)) * 1.8
	for i in STRINGS:
		var f := (i + 1.0) / (STRINGS + 1.0)
		var a := neck[clampi(roundi(f * 12.0), 0, 12)]
		a.x = lerpf(top_l.x, top_r.x, f)
		var b := foot_l.lerp(foot_r, f) + Vector2(0, -10)
		var mid := (a + b) * 0.5 + Vector2(sin(clock * 22.0 + i) * sway, 0)
		# The last nine are newer than the rest.
		ci.draw_polyline(PackedVector2Array([a, mid, b]), Color("ffd98a") if i >= 11 else Color(0.86, 0.88, 0.92), 1.6, true)
	ci.draw_line(foot_l + Vector2(-6, -6), foot_r + Vector2(6, -6), wood.darkened(0.25), 14.0, true)
	ci.draw_line(foot_l, top_l, wood, 11.0, true)
	ci.draw_line(foot_r, top_r, wood.darkened(0.12), 11.0, true)
	ci.draw_polyline(neck, wood.lightened(0.12), 12.0, true)
	ci.draw_circle(top_l, 8.0, wood.lightened(0.2), true, -1.0, true)
	ci.draw_circle(top_r, 8.0, wood.lightened(0.2), true, -1.0, true)
