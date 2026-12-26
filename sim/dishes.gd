class_name Dishes
extends RefCounted
## What can go on the menu board, and who likes it.

## from: the first day it is known. learn: what the recipe costs. Without it, the dish is taught for free.
## with: the furniture or equipment it needs. needs: ingredients for one. shelf: where it waits.
## drink and color tell the view how to draw it. alcohol needs a licence, and is never sold to students.
const ALL := {
	"tea": {"name": "Milk tea", "nepali": "चिया", "price": 40, "from": 1, "eat": 9.0, "shelf": "cups", "needs": {"milk": 50.0, "leaves": 2.0, "sugar": 10.0},
		"color": "b9804f", "style": {"chiya": 2.0}},
	"momo": {"name": "Chicken momo", "nepali": "मोमो", "price": 180, "from": 2, "eat": 13.0, "shelf": "plates", "needs": {"flour": 60.0, "chicken": 100.0, "vegetables": 70.0},
		"color": "f3e2bd", "style": {"bhatti": 0.5}},
	"black": {"name": "Black tea", "nepali": "कालो चिया", "price": 30, "from": 3, "eat": 8.0, "shelf": "cups", "needs": {"leaves": 2.0, "sugar": 10.0},
		"color": "7a3415", "style": {"chiya": 2.0}},
	"chowmein": {"name": "Chowmein", "nepali": "चाउमिन", "price": 130, "from": 6, "eat": 12.0, "shelf": "plates", "with": "wok", "needs": {"noodles": 100.0, "vegetables": 60.0, "oil": 10.0},
		"color": "d9a24a"},
	"fried_rice": {"name": "Fried rice", "nepali": "फ्राइड राइस", "price": 150, "from": 3, "learn": 500, "eat": 12.0, "shelf": "plates", "with": "wok", "needs": {"rice": 120.0, "vegetables": 60.0, "oil": 10.0},
		"color": "efe3bf", "how": "Made in the wok like chowmein, with rice in place of noodles."},
	"samosa": {"name": "Samosa", "nepali": "समोसा", "price": 40, "from": 3, "learn": 200, "eat": 8.0, "shelf": "display", "with": "display", "needs": {"samosa": 1.0},
		"color": "d49a4c", "style": {"chiya": 2.0}, "how": "Bought hot in the morning, sold from the display case."},
	"cake": {"name": "Cake slice", "nepali": "केक", "price": 140, "from": 3, "learn": 400, "eat": 12.0, "shelf": "display", "with": "display", "needs": {"cake": 1.0},
		"color": "8a4f35", "style": {"cafe": 2.0}, "how": "From the bakery, sold from the display case."},
	"coffee": {"name": "Black coffee", "nepali": "कफी", "price": 100, "from": 3, "learn": 800, "eat": 14.0, "shelf": "cups", "with": "coffee_machine", "needs": {"beans": 16.0},
		"color": "3a1e12", "style": {"cafe": 2.0}, "how": "Hold the lever, and stop while the stream is still golden."},
	"latte": {"name": "Latte", "nepali": "लाते", "price": 150, "from": 3, "learn": 1200, "eat": 15.0, "shelf": "cups", "with": "coffee_machine", "needs": {"beans": 16.0, "milk": 120.0},
		"color": "c79a6b", "style": {"cafe": 3.0}, "how": "A shot of coffee, and milk steamed until it is hot but not boiling."},
	"sekuwa": {"name": "Sekuwa", "nepali": "सेकुवा", "price": 270, "from": 3, "learn": 900, "eat": 15.0, "shelf": "plates", "with": "grill", "needs": {"meat": 120.0, "charcoal": 150.0},
		"color": "8f4a2a", "style": {"bhatti": 3.0}, "how": "Skewers over charcoal. Turn them once, before they burn."},
	"soda": {"name": "Lemon soda", "nepali": "लेमन सोडा", "price": 90, "from": 3, "learn": 300, "eat": 9.0, "shelf": "cups", "with": "bar", "needs": {"lemon": 1.0},
		"color": "e6e08a", "cold": true, "style": {"bar": 0.5, "cafe": 0.5}, "how": "Poured at the bar, up to the line."},
	"raksi": {"name": "Raksi", "nepali": "रक्सी", "price": 130, "from": 3, "learn": 500, "eat": 16.0, "shelf": "cups", "with": "bar", "alcohol": true, "needs": {"raksi": 100.0},
		"color": "e8eef0", "cold": true, "style": {"bhatti": 3.0}, "how": "Poured from the kettle at the bar, up to the line."},
	"beer": {"name": "Beer", "nepali": "बियर", "price": 310, "from": 3, "learn": 500, "eat": 20.0, "shelf": "cups", "with": "bar", "alcohol": true, "needs": {"beer": 1.0},
		"color": "e0a030", "cold": true, "style": {"bar": 2.0, "bhatti": 1.0}, "how": "Poured at the bar. It foams, so go gently at the top."},
	"cocktail": {"name": "Rum cocktail", "nepali": "ककटेल", "price": 330, "from": 3, "learn": 1500, "eat": 20.0, "shelf": "cups", "with": "bar", "alcohol": true, "needs": {"rum": 60.0, "lemon": 1.0},
		"color": "d9603f", "cold": true, "style": {"bar": 3.0}, "how": "Shake it well, then pour."},
}
const TASTE := {
	"student": {"tea": 0.3, "black": 0.05, "momo": 0.4, "chowmein": 0.5, "fried_rice": 0.35, "samosa": 0.35, "cake": 0.2, "coffee": 0.15, "latte": 0.35, "sekuwa": 0.15, "soda": 0.3},
	"office": {"tea": 0.45, "black": 0.15, "momo": 0.35, "chowmein": 0.25, "fried_rice": 0.3, "samosa": 0.2, "cake": 0.25, "coffee": 0.4, "latte": 0.35, "sekuwa": 0.25, "soda": 0.15, "beer": 0.3, "cocktail": 0.25},
	"elder": {"tea": 0.6, "black": 0.35, "momo": 0.12, "chowmein": 0.05, "fried_rice": 0.05, "samosa": 0.3, "sekuwa": 0.15, "raksi": 0.3},
	"worker": {"tea": 0.4, "black": 0.12, "momo": 0.3, "chowmein": 0.45, "fried_rice": 0.35, "samosa": 0.25, "sekuwa": 0.45, "soda": 0.1, "raksi": 0.45, "beer": 0.3},
	"tourist": {"tea": 0.25, "black": 0.1, "momo": 0.5, "chowmein": 0.15, "fried_rice": 0.15, "samosa": 0.15, "cake": 0.3, "coffee": 0.5, "latte": 0.45, "sekuwa": 0.25, "soda": 0.2, "raksi": 0.15, "beer": 0.45, "cocktail": 0.4},
}
## How strongly each group minds a high price.
const THRIFT := {"student": 5.0, "office": 2.5, "elder": 4.0, "worker": 4.0, "tourist": 1.8}


## Chance that someone accepts a price. A good name lets you ask up to 30% more; so does the right kind of place.
static func accepts(dish: String, price: float, group: String, reputation: float, place := 1.0) -> float:
	var fair: float = ALL[dish].price * (1.0 + 0.3 * reputation) * place
	return exp(-THRIFT[group] * maxf(price / fair - 1.0, 0.0))


## What the price does to how they feel afterwards: a bargain pleases, a steep bill does not.
static func value(dish: String, price: float) -> float:
	return clampf((1.0 - price / ALL[dish].price) * 0.4, -0.15, 0.08)
