class_name Books
extends RefCounted
## The shopkeeper's papers: market list, khata, menu board, news, closing page and ending. Drawn on the Hud's sheet.

const QUIET := Color("75685a")


# --- Market -----------------------------------------------------------------

static func market(hud: Hud, sim: GameSim, kirana: bool) -> void:
	var box := hud.sheet(800, true)
	_title(box, "Kirana next door" if kirana else "Morning market", 34)
	var hint := "Dearer than the market, but it is right here." if kirana else _forecast(sim)
	_text(box, hint, 18, QUIET)
	var order := {}
	var goods := goods_for(sim, kirana)
	var grid := _grid(_list(box, goods.size(), 9, 800, 330), 5, 22)
	for head: String in ["", "Good for", "On the shelf", "Price", "Buy"]:
		Ui.label(grid, 15, QUIET).text = head
	var counts := {}
	var foot := {}
	var refresh := func() -> void:
		var total := 0.0
		for item: String in goods:
			total += sim.price_of(item, kirana) * order.get(item, 0)
			counts[item].text = str(order.get(item, 0))
		var makes: Array[String] = ["%d cups of tea" % (_portions(sim, order, Stock.TEA_POT) * 6.0)]
		if sim.menu.has("momo"):
			makes.append("%d plates of momo" % floori(_portions(sim, order, Stock.MOMO) / GameSim.PLATE))
		if sim.menu.has("chowmein"):
			makes.append("%d of chowmein" % floori(_portions(sim, order, Stock.CHOWMEIN)))
		for dish: String in sim.menu:
			if Dishes.ALL[dish].has("learn") and sim.missing_for(dish) == "":
				makes.append("%d %s" % [floori(_portions(sim, order, Dishes.ALL[dish].needs)), Dishes.ALL[dish].name.to_lower()])
		foot.makes.text = "Enough for about %s." % (makes[0] if makes.size() == 1 else ", ".join(makes.slice(0, -1)) + " or " + makes[-1])
		foot.buy.text = "Buy for %s" % Ui.rupees(total)
		foot.cash.text = "%s in hand, %s after this." % [Ui.rupees(sim.cash), Ui.rupees(sim.cash - total)]
		foot.cash.add_theme_color_override("font_color", Ui.RED if total > sim.cash else Ui.INK)
	for item: String in goods:
		if item == "gas":
			Ui.wide(Ui.label(grid, 20), 210).text = "Gas, half a cylinder" if Calendar.gas_short(sim.day) else "Gas cylinder"
			Ui.wide(Ui.label(grid, 18), 110).text = "until empty"
			Ui.wide(Ui.label(grid, 18, Ui.RED if sim.gas.size() < 2 and sim.gas[0] < GameSim.GAS_FULL * 0.35 else Ui.INK), 150).text = "%s%s" % [sim.gas_feel(), ", and a spare" if sim.gas.size() > 1 else ""]
		else:
			var info: Dictionary = Stock.ITEMS[item]
			Ui.wide(Ui.label(grid, 20), 210).text = "%s, %d %s" % [info.name, info.pack, info.unit]
			var keeps := Stock.last_day(item, 0, sim.has_fridge())
			Ui.wide(Ui.label(grid, 18, Ui.RED if keeps == 0 else Ui.INK), 110).text = _keeps(keeps)
			Ui.wide(Ui.label(grid, 18), 150).text = _shelf(sim, item)
		Ui.wide(Ui.label(grid, 18), 60).text = Ui.rupees(sim.price_of(item, kirana))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		grid.add_child(row)
		var less := Ui.button(row, "-", 17)
		counts[item] = Ui.wide(Ui.label(row, 20), 26)
		counts[item].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var more := Ui.button(row, "+", 17)
		less.pressed.connect(func() -> void:
			order[item] = maxi(order.get(item, 0) - 1, 0)
			refresh.call())
		more.pressed.connect(func() -> void:
			order[item] = mini(order.get(item, 0) + 1, 1 if item == "gas" else 20)
			refresh.call())
	if not kirana:
		for what: String in GameSim.EQUIPMENT:
			var e: Dictionary = GameSim.EQUIPMENT[what]
			if what == "licence" or sim.equipment.has(what) or sim.day < e.from or (what == "induction" and sim.day < 8):
				continue
			var line := _row(box)
			_text(line, e.help, 18, QUIET, 420)
			Ui.button(line, "%s, %s" % [e.name, Ui.rupees(e.price)], 17).pressed.connect(func() -> void:
				var got := sim.command(0, &"equip", {"what": what})
				if got.ok:
					market(hud, sim, kirana)
				else:
					foot.cash.text = got.why[0].to_upper() + got.why.substr(1) + ".")
	foot.makes = _text(box, "", 19)
	foot.cash = _text(box, "", 19)
	var buttons := _row(box)
	foot.buy = Ui.button(buttons, "")
	foot.buy.pressed.connect(func() -> void:
		var r := sim.command(0, &"buy", {"items": order, "kirana": kirana})
		if r.ok:
			hud.resume_pressed.emit()
		else:
			foot.cash.text = r.why[0].to_upper() + r.why.substr(1) + ".")
	if not kirana and not sim.last_order.is_empty():
		Ui.button(buttons, "Same as last time").pressed.connect(func() -> void:
			order.clear()
			for item: String in sim.last_order:
				if item in goods:
					order[item] = int(sim.last_order[item])
			refresh.call())
	Ui.button(buttons, "Leave").pressed.connect(func() -> void: hud.resume_pressed.emit())
	refresh.call()


