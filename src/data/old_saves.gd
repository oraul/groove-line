extends RefCounted
## Brings the data of an older save up to the content of today, before it is read in. World.load_dict calls it.
##
## RENAMED items and recipes are renamed wherever they are kept: in stores, on belts, in hands, in orders.
## A milestone that was reached also gives what was added to it since.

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
	for id in d.get("md", []):
		var m: Dictionary = Defs.milestones.get(id, {})
		for list in [["ub", "buildings"], ["ur", "recipes"]]:
			for x in m.get(list[1], []):
				if not d[list[0]].has(x):
					d[list[0]].append(x)
	return d


## A copy of `v` with the new names. Where both names were counted the numbers are added up.
static func _renamed(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k in v:
			var name: Variant = RENAMED.get(k, k)
			var what: Variant = _renamed(v[k])
			# An unfinished machine of old times gets a new recipe from the player.
			if k == "recipe" and v[k] != what:
				what = ""
			if out.has(name) and out[name] is float and what is float:
				what += out[name]
			out[name] = what
		return out
	if v is Array:
		return v.map(_renamed)
	if v is String:
		return RENAMED.get(v, v)
	return v
