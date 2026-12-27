class_name Alerts
extends RefCounted
## The things that need attention now. The list comes from the state and not from events,
## so it is also correct after a load.

## An alert tells about a payment of the loan this many days before it.
const LOAN_DAYS: int = 5
## An alert tells about this much dust.
const DUSTY: float = 0.6


## One thing, and the place where the player can correct it.
class Alert:
	## `breaker`, `hot`, `cash`, `line`, `cut`, `dead`, `off`, `idle`, `contract`,
	## `loan`, `letter`, `delivery`, `generator`, `leak`, `second`, `load`, or `dust`.
	var kind: String
	## The machine of this alert, or 0.
	var machine_id: int = 0
	var text: String
	## The place, as in `GameScene`, and the text of the button that leads there.
	var path: String
	var action: String
	## Red is only for a tripped breaker, a hot machine, and cash below zero.
	var is_red: bool = false


## The warnings come first.
static func list(state: GameState) -> Array[Alert]:
	var found: Array[Alert] = []
	if not state.breaker_on:
		found.append(_make("breaker", "The breaker is off, so no machine has power.",
				"garage", "Go to the garage", true))
	for site: Site in state.sites:
		if site.has_racks():
			_add_racks(found, site)
	if state.has_hall():
		_add_hall_power(found, state)
	if state.has_office():
		_add_contracts(found, state)
	_add_hot_hall(found, state)
	for machine: Machine in state.machines:
		var celsius: float = machine.temperature(state.room_of(machine))
		if celsius > RoomPower.HOT_C and machine.site_id != Site.HALL:
			found.append(_make("hot", "%s is at %d °C. It runs at %d percent of its speed." % [
				machine.name, roundi(celsius), roundi(RoomPower.speed_factor(celsius) * 100.0)],
				PowerWords.path(machine), "Go to the rack", true, machine.id))
	if state.cash < 0.0:
		var end: String = " The company closes on %s if it stays there." % state.rescue().until_text(state) if state.rescue().is_on else ""
		found.append(_make("cash", "The cash is below zero: %s.%s" % [UiKit.cash(state.cash), end],
				"computer/models", "Go to the models", true))
	if state.bank.has_loan():
		_add_loan(found, state)
	var rivals: Rivals = state.rivals()
	if not rivals.letter_from.is_empty():
		found.append(_make("letter", "The lawyers of %s want %s until %s." % [rivals.find(rivals.letter_from).company.name,
				Money.text(rivals.letter_cost), GameState.date_of(rivals.letter_until)], "computer/rivals", "Show the letter", false))
	if state.internet.is_out():
		found.append(_make("line", InternetApp.state_text(state), "computer/internet", "Show the line", false))
	for site: Site in state.sites:
		if state.dust().of(site.id) >= DUSTY:
			found.append(_make("dust", "There is much dust in the %s. It makes the PCs warmer." % site.kind.title,
					PowerWords.path(state.machines_in(site.id)[0]) if not state.machines_in(site.id).is_empty() else site.id, "Go to a PC", false))
	# The office and the hall can have many PCs with no job, so the ones of a place share one line.
	var idle: Dictionary[String, Array] = {}
	for machine: Machine in state.machines:
		if machine.site_id != Site.GARAGE and machine.is_on and machine.job == Machine.Job.IDLE and state.has_power(machine):
			idle.get_or_add(machine.site_id, []).append(machine)
	for machine: Machine in state.machines:
		var path: String = PowerWords.path(machine)
		var others: Array = idle.get(machine.site_id, [])
		if not machine.dead_part.is_empty():
			found.append(_make("dead", "%s is off. This part is dead: %s." % [
				machine.name, PowerWords.dead_name(state, machine)], path, "Go to the rack", false, machine.id))
		elif machine.job != Machine.Job.IDLE or not state.has_power(machine):
			continue
		elif not machine.is_on:
			found.append(_make("off", "%s is off. Its power supply is too small." % machine.name,
					path, "Go to the rack", false, machine.id))
		elif others.size() > 1:
			if machine == others[0]:
				found.append(_make("idle", "%d PCs in the %s have no job." % [
					others.size(), SiteKind.of(machine.site_id).title], path, "Go to the rack", false, machine.id))
		else:
			found.append(_make("idle", "%s has no job." % machine.name, path, "Go to the rack",
					false, machine.id))
	if not state.orders.is_empty():
		var count: int = state.orders.size()
		found.append(_make("delivery", "%s on the way. The delivery comes at %02d:00." % [
			"1 part is" if count == 1 else "%d parts are" % count, GameState.DELIVERY_HOUR],
			"workshop", "Go to the workshop", false))
	return found