## Only what the shop can use, so the first morning is a short list.
static func goods_for(sim: GameSim, kirana: bool) -> Array[String]:
	var used := {"milk": true, "leaves": true, "sugar": true}
	for dish: String in sim.menu:
		if sim.missing_for(dish) == "":
			used.merge(Dishes.ALL[dish].needs)
	var goods: Array[String] = []
	for item: String in Stock.ITEMS:
		if used.has(item):
			goods.append(item)
	if not (kirana and Calendar.gas_short(sim.day)):
		goods.append("gas")
	return goods


static func _forecast(sim: GameSim) -> String:
	var t := "About %d people should come today." % sim.expected_visitors()
	if sim.history.is_empty():
		return t + (" They will all want tea." if sim.day == 1 else "")
	var wanted: Dictionary = sim.history[-1].get("wanted", {})
	var parts: Array[String] = []
	for dish: String in wanted:
		parts.append("%d %s" % [wanted[dish], Dishes.ALL[dish].name.to_lower()])
	return t + ("" if parts.is_empty() else " Yesterday they ordered %s." % ", ".join(parts))


static func _portions(sim: GameSim, order: Dictionary, needs: Dictionary) -> float:
	var n := INF
	for item: String in needs:
		n = minf(n, (sim.stock.amount(item) + order.get(item, 0) * Stock.ITEMS[item].pack) / needs[item])
	return n


static func _keeps(days: int) -> String:
	return "today only" if days == 0 else ("2 days" if days == 1 else ("weeks" if days > 14 else "%d days" % (days + 1)))


static func _shelf(sim: GameSim, item: String) -> String:
	var have := sim.stock.amount(item)
	if have < 1.0:
		return "none"
	var left := sim.stock.days_left(item, sim.day, sim.has_fridge())
	return "%d %s%s" % [have, Stock.ITEMS[item].unit, ", use today" if left == 0 else ""]


# --- Khata ------------------------------------------------------------------

static func khata(hud: Hud, sim: GameSim, page := "Money") -> void:
	var box := hud.sheet(820, true)
	_title(box, "Khata", 34)
	var tabs := _row(box)
	for name: String in ["Money", "Shelf", "People"]:
		var b := Ui.button(tabs, name, 18)
		b.modulate.a = 1.0 if name == page else 0.55
		b.pressed.connect(func() -> void: khata(hud, sim, name))
	var cols := _row(box, 40)
	cols.custom_minimum_size.y = 330
	match page:
		"Money":
			_money_page(hud, sim, cols)
		"Shelf":
			_shelf_page(sim, cols)
		"People":
			_people_page(hud, sim, cols)
	var b := Ui.button(box, "Close the book")
	b.pressed.connect(func() -> void: hud.resume_pressed.emit())
	b.grab_focus()


