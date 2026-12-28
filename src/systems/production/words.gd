extends RefCounted
## Turns item ids into words for short sentences: "iron plates", "copper wire", "water".

## Last words of names that have no plural.
const MASS := ["wire", "cable", "water", "concrete", "plastic", "steel", "brass", "tubing", "coal", "wood",
	"fuel", "sulfur", "glass", "ore", "limestone", "quartz", "bauxite", "oil", "food", "rubber", "stone", "gear"]
const MASS_SHAPES := ["ore", "drop", "gem"]
## First words that keep their capital in the middle of a sentence.
const PROPER := ["French"]


static func lower_first(s: String) -> String:
	return s if PROPER.has(s.get_slice(" ", 0)) else s.left(1).to_lower() + s.substr(1)


## The item's name as used in the middle of a sentence, in the plural where it has one.
static func many(item: String) -> String:
	var def: Dictionary = Defs.items.get(item, {})
	var n := lower_first(Defs.item_name(item))
	if def.get("fluid", false) or MASS_SHAPES.has(def.get("shape", "")):
		return n
	var last := n.get_slice(" ", n.get_slice_count(" ") - 1)
	if MASS.has(last) or n.ends_with("s"):
		return n
	if n.ends_with("ch") or n.ends_with("sh") or n.ends_with("x"):
		return n + "es"
	if n.ends_with("y") and not (n.ends_with("ay") or n.ends_with("ey") or n.ends_with("oy")):
		return n.left(-1) + "ies"
	return n + "s"


## "a", "a and b", "a, b and c".
static func list(parts: Array) -> String:
	if parts.size() < 2:
		return "" if parts.is_empty() else str(parts[0])
	return ", ".join(parts.slice(0, -1)) + " and " + str(parts[-1])


## "6 W", "1200 W"
static func watts(v: float) -> String:
	return number(v) + " W"


## A number without needless decimals: 30, 7.5.
static func number(v: float) -> String:
	return str(roundi(v)) if absf(v - roundf(v)) < 0.05 else "%.1f" % v
