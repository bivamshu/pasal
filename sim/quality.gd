class_name Quality
extends RefCounted
## The quality formula from section 6 of the design document.


## Combines three parts (0 to 1) and picks the comment for the worst fault.
static func combine(ingredients: float, technique: float, freshness: float,
		faults: Array[Dictionary]) -> Dictionary:
	var worst := minf(ingredients, minf(technique, freshness))
	var score := minf(0.3 * ingredients + 0.5 * technique + 0.2 * freshness, worst + 0.3)
	var note := ""
	var biggest := 0.08
	for f in faults:
		if f.cost > biggest:
			biggest = f.cost
			note = f.note
	return {"score": clampf(score, 0.0, 1.0), "note": note}


static func word(score: float) -> String:
	if score >= 0.88:
		return "Excellent"
	if score >= 0.7:
		return "Good"
	if score >= 0.45:
		return "Okay"
	return "Poor"