static func _column(cols: Node, heading: String) -> VBoxContainer:
	var c := VBoxContainer.new()
	cols.add_child(c)
	Ui.label(c, 21, Ui.RED).text = heading
	return c


static func _money_page(hud: Hud, sim: GameSim, cols: Node) -> void:
	var left := _column(cols, "Cash today")
	var right := _column(cols, "The last days")
	var grid := _grid(left, 2, 24)
	for e in sim.ledger.filter(func(l: Dictionary) -> bool: return l.day == sim.day).slice(-9):
		Ui.label(grid, 18).text = e.what
		_money(grid, e.amount, 18)
	Ui.label(grid, 18).text = "In hand"
	Ui.label(grid, 18).text = Ui.rupees(sim.cash)
	_week(right, sim)
	_text(right, _rent_line(sim), 18, Ui.INK, 380)
	if sim.loan > 0.0:
		_text(right, _loan_line(sim), 18, Ui.INK, 380)
		var row := _row(right)
		for amount: float in [500.0, 1000.0, sim.loan]:
			if amount <= sim.loan and amount <= sim.cash:
				Ui.button(row, "Pay back %s" % Ui.rupees(amount), 16).pressed.connect(func() -> void:
					sim.command(0, &"repay", {"amount": amount})
					khata(hud, sim))
				if amount == sim.loan:
					break
	else:
		_text(right, "The family loan is paid. Your uncle tells everyone at tea.", 18, Ui.GREEN, 380)


static func _loan_line(sim: GameSim) -> String:
	var left := GameSim.LOAN_DAY - sim.day
	var when := "He asked for it by day %d." % GameSim.LOAN_DAY
	if left == 0:
		when = "He hoped to have it back tonight."
	elif left < 0:
		when = "He says it can wait. He says it every week."
	return "You owe your uncle %s. %s" % [Ui.rupees(sim.loan), when]


static func _shelf_page(sim: GameSim, cols: Node) -> void:
	var left := _column(cols, "On the shelf")
	var right := _column(cols, "The shop")
	var grid := _grid(left, 2, 24)
	for item: String in Stock.ITEMS:
		if sim.stock.amount(item) >= 1.0:
			Ui.label(grid, 18).text = Stock.ITEMS[item].name
			Ui.label(grid, 18).text = _shelf(sim, item)
	Ui.label(left, 17, QUIET).text = "Worth %s in all." % Ui.rupees(sim.stock.worth())
	_text(right, "The gas cylinder feels %s.%s" % [sim.gas_feel(), " There is a full spare." if sim.gas.size() > 1 else " There is no spare."], 18, Ui.INK, 380)
	_text(right, "The street calls it: %s. %s" % [PlaceStyle.title(sim), PlaceStyle.ALL[PlaceStyle.of(sim)].about], 18, Ui.INK, 380)
	_text(right, "The room is %s." % _step(sim.layout.comfort(), ["bare", "pleasant", "lovely"], [1.0, 5.0]), 18, Ui.INK, 380)
	_text(right, "Your name on the street is %s. A good name lets you ask a little more." % _step(sim.reputation, ["poor", "so-so", "good", "very good"], [0.4, 0.6, 0.8]), 18, Ui.INK, 380)
	for what in sim.equipment:
		_text(right, GameSim.EQUIPMENT[what].name + ": yours.", 18, Ui.INK, 380)


