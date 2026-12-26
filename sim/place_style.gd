class_name PlaceStyle
extends RefCounted
## What kind of place this has become. Nobody chooses it from a list: the menu, the furniture and the paint decide.

## who: how often each group comes. price: how much more people accept. crowd: how many come.
const ALL := {
	"pasal": {"name": "Pasal", "who": {"student": 1.0, "office": 1.0, "elder": 1.0, "worker": 1.0, "tourist": 0.15}, "price": 1.0, "crowd": 1.0,
		"about": "A bit of everything. The street has not decided what to call you yet."},
	"chiya": {"name": "Chiya pasal", "who": {"student": 0.9, "office": 1.0, "elder": 1.8, "worker": 1.3, "tourist": 0.1}, "price": 1.0, "crowd": 1.15,
		"about": "The street's living room. Cheap, quick and always full."},
	"cafe": {"name": "Café", "who": {"student": 1.3, "office": 1.6, "elder": 0.3, "worker": 0.2, "tourist": 1.2}, "price": 1.2, "crowd": 0.85,
		"about": "People come for the room as much as the coffee, and pay for both."},
	"bhatti": {"name": "Bhatti", "who": {"student": 0.3, "office": 0.7, "elder": 1.2, "worker": 2.0, "tourist": 0.4}, "price": 1.05, "crowd": 1.05,
		"about": "Smoke, sekuwa and long stories."},
	"bar": {"name": "Bar", "who": {"student": 0.15, "office": 1.7, "elder": 0.2, "worker": 0.9, "tourist": 1.4}, "price": 1.1, "crowd": 0.8,
		"about": "Fewer cups of tea, bigger bills."},
}
const ENOUGH := 9.0  ## points before the street gives you a name


static func points(sim: GameSim) -> Dictionary:
	var out := {"chiya": 0.0, "cafe": 0.0, "bhatti": 0.0, "bar": 0.0}
	for dish in sim.offered():
		_add(out, Dishes.ALL[dish], 1.0)
	var seen := {}
	for o in sim.layout.objects:
		seen[o.kind] = seen.get(o.kind, 0) + 1
		_add(out, Furniture.KINDS[o.kind], 1.0 / seen[o.kind])
	for part: String in Finishes.PARTS:
		_add(out, Finishes.info(part, sim.layout.look[part]), 0.5)
	return out


static func _add(out: Dictionary, info: Dictionary, share: float) -> void:
	for style: String in info.get("style", {}):
		out[style] += info.style[style] * share


static func of(sim: GameSim) -> String:
	var p := points(sim)
	var best := "pasal"
	for style: String in p:
		if p[style] >= ENOUGH and (best == "pasal" or p[style] > p[best]):
			best = style
	return best


## A café in a lovely room can charge like one.
static func title(sim: GameSim) -> String:
	var style := of(sim)
	return "High-end café" if style == "cafe" and is_fine(sim) else ALL[style].name


static func is_fine(sim: GameSim) -> bool:
	return sim.layout.comfort() >= 8.0


static func price(sim: GameSim) -> float:
	var style := of(sim)
	return ALL[style].price * (1.25 if style == "cafe" and is_fine(sim) else 1.0)
