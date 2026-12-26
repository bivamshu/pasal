class_name Steamer
extends RefCounted
## A steamer for momo. The batch cooks only while the lid is on and steam is up.

const CAPACITY := 20
const COOK_SECONDS := 24.0

var folds: Array[float] = []  ## fold quality of each momo inside
var flame_level := 0
var temp := 20.0
var lid := true
var doneness := 0.0  ## 1.0 is just cooked


func flame() -> float:
	return TeaPot.FLAMES[flame_level]


func has_steam() -> bool:
	return temp >= 92.0


func tick(dt: float) -> void:
	temp += flame() * 9.0 * dt
	temp -= (temp - 20.0) * (0.06 if flame_level == 0 else 0.015) * dt
	if not lid:
		temp -= 9.0 * dt
	temp = clampf(temp, 20.0, 100.0)
	if folds.is_empty():
		doneness = 0.0
	elif lid and has_steam():
		doneness += dt / COOK_SECONDS


func can_load() -> bool:
	return folds.size() < CAPACITY and (folds.is_empty() or doneness < 0.15)


## Judges one plate made from the given folds.
func judge(plate_folds: Array[float], achar: bool, age: float) -> Dictionary:
	var fold := 0.0
	for f in plate_folds:
		fold += f
	fold /= maxf(plate_folds.size(), 1.0)
	var raw := clampf((0.92 - doneness) * 2.5, 0.0, 1.0)
	var torn := clampf((doneness - 1.6) * 0.8, 0.0, 0.8)
	return judge_plate(fold, raw, torn, achar, age)


static func judge_plate(fold: float, raw: float, torn: float, achar: bool, age: float) -> Dictionary:
	var steam := clampf(1.0 - raw - torn, 0.0, 1.0)
	var technique := 0.4 * fold + 0.6 * steam
	if raw > 0.35:
		technique = minf(technique, 0.25)
	var ingredients := 1.0 if achar else 0.3
	var freshness := clampf(1.0 - maxf(age - 30.0, 0.0) / 90.0, 0.0, 1.0)
	var faults: Array[Dictionary] = [
		{"cost": raw, "note": "still raw in the middle"},
		{"cost": torn, "note": "steamed until the skins tore"},
		{"cost": (1.0 - fold) * 0.5, "note": "the folds leaked"},
		{"cost": 0.0 if achar else 0.4, "note": "where is the achar?"},
		{"cost": (1.0 - freshness) * 0.6, "note": "gone cold"},
	]
	return Quality.combine(ingredients, technique, freshness, faults)