static func _people_page(hud: Hud, sim: GameSim, cols: Node) -> void:
	var left := _column(cols, "Regulars")
	var right := _column(cols, "Help")
	var known := 0
	for id: String in sim.regulars:
		var r: Dictionary = sim.regulars[id]
		if r.visits < 1:
			continue
		known += 1
		_text(left, "%s. %s" % [Regulars.CAST[id].name, Regulars.CAST[id].about], 18, Ui.INK, 400)
		var line := _step(r.trust, ["keeps a distance", "likes the place", "is a friend of the shop"], [0.35, 0.65]).capitalize().to_lower()
		_text(left, "    %s%s" % [line[0].to_upper() + line.substr(1), ", owes you %s" % Ui.rupees(r.debt) if r.debt > 0.0 else ""], 17, Ui.RED if r.debt > 0.0 else QUIET, 400)
	if known == 0:
		_text(left, "Nobody has come twice yet.", 18, QUIET, 400)
	if sim.day >= 3:
		Ui.label(left, 21, Ui.RED).text = "Smoking"
		var rule := _row(left, 8)
		for o: Array in [["Inside", "inside"], ["Outside only", "outside"], ["Not here", "no"]]:
			var b := Ui.button(rule, o[0], 16)
			b.modulate.a = 1.0 if sim.smoking == o[1] else 0.55
			b.pressed.connect(func() -> void:
				sim.command(0, &"smoking", {"rule": o[1]})
				khata(hud, sim, "People"))
		_text(left, {"inside": "Smokers are happy. The people beside them are not.", "outside": "Smokers step out to the pavement after eating.", "no": "Smokers grumble a little."}[sim.smoking], 17, QUIET, 400)
	_waiters(hud, sim, right)
	if sim.day < Helper.FROM and not sim.helper.hired:
		if sim.crew().is_empty():
			_text(right, "You do everything yourself so far. Someone may come asking for work.", 18, QUIET, 300)
		return
	var hired := sim.helper.hired
	_text(right, ("%s works for you. %s a day, paid with the rent." if hired else "%s from the next lane is looking for work. She carries food to the tables, clears them and washes up. %s a day, paid with the rent.") % [Helper.NAME, Ui.rupees(Helper.WAGE)], 18, Ui.INK, 300)
	if hired:
		for duty: Array in [["serves", "Carries food out"], ["clears", "Clears and washes"]]:
			var on: bool = sim.helper.get(duty[0])
			Ui.button(right, "%s: %s" % [duty[1], "yes" if on else "no"], 17).pressed.connect(func() -> void:
				var d := {"serves": sim.helper.serves, "clears": sim.helper.clears}
				d[duty[0]] = not on
				sim.command(0, &"duties", d)
				khata(hud, sim, "People"))
	if sim.phase == GameSim.Phase.PREP:
		Ui.button(right, "Let %s go" % Helper.NAME if hired else "Hire %s" % Helper.NAME, 18).pressed.connect(func() -> void:
			sim.command(0, &"hire", {"yes": not hired})
			khata(hud, sim, "People"))
	else:
		_text(right, "Talk about work before you open.", 17, QUIET, 300)


static func _waiters(hud: Hud, sim: GameSim, right: Node) -> void:
	for i in 2:
		var who := sim.worker(i + 1)
		if sim.day < Helper.WAITERS[i].from and not who.hired:
			continue
		var line := "%s waits on your tables: carries, clears and talks to the guests." if who.hired else "%s is an experienced waiter: quick, and good with guests."
		_text(right, line % who.name + " %s a day." % Ui.rupees(who.wage), 18, Ui.INK, 300)
		if sim.phase == GameSim.Phase.PREP:
			Ui.button(right, ("Let %s go" if who.hired else "Hire %s") % who.name, 17).pressed.connect(func() -> void:
				sim.command(0, &"hire", {"yes": not who.hired, "who": i + 1})
				khata(hud, sim, "People"))


# --- Menu board -------------------------------------------------------------