## The breakers of a place with racks, and its power cut. The main breaker hides the ones of the racks.
static func _add_racks(found: Array[Alert], site: Site) -> void:
	var title: String = site.kind.title
	var action: String = PowerWords.go_to(site.id)
	if site.is_cut():
		found.append(_make("cut", "The %s has no power from the street. %s" % [title, PowerWords.cut(site)],
				site.id, action, false))
	if not site.breaker_on:
		found.append(_make("breaker", "The main breaker of the %s is off, so no rack has power." % title,
				site.id, action, true))
		return
	for number: int in range(1, site.racks.size() + 1):
		if not site.rack(number).breaker_on:
			found.append(_make("breaker", "The breaker of rack %d in the %s is off." % [number, title],
					site.id, action, true))


## The next payment of the loan, in the days before it, if the cash of now is too small.
static func _add_loan(found: Array[Alert], state: GameState) -> void:
	var bill: float = state.bank.bill(state.bank.due).total()
	if state.cash >= bill or (state.bank.missed == 0 and state.bank.due - state.hour > LOAN_DAYS * 24):
		return
	found.append(_make("loan", "The bank %s %s on %s. You need %s more." % [
			"takes" if state.bank.missed == 0 else "tries again and takes", UiKit.money(bill),
			GameState.date_of(state.bank.due), Money.missing(bill, state.cash)], "computer/bank", "Show the loan", false))


## What feeds the hall, what leaks, and a contract that is too small. A power cut and a breaker that is off
## have their own line.
static func _add_hall_power(found: Array[Alert], state: GameState) -> void:
	var site: Site = state.find_site(Site.HALL)
	var power: HallPower = site.power
	if power.is_running:
		found.append(_power("generator", PowerWords.generator(site, state.power_watts(Site.HALL))))
	if power.leak_until > 0:
		found.append(_power("leak", PowerWords.leak(power)))
	if power.line_out_until > 0:
		found.append(_power("second", PowerWords.second_line(power)))
	var watts: float = state.full_hall_watts()
	if watts > power.contract_w:
		found.append(_power("load", "The servers of the hall can draw %d kW, and the contract has %d. The main breaker trips when all of them work." % [
				ceili(watts / 1000.0), roundi(power.contract_w / 1000.0)]))


static func _power(kind: String, text: String) -> Alert:
	return _make(kind, text, "computer/power", "Show the power", false)


## All hot servers of the hall share one line, because a leak makes 32 of them hot at the same time.
static func _add_hot_hall(found: Array[Alert], state: GameState) -> void:
	var hottest: Machine = null
	var most: float = RoomPower.HOT_C
	var count: int = 0
	for machine: Machine in state.machines_in(Site.HALL):
		var celsius: float = machine.temperature(state.room_of(machine))
		if celsius > RoomPower.HOT_C:
			count += 1
		if celsius > most:
			most = celsius
			hottest = machine
	if hottest == null:
		return
	var text: String = "%s is at %d °C. It runs at %d percent of its speed." if count == 1 \
			else str(count) + " servers in the hall are too hot. %s is at %d °C and runs at %d percent of its speed."
	found.append(_make("hot", text % [hottest.name, roundi(most), roundi(RoomPower.speed_factor(most) * 100.0)],
			PowerWords.path(hottest), "Go to the rack", true, hottest.id))


## All contracts with no service share one line.
static func _add_contracts(found: Array[Alert], state: GameState) -> void:
	var down: Array[Contract] = state.signed_contracts().filter(func(one: Contract) -> bool:
		return one.is_down and one.is_running(state.hour))
	if down.is_empty():
		return
	var cost: float = 0.0
	var free: int = Contract.FREE_HOURS
	for one: Contract in down:
		cost -= one.money_now()
		free = mini(free, one.free_hours())
	var text: String = "A contract has" if down.size() == 1 else "%d contracts have" % down.size()
	text += " no service. " + ("Free hours left this month: %d." % free if cost <= 0.0
			else "It costs %s each hour." % UiKit.money(cost))
	found.append(_make("contract", text, "computer/contracts", "Show the contracts", true))


static func _make(kind: String, text: String, path: String, action: String, is_red: bool,
		machine_id: int = 0) -> Alert:
	var made: Alert = Alert.new()
	made.kind = kind
	made.text = text
	made.path = path
	made.action = action
	made.is_red = is_red
	made.machine_id = machine_id
	return made
