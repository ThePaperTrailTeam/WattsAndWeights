class_name MoneyReport
extends RefCounted
## Sums of the ledger for the finances. All functions are static, and they change nothing.

const DAY: int = 24


## One machine that serves or rents out its card, with its money in one day.
class Line:
	var machine: Machine
	var income: float
	var cost: float


## The sum of one kind from a day to today, with both days.
static func sum(state: GameState, kind: String, first_day: int) -> float:
	var total: float = 0.0
	for day: int in range(maxi(first_day, _today(state) - Ledger.MAX_DAYS + 1), _today(state) + 1):
		total += state.ledger.day_total(day, kind)
	return total


## The first day of each column: today, the present month, and the last 90 days.
static func starts(state: GameState) -> Array[int]:
	var today: int = _today(state)
	var date: Dictionary = Time.get_date_dict_from_unix_time(GameState.START_UNIX + today * 86400)
	return [today, today - int(date["day"]) + 1, today - Ledger.MAX_DAYS + 1]


static func month_name(state: GameState) -> String:
	var date: Dictionary = Time.get_date_dict_from_unix_time(
			GameState.START_UNIX + _today(state) * 86400)
	return GameState.MONTHS[int(date["month"]) - 1]


## The cash at the end of each day, from the oldest day of the ledger to today. The ledger has
## each change of the cash, so the way goes back from the cash of now.
static func cash_by_day(state: GameState) -> PackedFloat64Array:
	var today: int = _today(state)
	var days: PackedInt32Array = state.ledger.days()
	var first: int = today
	if not days.is_empty():
		first = clampi(days[0], today - Ledger.MAX_DAYS + 1, today)
	var bars: PackedFloat64Array = PackedFloat64Array()
	bars.resize(today - first + 1)
	var cash: float = state.cash
	for day: int in range(today, first - 1, -1):
		bars[day - first] = cash
		for kind: String in Ledger.KINDS:
			cash -= state.ledger.day_total(day, kind)
	return bars


## The kinds of money that this company has. The office has a rent only after the move, and the API
## and the power contract come with the hall. The loan shows while it runs, and while the ledger has some of its money.
## A company with a hall has so many kinds that a kind with no money in the ledger does not show.
static func kinds(state: GameState) -> Array[String]:
	return Ledger.KINDS.filter(func(kind: String) -> bool:
		return not kind in ["office", "contracts", "penalties", "wages"] or state.has_office()) \
			.filter(func(kind: String) -> bool: return not kind in ["api", "power"] or state.has_hall()) \
			.filter(func(kind: String) -> bool: return not kind in ["interest", "capital"] or has_bank_money(state)) \
			.filter(func(kind: String) -> bool: return not kind in ["rivals", "data", "products", "events", "shares"] or _has_money(state, kind)) \
			.filter(func(kind: String) -> bool: return not state.has_hall() or kind in ["interest", "capital"] or _has_money(state, kind))


## True if the company has a loan, or if the ledger has money of one.
static func has_bank_money(state: GameState) -> bool:
	return state.bank.has_loan() or _has_money(state, "capital") or _has_money(state, "interest")


static func _has_money(state: GameState, kind: String) -> bool:
	return Array(state.ledger.days()).any(func(day: int) -> bool: return state.ledger.day_total(day, kind) != 0.0)


## The PCs of the models that are not a chat. The ones of one type share its income by their speed.
static func _product_lines(state: GameState) -> Array[Line]:
	var lines: Array[Line] = []
	for product: Products.Product in state.products().list:
		var income: float = Market.income(state.products().paying_users(state, product), product.price) * float(DAY)
		var speeds: Dictionary[Machine, float] = {}
		var all: float = 0.0
		for machine: Machine in state.machines:
			if machine.job == Machine.Job.HOST and machine.product == product.type and machine.is_on:
				speeds[machine] = machine.bandwidth_gbs * RoomPower.speed_factor(machine.temperature(state.room_of(machine)))
				all += speeds[machine]
		for machine: Machine in speeds:
			var line: Line = Line.new()
			line.machine = machine
			line.income = income * speeds[machine] / all if all > 0.0 else 0.0
			line.cost = state.electricity(machine.watts()) * float(DAY)
			lines.append(line)
	return lines