static func menu_board(hud: Hud, sim: GameSim) -> void:
	var box := hud.sheet(760, true)
	_title(box, "Menu board", 34)
	var open := sim.phase == GameSim.Phase.OPEN
	_text(box, "Prices are fixed while people are eating. You can still take a dish off." if open else
		"Ask more and you earn more on each plate, until people start walking away. The special is 10% cheaper and draws the eye.", 18, QUIET, 740)
	var grid := _grid(_list(box, sim.menu.size(), 9, 780, 350), 5, 20)
	for head: String in ["", "Price", "On the street", "", "Special"]:
		Ui.label(grid, 15, QUIET).text = head
	for dish: String in sim.menu:
		var m: Dictionary = sim.menu[dish]
		var info: Dictionary = Dishes.ALL[dish]
		Ui.wide(Ui.label(grid, 21, Ui.INK if m.on else QUIET), 210).text = "%s  %s" % [info.name, info.nepali]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		grid.add_child(row)
		var change := func(on: bool, price: float) -> void:
			var r := sim.command(0, &"set_menu", {"dish": dish, "on": on, "price": price})
			if not r.ok:
				hud.toast(r.why[0].to_upper() + r.why.substr(1))
			menu_board(hud, sim)
		if not open:
			Ui.button(row, "-", 17).pressed.connect(func() -> void: change.call(m.on, m.price - 5.0))
		var price := Ui.wide(Ui.label(row, 20), 60)
		price.text = Ui.rupees(m.price)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if not open:
			Ui.button(row, "+", 17).pressed.connect(func() -> void: change.call(m.on, m.price + 5.0))
		Ui.wide(Ui.label(grid, 18, QUIET), 90).text = Ui.rupees(info.price)
		Ui.button(grid, "On the board" if m.on else "Off", 16).pressed.connect(func() -> void: change.call(not m.on, m.price))
		var special := Ui.button(grid, "Today's special" if sim.special == dish else "Make special", 16)
		special.disabled = open or not m.on
		special.modulate.a = 0.45 if special.disabled and sim.special != dish else 1.0
		special.pressed.connect(func() -> void:
			sim.command(0, &"set_special", {"dish": "" if sim.special == dish else dish})
			menu_board(hud, sim))
	for dish: String in Dishes.ALL:
		if not sim.menu.has(dish) and dish == "chowmein" and sim.day >= Dishes.ALL.chowmein.from:
			_text(box, "Chowmein needs a wok and chopping counter. The morning market sells one.", 18, QUIET, 740)
	var b := Ui.button(box, "Done")
	b.pressed.connect(func() -> void: hud.resume_pressed.emit())
	b.grab_focus()


# --- Credit, news, ending ---------------------------------------------------

static func credit(hud: Hud, sim: GameSim, c: Customer) -> void:
	var r: Dictionary = sim.regulars[c.regular]
	var box := hud.sheet(620)
	_title(box, "%s asks for udhaaro" % c.display_name, 32)
	_text(box, "“Put it in the khata this time? I will bring it soon.”", 22, Ui.INK, 600)
	var line := "The bill is %s." % Ui.rupees(c.price)
	line += " Nothing is owed from before." if r.debt <= 0.0 else " There is already %s in the book." % Ui.rupees(r.debt)
	_text(box, "%s\n%s" % [Regulars.CAST[c.regular].about, line], 19, QUIET, 600)
	var row := _row(box)
	for o: Array in [["Write it in the khata", true], ["Ask for the money", false]]:
		var b := Ui.button(row, o[0], 21)
		b.pressed.connect(func() -> void:
			hud.resume_pressed.emit()
			sim.command(0, &"credit", {"customer": c.id, "yes": o[1]}))
		if o[1]:
			b.grab_focus()


const LESSONS := {
	"momo": "The neighbour showed you how to fold momo. Chicken, flour and vegetables are at the market, and the board is on the right of the counter.",
	"black": "People have been asking for black tea. It is tea without milk. Pour the black cups first, then add milk to the same pot.",
	"chowmein": "Chowmein is on the menu. Cut the vegetables first, then get the wok very hot.",
}


## Morning paper. Returns false when there is nothing worth stopping for.
static func morning(hud: Hud, sim: GameSim, taught: Array) -> bool:
	var lines: Array[String] = []
	for dish: String in taught:
		if LESSONS.has(dish):
			lines.append(LESSONS[dish])
	lines.append_array(Calendar.news(sim.day))
	if sim.day == 3:
		lines.append("The furniture shop on the left has opened its shutter: tables, machines, recipes, paint, even the empty rooms next door. What your place becomes is up to you.")
	if sim.day == Helper.WAITERS[0].from:
		lines.append("Bikash and Sunita are looking for work as waiters. Ask them in the khata, under People.")
	if sim.has_match():
		lines.append("Football tonight: Kathmandu against Pokhara. People will come for your television.")
	if sim.day == Dishes.ALL.chowmein.from and not sim.menu.has("chowmein"):
		lines.append("A shop in the next lane is selling a wok and a chopping counter. With them you could make chowmein. Ask at the market.")
	if sim.day == Helper.FROM and not sim.helper.hired:
		lines.append("%s from the next lane is looking for work. You can hire her in the khata, under People." % Helper.NAME)
	if sim.loan > 0.0 and sim.day in [14, 18, 20, 21]:
		lines.append(_loan_line(sim))
	if lines.is_empty():
		return false
	var box := hud.sheet(660)
	_title(box, "Morning, day %d" % sim.day, 34)
	for l in lines:
		_text(box, l, 21, Ui.INK, 640)
	var b := Ui.button(box, "To work")
	b.pressed.connect(func() -> void: hud.resume_pressed.emit())
	b.grab_focus()
	return true


