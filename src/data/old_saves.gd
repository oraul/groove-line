extends RefCounted
## Brings the data of an older save up to the content of today, before it is read in. World.load_dict calls it.
##
## RENAMED items and recipes are renamed wherever they are kept: in stores, on belts, in hands, in orders.
## A milestone that was reached also gives what was added to it since, and what is retired is not offered any more.

const RENAMED := {
	"tuned_guitar": "guitar", "tuned_violin": "violin", "tuned_banjo": "banjo", "tuned_piano": "piano",
	"tuned_trumpet": "trumpet", "tuned_horn": "horn", "tuned_electric_guitar": "electric_guitar",
	"tuned_electric_piano": "electric_piano", "tuned_synthesizer": "synthesizer", "power_link": "circuit",
}


static func upgrade(d: Dictionary) -> Dictionary:
	var known: Array = d.get("ur", [])
	# None of the old items can be there before its recipe was known, so most saves need no search.
	if RENAMED.keys().any(func(k: String) -> bool: return known.has(k)):
		d = d.duplicate()
		for part in ["buildings", "systems"]:
			d[part] = _renamed(d.get(part, null))
		d["ur"] = known.filter(func(r: String) -> bool: return Defs.recipes.has(r))
	for e in d.get("buildings", []):
		_one_choice(e.get("data", {}))
	for id in d.get("md", []):
		var m: Dictionary = Defs.milestones.get(id, {})
		for list in [["ub", "buildings"], ["ur", "recipes"]]:
			for x in m.get(list[1], []):
				if not d[list[0]].has(x):
					d[list[0]].append(x)
	d["ub"] = d.get("ub", []).filter(func(b: String) -> bool: return not Defs.buildings.get(b, {}).get("retired", false))
	return d


## A store once had two switches, or one for both: for belts only when the crew was to neither bring nor take.
static func _one_choice(data: Dictionary) -> void:
	if ["no_haul", "take_only", "no_take"].any(func(k: String) -> bool: return data.has(k)):
		data["belts_only"] = data.get("no_haul", false) or (data.get("take_only", false) and data.get("no_take", false))
		for k in ["no_haul", "take_only", "no_take"]:
			data.erase(k)


## A copy of `v` with the new names. Where both names were counted the numbers are added up, and of two firsts the
## earlier day counts.
static func _renamed(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k in v:
			var name: Variant = RENAMED.get(k, k)
			var what: Variant = _renamed(v[k])
			# An unfinished machine of old times gets a new recipe from the player.
			if k == "recipe" and v[k] != what:
				what = ""
			if out.has(name):
				what = _both(out[name], what)
			out[name] = what
		return out
	if v is Array:
		return v.map(_renamed)
	if v is String:
		return RENAMED.get(v, v)
	return v


static func _both(a: Variant, b: Variant) -> Variant:
	if (a is float or a is int) and (b is float or b is int):
		return a + b
	if a is Dictionary and b is Dictionary and a.has("day") and b.has("day"):
		return {"day": minf(a["day"], b["day"]), "n": a["n"] + b["n"]}
	return b
