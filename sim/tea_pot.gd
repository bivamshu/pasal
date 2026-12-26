class_name TeaPot
extends RefCounted
## A saucepan of milk tea. Volumes are fractions of a full pot, which makes six cups.

const CUPS := 6.0
const IDEAL_LEAVES := 3.0  ## spoons for a full pot
const IDEAL_SUGAR := 6.0  ## spoons for a full pot
const FLAMES: Array[float] = [0.0, 0.2, 0.55, 1.0]

var water := 0.0
var milk := 0.0
var leaves := 0.0
var sugar := 0.0
var flame_level := 0
var temp := 20.0
var foam := 0.0
var strength := 0.0
var boil_overs := 0
var age := 0.0  ## seconds since the tea was ready


func volume() -> float:
	return water + milk


## No milk in it yet: this is black tea, and can still become milk tea.
func is_black() -> bool:
	return milk < 0.1 * volume()


func flame() -> float:
	return FLAMES[flame_level]


func is_boiling() -> bool:
	return temp >= 97.0 and volume() > 0.02


func is_ready() -> bool:
	return strength >= 0.8 and volume() > 0.02


## Advances the pot. Returns true on the moment it boils over.
func tick(dt: float) -> bool:
	var v := volume()
	if v <= 0.02:
		temp = move_toward(temp, 20.0, 12.0 * dt)
		foam = 0.0
		return false
	temp += flame() * 10.0 / (0.35 + v) * dt
	temp -= (temp - 20.0) * 0.012 * dt * (3.0 if flame_level == 0 else 1.0)
	temp = clampf(temp, 20.0, 100.0)
	if leaves > 0.0:
		var concentration := leaves / (IDEAL_LEAVES * v)
		var heat := clampf((temp - 80.0) / 17.0, 0.0, 1.0)
		# Once brewed, a low flame keeps tea without turning it bitter for a good while.
		var rate := 0.08 if strength < 1.0 else (0.022 if flame_level > 1 else 0.004)
		strength += dt * rate * concentration * heat
	if is_ready():
		age += dt * (0.2 if temp >= 70.0 else 1.0)  # hot tea keeps, cool tea goes stale
	if is_boiling() and milk > 0.05:
		foam += (flame() - 0.25) * 0.34 * dt * (0.5 + milk / v)
	else:
		foam -= 0.4 * dt
	foam = maxf(foam, 0.0)
	if foam >= 1.0:
		_scale_contents(0.75)
		foam = 0.15
		flame_level = 0
		boil_overs += 1
		return true
	return false


func add_water(amount: float) -> float:
	var added := minf(amount, 1.0 - volume())
	_mix(added, 20.0)
	water += added
	return added


func add_milk(amount: float) -> float:
	var added := minf(amount, 1.0 - volume())
	_mix(added, 20.0)
	milk += added
	return added


## Takes tea out of the pot. Returns the amount taken.
func take(amount: float) -> float:
	var v := volume()
	var taken := minf(amount, v)
	if v > 0.0:
		_scale_contents((v - taken) / v)
	if volume() < 0.02:
		empty()
	return taken


func empty() -> void:
	water = 0.0
	milk = 0.0
	leaves = 0.0
	sugar = 0.0
	strength = 0.0
	foam = 0.0
	age = 0.0
	boil_overs = 0
	flame_level = 0


## Quality of the tea as it stands: score from 0 to 1 and one plain comment.
func judge() -> Dictionary:
	var v := volume()
	if v <= 0.02:
		return {"score": 0.0, "note": "the pot is empty"}
	var faults: Array[Dictionary] = []
	var milk_share := milk / v
	var black := is_black()
	faults.append({"cost": 0.0 if black else clampf((0.35 - milk_share) * 2.2, 0.0, 0.8), "note": "needs more milk"})
	faults.append({"cost": clampf((milk_share - 0.68) * 1.6, 0.0, 0.5), "note": "too milky"})
	var sweet := sugar / (IDEAL_SUGAR * v)
	faults.append({"cost": clampf((0.65 - sweet) * 0.7, 0.0, 0.45), "note": "not sweet enough"})
	faults.append({"cost": clampf((sweet - 1.45) * 0.5, 0.0, 0.6), "note": "far too sweet"})
	var ingredients := 1.0
	for f in faults:
		ingredients -= f.cost
	ingredients = clampf(ingredients, 0.0, 1.0)

	var technique_faults: Array[Dictionary] = [
		{"cost": clampf((0.85 - strength) * 1.4, 0.0, 1.0), "note": "watery, needed longer on the boil"},
		{"cost": clampf((strength - 1.35) * 0.9, 0.0, 0.8), "note": "bitter, boiled too long"},
		{"cost": minf(boil_overs * 0.18, 0.5), "note": "tasted of burnt milk"},
	]
	var technique := 1.0
	for f in technique_faults:
		technique -= f.cost
	technique = clampf(technique, 0.0, 1.0)
	faults.append_array(technique_faults)

	var freshness := clampf(1.0 - maxf(age - 45.0, 0.0) / 120.0, 0.0, 1.0)
	faults.append({"cost": (1.0 - freshness) * 0.6, "note": "tasted like it had been sitting"})
	return Quality.combine(ingredients, technique, freshness, faults)


func _mix(added: float, added_temp: float) -> void:
	var v := volume()
	if v + added > 0.0:
		temp = (temp * v + added_temp * added) / (v + added) if v > 0.02 else added_temp


func _scale_contents(k: float) -> void:
	water *= k
	milk *= k
	leaves *= k
	sugar *= k