static func ending(hud: Hud, sim: GameSim) -> void:
	var e := sim.ending
	var box := hud.sheet(760)
	_title(box, e.title, 40)
	_text(box, "Twenty-one days on the street", 19, QUIET, 740).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var money := "You paid your uncle back, every rupee. He counts it twice, then orders tea and pays for it."
	if not e.paid:
		money = "You still owe your uncle %s. He looks around the shop for a long time, and says he is in no hurry." % Ui.rupees(e.left)
	_text(box, money, 21, Ui.INK, 740)
	var people := "People come and go. Nobody has made this their place yet."
	if e.friends.size() == 1:
		people = "%s has a favourite seat now, and does not have to order." % e.friends[0]
	elif e.friends.size() > 1:
		people = "%s and %s have favourite seats now. When the shutter is late, they knock." % [", ".join(e.friends.slice(0, -1)), e.friends[-1]]
	if e.cold.size() > 0:
		people += " %s walks past on the other side." % " and ".join(e.cold) if e.cold.size() == 1 else " %s walk past on the other side." % " and ".join(e.cold)
	_text(box, people, 21, Ui.INK, 740)
	_text(box, "On the street they call it %s. %s" % [e.get("kind", "Pasal"), PlaceStyle.ALL[PlaceStyle.of(sim)].about], 21, Ui.INK, 740)
	_text(box, "The room is %s, and the street says the food is %s." % [
		_step(e.room, ["still bare", "pleasant to sit in", "the nicest on the street"], [1.0, 5.0]),
		_step(e.name, ["best avoided", "all right", "good", "worth a walk across town"], [0.4, 0.6, 0.8])], 21, Ui.INK, 740)
	_text(box, ("Before rent, the shop has kept %s." if e.earned >= 0.0 else "Before rent, the shop has lost %s.") % Ui.rupees(absf(e.earned)), 21, Ui.INK, 740)
	_text(box, "Tomorrow the milk still has to be bought. Carry on as long as you like.", 19, QUIET, 740)
	var b := Ui.button(box, "Open again tomorrow")
	b.pressed.connect(func() -> void: hud.next_day_pressed.emit())
	b.grab_focus()


static func _step(v: float, words: Array, limits: Array) -> String:
	for i in limits.size():
		if v < limits[i]:
			return words[i]
	return words[-1]


static func _week(parent: Node, sim: GameSim) -> void:
	if sim.history.is_empty():
		Ui.label(parent, 18, QUIET).text = "Nothing written yet."
		return
	var grid := _grid(parent, 3, 26)
	for head: String in ["Day", "Served", "Kept"]:
		Ui.label(grid, 15, QUIET).text = head
	for h: Dictionary in sim.history.slice(-GameSim.WEEK):
		Ui.label(grid, 18).text = str(int(h.day))
		Ui.label(grid, 18).text = "%d of %d" % [h.served, h.expected]
		_money(grid, h.profit, 18)


static func _rent_line(sim: GameSim) -> String:
	var due := Ui.rupees(sim.rent() + sim.arrears)
	var when := sim.days_to_rent()
	if sim.phase == GameSim.Phase.SUMMARY:
		when = GameSim.WEEK if when == 0 else when
	var t := "Rent of %s is due %s." % [due, "tonight" if when == 0 else ("tomorrow night" if when == 1 else "in %d days" % when)]
	if sim.arrears > 0.0:
		t += " That includes %s you still owe. Miss it again and you lose the shop." % Ui.rupees(sim.arrears)
	return t


