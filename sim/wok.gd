class_name Wok
extends RefCounted
## Stir-frying: fierce heat, and food that must never lie still.

const PLATES := 2

var flame_level := 0
var temp := 20.0
var oil := false
var sauce := false
var chops: Array[float] = []  ## cutting quality of each portion of vegetables inside
var noodles := 0  ## portions of noodles, or of rice
var rice := false
var cooked := 0.0  ## 1.0 is just done
var burnt := 0.0
var soggy := 0.0
var still := 0.0  ## seconds since the food last moved


func flame() -> float:
	return TeaPot.FLAMES[flame_level]


func is_hot() -> bool:
	return temp >= 150.0


func has_food() -> bool:
	return noodles > 0 or not chops.is_empty()


func tick(dt: float) -> void:
	temp += flame() * 26.0 * dt
	temp -= (temp - 20.0) * 0.09 * dt
	temp = clampf(temp, 20.0, 280.0)
	if not has_food():
		return
	still += dt
	cooked += dt / 13.0 * clampf((temp - 90.0) / 90.0, 0.0, 1.2)
	if temp < 130.0 and cooked > 0.05:
		soggy += dt * 0.03
	if still > 1.4 and temp > 150.0:
		burnt += dt * (0.17 if oil else 0.3)
	if cooked > 1.4:
		burnt += dt * 0.08


func stir() -> void:
	still = 0.0


func empty() -> void:
	oil = false
	sauce = false
	chops.clear()
	noodles = 0
	rice = false
	cooked = 0.0
	burnt = 0.0
	soggy = 0.0
	still = 0.0


## The part of the quality that is settled when it leaves the wok.
func result() -> Dictionary:
	var chop := 0.0
	for c in chops:
		chop += c / maxf(chops.size(), 1.0)
	return {"raw": clampf((0.9 - cooked) * 2.0, 0.0, 1.0), "burnt": clampf(burnt, 0.0, 0.9),
		"soggy": clampf(soggy, 0.0, 0.5), "chop": chop, "sauce": sauce, "veg": minf(chops.size() / maxf(noodles, 1.0), 1.0)}


static func judge(r: Dictionary, age: float) -> Dictionary:
	var fry := clampf(1.0 - r.raw - r.burnt - r.soggy, 0.0, 1.0)
	var ingredients: float = (1.0 if r.sauce else 0.45) * (0.4 + 0.6 * r.veg) * (1.0 - 0.7 * r.burnt) * (1.0 - 0.5 * r.raw)
	var freshness := clampf(1.0 - maxf(age - 30.0, 0.0) / 90.0, 0.0, 1.0)
	var faults: Array[Dictionary] = [
		{"cost": r.raw, "note": "half raw"},
		{"cost": r.burnt, "note": "burnt at the bottom"},
		{"cost": r.soggy, "note": "soggy, the wok was too cool"},
		{"cost": 0.0 if r.sauce else 0.4, "note": "bland, where is the sauce?"},
		{"cost": (1.0 - r.veg) * 0.4, "note": "hardly any vegetables"},
		{"cost": (1.0 - r.chop) * 0.35, "note": "the vegetables were cut any old how"},
		{"cost": (1.0 - freshness) * 0.6, "note": "gone cold"},
	]
	return Quality.combine(ingredients, 0.25 * r.chop + 0.75 * fry, freshness, faults)
