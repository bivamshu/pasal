class_name Grill
extends RefCounted
## Skewers over charcoal. Each side needs its time, and only the side facing down cooks.

const SLOTS := 6
const PER_PLATE := 3
const SIDE_SECONDS := 8.0

var skewers: Array[Dictionary] = []  ## a, b: how done each side is (1.0 is right), down: which one faces the fire


func tick(dt: float) -> void:
	for s in skewers:
		s[s.down] += dt / SIDE_SECONDS


func turn(i: int) -> void:
	skewers[i].down = "b" if skewers[i].down == "a" else "a"


static func side_score(v: float) -> float:
	if v < 0.85:
		return clampf(v / 0.85, 0.0, 1.0) ** 2
	return clampf(1.0 - (v - 1.35) * 1.4, 0.0, 1.0)


static func score(s: Dictionary) -> float:
	return minf(side_score(s.a), side_score(s.b)) * 0.6 + (side_score(s.a) + side_score(s.b)) * 0.2


func is_done(i: int) -> bool:
	return skewers[i].a >= 0.85 and skewers[i].b >= 0.85


static func judge(three: Array) -> Dictionary:
	var total := 0.0
	var raw := 0.0
	var burnt := 0.0
	for s: Dictionary in three:
		total += score(s) / three.size()
		raw = maxf(raw, 0.85 - minf(s.a, s.b))
		burnt = maxf(burnt, maxf(s.a, s.b) - 1.35)
	var faults: Array[Dictionary] = [{"cost": raw, "note": "raw on one side"}, {"cost": burnt, "note": "burnt black"}]
	return Quality.combine(1.0, total, 1.0, faults)