# --- Closing page -----------------------------------------------------------

static func summary(hud: Hud, sim: GameSim) -> void:
	var s := sim.stats
	var box := hud.sheet(860)
	_title(box, "Day %d is over" % sim.day, 36)
	var cols := _row(box, 44)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	cols.add_child(left)
	cols.add_child(right)
	Ui.label(left, 20).text = "Served %d of %d people" % [s.served, s.expected]
	var grid := _grid(left, 2, 40)
	var rows: Array = [["Sales", s.revenue], ["Tips", s.tips], ["Pool table", s.fun], ["Ingredients you sold", s.waste - s.costs],
		["Cooked, then thrown away", -s.waste], ["Went bad on the shelf", -s.spoiled],
		["Gas", -s.gas], ["Wages, due with the rent", -s.wages], ["Of this, still owed to you", -s.credit]]
	for r: Array in rows:
		if absf(r[1]) >= 0.5:
			Ui.label(grid, 19).text = r[0]
			_money(grid, r[1], 19)
	Ui.label(grid, 22).text = "Kept today"
	_money(grid, s.profit, 22)
	if s.rent > 0.0:
		Ui.label(grid, 19).text = "Rent and wages for the week" if s.rent > sim.rent() + 0.5 or not sim.crew().is_empty() else "Rent for the week"
		_money(grid, -s.rent_paid, 19)
	Ui.label(grid, 19).text = "Cash in hand"
	Ui.label(grid, 19).text = Ui.rupees(sim.cash)
	Ui.label(right, 20).text = "What people said"
	var said: Array = s.comments.duplicate()
	said.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score < b.score)
	for c: Dictionary in (said if said.size() <= 3 else [said[-1], said[0], said[1]]):
		_text(right, "%s: “%s”" % [c.name, c.text], 18, Ui.GREEN if c.score >= 0.6 else Ui.RED, 380)
	if s.rent > 0.0:
		Ui.label(right, 20).text = "The week"
		_week(right, sim)
	box.add_child(HSeparator.new())
	_text(box, s.lever, 22, Ui.INK, 820)
	var note := _rent_line(sim)
	if s.evicted:
		note = "The rent is short for the second time. The landlord takes the shop back, and you start again in a bare room. Your skill and your name come with you."
	elif s.rent > s.rent_paid:
		note = "You were %s short on the rent. The landlord lets it go this once. Miss it again and you lose the shop." % Ui.rupees(s.rent - s.rent_paid)
	_text(box, note, 18, Ui.RED if s.evicted or s.rent > s.rent_paid else QUIET, 820)
	var last := sim.day == GameSim.LOAN_DAY and not sim.ending.is_empty()
	if last and sim.loan > 0.0:
		_text(box, _loan_line(sim), 18, Ui.INK, 820)
		if sim.cash >= sim.loan:
			Ui.button(box, "Pay back all of it", 20).pressed.connect(func() -> void:
				sim.command(0, &"repay", {"amount": sim.loan})
				summary(hud, sim))
	var b := Ui.button(box, "Start again" if s.evicted else ("Twenty-one days" if last else "Open again tomorrow"))
	b.pressed.connect(func() -> void:
		if last:
			ending(hud, sim)
		else:
			hud.next_day_pressed.emit())
	b.grab_focus()


# --- Pieces -----------------------------------------------------------------

static func _title(box: Node, text: String, size: int) -> void:
	var l := Ui.label(box, size, Ui.RED)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func _text(box: Node, text: String, size: int, color := Ui.INK, width := 0.0) -> Label:
	var l := Ui.label(box, size, color)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


## A list that scrolls once it has more than a few lines.
static func _list(box: Node, lines: int, most: int, width: float, height: float) -> Node:
	return box if lines <= most else Bazaar.scroll(box, Vector2(width, height))


static func _money(box: Node, v: float, size: int) -> void:
	var l := Ui.label(box, size, Ui.GREEN if v >= 0.0 else Ui.RED)
	l.text = Ui.rupees(v)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


static func _grid(box: Node, columns: int, gap: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", 3)
	box.add_child(g)
	return g


static func _row(box: Node, gap := 14) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", gap)
	box.add_child(r)
	return r
