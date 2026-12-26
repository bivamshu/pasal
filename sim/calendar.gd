class_name Calendar
extends RefCounted
## What happens on the street, and when. The pattern repeats every eight weeks.

const CYCLE := 56
const SHORTAGES := [[10, 13], [38, 41]]  ## first and last days without enough gas
const MILK_RISE := 15
const FESTIVALS := {
	"holi": {"name": "Holi", "days": [9, 9], "crowd": 1.25, "tips": 1.5, "likes": ["soda", "samosa", "beer"],
		"before": "Holi is tomorrow. Wear something you do not like.", "today": "Holi! Everyone is one colour or another. They will be thirsty."},
	"jatra": {"name": "Street jatra", "days": [20, 20], "crowd": 1.5, "tips": 2.0, "likes": ["raksi", "momo"],
		"before": "The street jatra is tomorrow. Half the city will walk past your door.", "today": "The street jatra is today. Expect a crowd, and better tips."},
	"dashain": {"name": "Dashain", "days": [28, 30], "crowd": 0.75, "tips": 3.0, "likes": ["sekuwa", "raksi"],
		"before": "Dashain begins tomorrow. Many will go home to their villages.", "today": "Dashain. The street is quiet, and those who stayed are generous."},
	"tihar": {"name": "Tihar", "days": [35, 36], "crowd": 1.35, "tips": 1.5, "likes": ["cake", "tea"],
		"before": "Tihar is tomorrow. Buy sweets. Light the lamps.", "today": "Tihar. Lamps in every doorway, and everyone wants something sweet."},
	"losar": {"name": "Losar", "days": [44, 44], "crowd": 1.25, "tips": 1.5, "likes": ["momo", "black"],
		"before": "Losar is tomorrow. New flags are going up.", "today": "Losar. New flags, new clothes, and a great deal of momo."},
	"new_year": {"name": "New Year", "days": [51, 51], "crowd": 1.5, "tips": 2.0, "likes": ["cocktail", "beer", "cake", "chowmein"],
		"before": "New Year is tomorrow.", "today": "Happy New Year! Everyone is out, and nobody wants to cook."},
}


static func date(day: int) -> int:
	return (day - 1) % CYCLE + 1


static func gas_short(day: int) -> bool:
	return SHORTAGES.any(func(s: Array) -> bool: return date(day) >= s[0] and date(day) <= s[1])


## Today's festival, or "".
static func festival_name(day: int) -> String:
	for id: String in FESTIVALS:
		if date(day) >= FESTIVALS[id].days[0] and date(day) <= FESTIVALS[id].days[1]:
			return id
	return ""


static func festival(day: int) -> bool:
	return festival_name(day) != ""


## Football every fourth evening. It only matters to a shop with a television.
static func match_day(day: int) -> bool:
	return day >= 4 and day % 4 == 0


## Milk goes up for good the first time, and stays there.
static func price_factor(item: String, day: int) -> float:
	if item == "milk" and day >= MILK_RISE:
		return 1.3
	if item == "gas" and gas_short(day):
		return 1.5
	return 1.0


static func crowd(day: int) -> float:
	var f := festival_name(day)
	return FESTIVALS[f].crowd if f != "" else 1.0


static func tips(day: int) -> float:
	var f := festival_name(day)
	return FESTIVALS[f].tips if f != "" else 1.0


static func craving(dish: String, day: int) -> float:
	var f := festival_name(day)
	return 1.8 if f != "" and dish in FESTIVALS[f].likes else 1.0


## Things worth knowing this morning.
static func news(day: int) -> Array[String]:
	var out: Array[String] = []
	if gas_short(day):
		out.append("Gas is short in the valley. Only half-filled cylinders are sold, and dear.")
	elif gas_short(day + 1):
		out.append("The radio says tankers are stuck at the border. Gas will be short from tomorrow.")
	if day == MILK_RISE:
		out.append("The dairy has raised the price of milk.")
	elif day == MILK_RISE - 1:
		out.append("People say milk will cost more from tomorrow.")
	var now := festival_name(day)
	var next := festival_name(day + 1)
	if now != "" and festival_name(day - 1) != now:
		out.append(FESTIVALS[now].today)
	elif next != "" and next != now:
		out.append(FESTIVALS[next].before)
	return out
