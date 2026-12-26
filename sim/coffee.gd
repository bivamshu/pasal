class_name Coffee
extends RefCounted
## One shot of coffee, and a jug of milk.

const SHOT_SECONDS := 5.0  ## to a full shot
const MILK_SECONDS := 4.5  ## to hot milk

var shot := 0.0  ## 1.0 is a good full shot, more is bitter
var milk := 0.0  ## 1.0 is hot and silky, above 1.2 it has boiled
var holding := ""


func tick(dt: float) -> void:
	if holding == "shot":
		shot = minf(shot + dt / SHOT_SECONDS, 1.8)
	elif holding == "milk":
		milk = minf(milk + dt / MILK_SECONDS, 1.6)


func empty() -> void:
	shot = 0.0
	milk = 0.0
	holding = ""


static func _off(v: float) -> float:
	return clampf((absf(v - 1.0) - 0.08) * 2.2, 0.0, 1.0)


func judge(latte: bool) -> Dictionary:
	var technique := 1.0 - _off(shot)
	var faults: Array[Dictionary] = [
		{"cost": _off(shot), "note": "thin, the shot was cut short" if shot < 1.0 else "bitter, the shot ran too long"}]
	if latte:
		technique = 0.5 * technique + 0.5 * (1.0 - _off(milk))
		faults.append({"cost": _off(milk), "note": "the milk was barely warm" if milk < 1.0 else "the milk was boiled"})
	return Quality.combine(1.0, technique, 1.0, faults)
