class_name Regulars
extends RefCounted
## People who come back, remember, and sometimes ask to pay later.

## first and every: the days they visit. likes: what they order, best first. asks: on which visits they ask for credit.
## pays: chance on each later visit that they settle what they owe.
const CAST := {
	"krishna": {"name": "Krishna ba", "group": "elder", "look": 0, "first": 1, "every": 1, "likes": ["tea", "black"],
		"asks": [], "pays": 1.0, "about": "Taught at the school for forty years.",
		"talk": [
			"So the shutter is open again. Good. A street without tea is only a road.",
			"I taught half this street to read. The other half says I tried.",
			"Watch the milk, not the clock. It rises when you look away.",
			"My wife made tea on this very corner once. Yours is nearly as good.",
			"When the radio talks about the border, buy gas. I have seen it before.",
			"A shop is not its furniture. It is who says namaste when you walk in.",
			"I told them at the temple that you are staying. You are, are you not?"]},
	"deepak": {"name": "Deepak dai", "group": "worker", "look": 5, "first": 3, "every": 3, "likes": ["black", "momo", "tea"],
		"asks": [2, 3, 5], "pays": 0.12, "about": "Drives a taxi. Always has a plan.",
		"talk": [
			"Best tea on my route, and I know every route.",
			"I am this close to buying a second car. This close.",
			"Money comes, money goes. Mostly it goes, brother.",
			"I drove a minister once. He did not tip either.",
			"You are good people. I tell every passenger about this place."]},
	"sanu": {"name": "Sanu", "group": "student", "look": 1, "first": 4, "every": 2, "likes": ["chowmein", "momo", "tea"],
		"asks": [1, 4], "pays": 0.6, "about": "Studies engineering at the college.",
		"talk": [
			"We have exams until Friday. I am running on tea.",
			"Our hostel cook boils everything. Everything.",
			"My father sends money on the first. It is never the first.",
			"I told my class about you. They eat a lot. Sorry in advance.",
			"When I build bridges, I will bring the whole team here."]},
	"sarita": {"name": "Sarita didi", "group": "office", "look": 4, "first": 5, "every": 2, "likes": ["tea", "momo"],
		"asks": [], "pays": 1.0, "about": "Runs the accounts at the office upstairs.",
		"talk": [
			"I have eleven minutes. Surprise me.",
			"Write everything down. The shops that close are the ones that guess.",
			"The office drinks thirty cups a day, all of it terrible.",
			"If you can be quick on a Friday, I will bring the whole floor."]},
}
const FRIENDS := {"sanu": 3, "sarita": 3}  ## how many they bring once they trust you


static func fresh() -> Dictionary:
	var out := {}
	for id: String in CAST:
		out[id] = {"visits": 0, "trust": 0.4, "debt": 0.0, "talks": 0}
	return out


static func coming(day: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in CAST:
		if day >= CAST[id].first and (day - CAST[id].first) % int(CAST[id].every) == 0:
			out.append(id)
	return out