## The machines that earn money now. The users share the machines, so each one that serves
## earns the part of the income that is its part of the speed. Only the ones in racks work for the contracts,
## and only the ones of the hall work for the API.
static func machine_lines(state: GameState) -> Array[Line]:
	var lines: Array[Line] = []
	var speeds: Array[float] = []
	var all: float = 0.0
	var of_racks: float = 0.0
	var of_hall: float = 0.0
	for machine: Machine in state.machines:
		if machine.job != Machine.Job.SERVE or not machine.is_on:
			continue
		var speed: float = machine.bandwidth_gbs \
				* RoomPower.speed_factor(machine.temperature(state.room_of(machine)))
		var line: Line = Line.new()
		line.machine = machine
		line.cost = state.electricity(machine.watts()) * float(DAY)
		lines.append(line)
		speeds.append(speed)
		all += speed
		if machine.site_id != Site.GARAGE:
			of_racks += speed
		if machine.site_id == Site.HALL:
			of_hall += speed
	var api: float = state.api_money_per_day()
	var contracts: float = contract_pay_per_hour(state) * float(DAY)
	for index: int in lines.size():
		if all > 0.0:
			lines[index].income = state.income_per_hour * float(DAY) * speeds[index] / all
		if of_racks > 0.0 and lines[index].machine.site_id != Site.GARAGE:
			lines[index].income += contracts * speeds[index] / of_racks
		if of_hall > 0.0 and lines[index].machine.site_id == Site.HALL:
			lines[index].income += api * speeds[index] / of_hall
	lines.append_array(_product_lines(state))
	for machine: Machine in state.machines:
		if machine.job != Machine.Job.RENT or not machine.is_on:
			continue
		var line: Line = Line.new()
		line.machine = machine
		line.income = Market.rent(machine.work_tflops()) \
				* RoomPower.speed_factor(machine.temperature(state.room_of(machine))) * float(DAY)
		line.cost = state.electricity(machine.watts()) * float(DAY)
		lines.append(line)
	return lines


## The pay of the contracts that have their service now. A penalty is not the fault of one machine, so it is
## not here.
static func contract_pay_per_hour(state: GameState) -> float:
	var total: float = 0.0
	for one: Contract in state.signed_contracts():
		if one.is_running(state.hour) and not one.is_down:
			total += state.contract_pay(one)
	return total


## The days until the cash is zero at the present loss of each hour, or `INF` with no loss.
static func days_left(state: GameState) -> float:
	var loss: float = -_net_per_hour(state)
	if loss <= 0.0:
		return INF
	return maxf(state.cash, 0.0) / (loss * float(DAY))


## The same in words.
static func days_left_text(state: GameState) -> String:
	var net: float = _net_per_hour(state)
	if state.cash <= 0.0 and net <= 0.0:
		return "You have no cash left."
	if net > 0.0:
		return "Your cash grows. You earn more than you pay."
	if net == 0.0:
		return "You earn as much as you pay, so your cash does not change."
	var days: float = days_left(state)
	if days < 2.0:
		return "At the loss of now, your cash lasts less than 2 days."
	return "At the loss of now, your cash lasts %s days." % UiKit.count(floori(days))


## The API earns much at noon and little at night, so its part is the mean of the day. The payments of a loan
## take more from the cash than its interest, and the other owners get their part of the profit.
static func _net_per_hour(state: GameState) -> float:
	return state.net_per_hour() - state.investors().payout(state) / float(Investors.MONTH) - state.api_money_per_hour() + state.api_money_per_day() / float(DAY) \
			+ state.bank.interest_per_hour() - state.bank.payment_per_hour()


## Money with a minus sign for a cost.
static func signed(value: float) -> String:
	return UiKit.money(value)


static func _today(state: GameState) -> int:
	return state.hour / DAY
