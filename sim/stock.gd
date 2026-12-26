class_name Stock
extends RefCounted
## Ingredients on the shelf, held in batches. The oldest batch is used first.

## pack and use are in the item's unit. keeps: extra days it lasts after the day it was bought.
const ITEMS := {
	"milk": {"name": "Milk", "pack": 500.0, "unit": "ml", "price": 57.0, "keeps": 1, "cold": true},
	"leaves": {"name": "Tea leaves", "pack": 100.0, "unit": "g", "price": 62.0, "keeps": 60, "cold": false},
	"sugar": {"name": "Sugar", "pack": 500.0, "unit": "g", "price": 50.0, "keeps": 60, "cold": false},
	"flour": {"name": "Flour", "pack": 500.0, "unit": "g", "price": 45.0, "keeps": 30, "cold": false},
	"chicken": {"name": "Chicken mince", "pack": 200.0, "unit": "g", "price": 110.0, "keeps": 0, "cold": true},
	"vegetables": {"name": "Onion and tomato", "pack": 500.0, "unit": "g", "price": 50.0, "keeps": 3, "cold": false},
	"noodles": {"name": "Noodles", "pack": 400.0, "unit": "g", "price": 70.0, "keeps": 30, "cold": false},
	"oil": {"name": "Cooking oil", "pack": 500.0, "unit": "ml", "price": 130.0, "keeps": 60, "cold": false},
	"rice": {"name": "Rice", "pack": 1000.0, "unit": "g", "price": 95.0, "keeps": 60, "cold": false},
	"samosa": {"name": "Ready-made samosa", "pack": 10.0, "unit": "pieces", "price": 170.0, "keeps": 0, "cold": false},
	"cake": {"name": "Ready-made cake", "pack": 6.0, "unit": "slices", "price": 420.0, "keeps": 1, "cold": true},
	"beans": {"name": "Coffee beans", "pack": 250.0, "unit": "g", "price": 480.0, "keeps": 30, "cold": false},
	"meat": {"name": "Meat for sekuwa", "pack": 500.0, "unit": "g", "price": 390.0, "keeps": 0, "cold": true},
	"charcoal": {"name": "Charcoal", "pack": 3000.0, "unit": "g", "price": 180.0, "keeps": 60, "cold": false},
	"lemon": {"name": "Lemon and soda", "pack": 6.0, "unit": "glasses", "price": 130.0, "keeps": 4, "cold": true},
	"raksi": {"name": "Raksi", "pack": 1000.0, "unit": "ml", "price": 340.0, "keeps": 60, "cold": false},
	"beer": {"name": "Beer", "pack": 6.0, "unit": "bottles", "price": 1140.0, "keeps": 60, "cold": false},
	"rum": {"name": "Rum", "pack": 750.0, "unit": "ml", "price": 950.0, "keeps": 60, "cold": false},
}
const FRIDGE_DAYS := 2
const POT_MILK := 600.0  ## ml in a pot of pure milk
const SPOON_LEAVES := 4.0
const SPOON_SUGAR := 10.0
const MOMO := {"flour": 12.0, "chicken": 20.0, "vegetables": 10.0}  ## for one momo
const ACHAR := 20.0  ## vegetables for one plate
const CHOP := {"vegetables": 60.0}  ## one portion of cut vegetables
const NOODLES := 100.0  ## for one plate of chowmein
const OIL := 20.0  ## for one wok
const CHOWMEIN := {"noodles": 100.0, "vegetables": 60.0, "oil": 10.0}
const TEA_POT := {"milk": 300.0, "leaves": 12.0, "sugar": 60.0}  ## a good pot, six cups

var batches: Array[Dictionary] = []  ## item, qty, cost (per unit), day


func amount(item: String) -> float:
	var total := 0.0
	for b in batches:
		if b.item == item:
			total += b.qty
	return total


func add(item: String, packs: int, pack_price: float, day: int) -> void:
	var pack: float = ITEMS[item].pack
	batches.append({"item": item, "qty": packs * pack, "cost": pack_price / pack, "day": day})


## Uses up to qty and returns {qty, cost} for what was really there.
func take(item: String, qty: float) -> Dictionary:
	var out := {"qty": 0.0, "cost": 0.0}
	for b in batches:
		if b.item != item or qty <= 0.0:
			continue
		var used := minf(qty, b.qty)
		b.qty -= used
		qty -= used
		out.qty += used
		out.cost += used * b.cost
	batches = batches.filter(func(b: Dictionary) -> bool: return b.qty > 0.01)
	return out


func has(needs: Dictionary, times := 1.0) -> bool:
	return missing(needs, times) == ""


## The first ingredient there is too little of, or "".
func missing(needs: Dictionary, times := 1.0) -> String:
	for item: String in needs:
		if amount(item) < needs[item] * times - 0.01:
			return item
	return ""


func portions(needs: Dictionary) -> int:
	var n := INF
	for item: String in needs:
		n = minf(n, (amount(item) + 0.01) / needs[item])
	return floori(n)


func worth() -> float:
	var total := 0.0
	for b in batches:
		total += b.qty * b.cost
	return total


static func last_day(item: String, bought: int, fridge: bool) -> int:
	return bought + ITEMS[item].keeps + (FRIDGE_DAYS if fridge and ITEMS[item].cold else 0)


## Days until the oldest batch goes off: 0 means it must be used today. -1 when there is none.
func days_left(item: String, today: int, fridge: bool) -> int:
	var best := -1
	for b in batches:
		if b.item == item:
			var left := last_day(item, b.day, fridge) - today
			best = left if best < 0 else mini(best, left)
	return best


## Throws out everything that will not be good after today. Returns {value, names}.
func spoil(today: int, fridge: bool) -> Dictionary:
	var value := 0.0
	var names: Array[String] = []
	var keep: Array[Dictionary] = []
	for b in batches:
		if last_day(b.item, b.day, fridge) > today:
			keep.append(b)
			continue
		value += b.qty * b.cost
		var n: String = ITEMS[b.item].name.to_lower()
		if b.qty * b.cost > 5.0 and n not in names:
			names.append(n)
	batches = keep
	return {"value": value, "names": names}
