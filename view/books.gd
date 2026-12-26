class_name Books
extends RefCounted
## The shopkeeper's papers: market list, khata and closing page. Drawn on the Hud's sheet.

const QUIET := Color("75685a")


# --- Market -----------------------------------------------------------------

static func market(hud: Hud, sim: GameSim, kirana: bool) -> void:
	var box := hud.sheet(800, true)
	_title(box, "Kirana next door" if kirana else "Morning market", 34)
	var hint := "Dearer than the market, but it is right here." if kirana else _forecast(sim)
	_text(box, hint, 18, QUIET)
	var order := {}
	var grid := _grid(box, 5, 22)
	for head: String in ["", "Good for", "On the shelf", "Price", "Buy"]:
		Ui.label(grid, 15, QUIET).text = head
	var counts := {}
	var foot := {}
	var refresh := func() -> void:
		var total := 0.0
		for item: String in Stock.ITEMS:
			total += sim.price_of(item, kirana) * order.get(item, 0)
			counts[item].text = str(order.get(item, 0))
		foot.makes.text = "Enough for about %d cups of tea and %d plates of momo." % [
			_portions(sim, order, Stock.TEA_POT) * 6.0, floori(_portions(sim, order, Stock.MOMO) / GameSim.PLATE)]
		foot.buy.text = "Buy for %s" % Ui.rupees(total)
		foot.cash.text = "%s in hand, %s after this." % [Ui.rupees(sim.cash), Ui.rupees(sim.cash - total)]
		foot.cash.add_theme_color_override("font_color", Ui.RED if total > sim.cash else Ui.INK)
	for item: String in Stock.ITEMS:
		var info: Dictionary = Stock.ITEMS[item]
		Ui.wide(Ui.label(grid, 20), 190).text = "%s, %d %s" % [info.name, info.pack, info.unit]
		var keeps := Stock.last_day(item, 0, sim.has_fridge())
		Ui.wide(Ui.label(grid, 18, Ui.RED if keeps == 0 else Ui.INK), 110).text = _keeps(keeps)
		Ui.wide(Ui.label(grid, 18), 130).text = _shelf(sim, item)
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
			order[item] = mini(order.get(item, 0) + 1, 20)
			refresh.call())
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
				order[item] = int(sim.last_order[item])
			refresh.call())
	Ui.button(buttons, "Leave").pressed.connect(func() -> void: hud.resume_pressed.emit())
	refresh.call()


static func _forecast(sim: GameSim) -> String:
	var t := "About %d people should come today." % sim.expected_visitors()
	if sim.history.is_empty():
		return t + " Roughly half will want tea, the rest momo."
	var y: Dictionary = sim.history[-1]
	return t + " Yesterday %d wanted tea and %d wanted momo." % [y.tea, y.momo]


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

static func khata(hud: Hud, sim: GameSim) -> void:
	var box := hud.sheet(820, true)
	_title(box, "Khata", 34)
	var cols := _row(box, 40)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	cols.add_child(left)
	cols.add_child(right)
	Ui.label(left, 21, Ui.RED).text = "On the shelf"
	var grid := _grid(left, 2, 24)
	for item: String in Stock.ITEMS:
		Ui.label(grid, 18).text = Stock.ITEMS[item].name
		Ui.label(grid, 18).text = _shelf(sim, item)
	Ui.label(left, 17, QUIET).text = "Worth %s in all." % Ui.rupees(sim.stock.worth())
	Ui.label(left, 21, Ui.RED).text = "Cash today"
	grid = _grid(left, 2, 24)
	for e in sim.ledger:
		if e.day == sim.day:
			Ui.label(grid, 18).text = e.what
			_money(grid, e.amount, 18)
	Ui.label(grid, 18).text = "In hand"
	Ui.label(grid, 18).text = Ui.rupees(sim.cash)
	Ui.label(right, 21, Ui.RED).text = "The last days"
	_week(right, sim)
	_text(right, _rent_line(sim), 18).custom_minimum_size.x = 380
	if sim.loan > 0.0:
		_text(right, "You owe uncle %s. You pay it back when you have cash to spare." % Ui.rupees(sim.loan), 18).custom_minimum_size.x = 380
	_text(right, "Your name on the street: %s.\nThe room: %s." % [
		_step(sim.reputation, ["poor", "so-so", "good", "very good"], [0.4, 0.6, 0.8]),
		_step(sim.layout.comfort(), ["bare", "pleasant", "lovely"], [1.0, 5.0])], 18).custom_minimum_size.x = 380
	var b := Ui.button(box, "Close the book")
	b.pressed.connect(func() -> void: hud.resume_pressed.emit())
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
	var due := Ui.rupees(GameSim.RENT + sim.arrears)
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
	var rows: Array = [["Sales", s.revenue], ["Tips", s.tips], ["Ingredients you sold", s.waste - s.costs],
		["Cooked, then thrown away", -s.waste], ["Went bad on the shelf", -s.spoiled]]
	for r: Array in rows:
		if absf(r[1]) >= 0.5:
			Ui.label(grid, 19).text = r[0]
			_money(grid, r[1], 19)
	Ui.label(grid, 22).text = "Kept today"
	_money(grid, s.profit, 22)
	if s.rent > 0.0:
		Ui.label(grid, 19).text = "Rent for the week"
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
	var b := Ui.button(box, "Start again" if s.evicted else "Open again tomorrow")
	b.pressed.connect(func() -> void: hud.next_day_pressed.emit())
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
