extends TestCase
## The power of the hall: the contract, the water cooling, the second line, and the generator.

## A server with these watts for its card needs 1,750 W in all.
const SERVER_CARD_W: int = 1595
const SEED: int = 7

var _events: Array[Dictionary] = []


func test_a_new_hall_has_the_first_contract_and_nothing_more() -> void:
	var power: HallPower = _hall(1).hall_power()
	equal([power.contract_w, power.has_water, power.has_line, power.has_generator], [50000.0, false, false, false],
			"the first day")
	equal([power.fee_per_hour(), power.works.size()], [0.0, 0], "it costs nothing")


func test_only_a_company_with_a_hall_can_order_a_work() -> void:
	var s: GameState = _state()
	s.open_office()
	for problem: String in [s.order_power_work(HallPower.CONTRACT), s.lower_contract(), s.end_power_line()]:
		equal(problem, "You do not have a hall.", "a command")
	equal([s.hall_power(), s.hall_power_per_hour(), s.full_hall_watts()], [null, 0.0, 0.0], "no values")


func test_a_work_costs_money_at_once_and_is_ready_in_the_morning() -> void:
	for work: String in HallPower.WORKS:
		var s: GameState = _hall(1)
		s.hour = 30
		s.cash = HallPower.PRICES[work] - 1.0
		check(s.order_power_work(work).contains("You need"), "too little money: " + s.power_work_problem(work))
		s.cash = 1000000.0
		equal(s.order_power_work(work), "", "the order")
		equal(s.cash, 1000000.0 - HallPower.PRICES[work], "the price")
		check(not s.power_work_problem(work).is_empty(), "not two at a time")
		equal(s.hall_power().fee_per_hour(), 0.0, "no fee before it is ready")
		_until(s, s.hall_power().works[work] - 1)
		equal(_of("power_work_done").size(), 0, "not yet")
		s.step_hour()
		equal(s.hour % 24, GameState.DELIVERY_HOUR, "the morning")
		equal(ceili((s.hour - 30) / 24.0), HallPower.DAYS[work], "the days")
		equal([_of("power_work_done").size(), _of("power_work_done")[0]["work"]], [1, work], "the event")
		equal(s.hall_power().works.size(), 0, "nothing is on its way")
		_events.clear()


func test_the_contract_goes_up_to_100_kw_in_two_steps() -> void:
	var s: GameState = _hall(1)
	_give(s, HallPower.CONTRACT)
	equal(s.power_limit(Site.HALL), 75000.0, "the first step")
	near(s.hall_power_per_hour() * 720.0, HallPower.STEP_FEE, 0.001, "the fee of one step")
	_give(s, HallPower.CONTRACT)
	equal(s.power_limit(Site.HALL), 100000.0, "the second step")
	near(s.hall_power_per_hour() * 720.0, 2.0 * HallPower.STEP_FEE, 0.001, "the fee of two steps")
	check(s.power_work_problem(HallPower.CONTRACT).contains("100 kW"), "the end: " + s.power_work_problem(HallPower.CONTRACT))


func test_the_contract_goes_down_only_when_the_load_fits() -> void:
	var s: GameState = _hall(8)
	check(s.lower_contract().contains("rent"), "not below the first one: " + s.lower_contract_problem())
	s.hall_power().contract_w = 75000.0
	for i: int in 30:
		_add(s, Site.HALL)
	# The servers have no job, but the contract must hold them when they work.
	check(s.lower_contract().contains("53 kW"), "30 servers: " + s.lower_contract_problem())
	s.machines.resize(28)
	equal(s.lower_contract(), "", "28 servers")
	equal([s.power_limit(Site.HALL), s.hall_power_per_hour()], [50000.0, 0.0], "the first contract again")


func test_the_main_breaker_holds_the_watts_of_the_contract() -> void:
	var s: GameState = _hall(8)
	for number: int in range(1, 9):
		s.buy_cooling(number, Site.HALL)
	for i: int in 28:
		_add(s, Site.HALL)
	_rent_all(s)
	near(s.power_watts(Site.HALL), 28.0 * 1750.0 * 1.4, 0.001, "28 servers with air")
	var small: GameState = _copy(s, s.to_dict())
	small.step_hour()
	check(not small.find_site(Site.HALL).breaker_on, "50 kW are too few")
	s.hall_power().contract_w = 75000.0
	s.step_hour()
	check(s.find_site(Site.HALL).breaker_on, "75 kW hold them")
	check(s.lower_contract_problem().contains("69 kW"), "with the cooling: " + s.lower_contract_problem())


func test_water_draws_less_and_costs_a_fee() -> void:
	var s: GameState = _hall(8)
	for i: int in 32:
		_add(s, Site.HALL)
	_rent_all(s)
	near(s.temperature(Site.HALL), 76.0, 0.001, "no cooling")
	_give(s, HallPower.WATER)
	near(s.temperature(Site.HALL), RoomPower.ROOM_C, 0.001, "the water takes all heat away")
	near(s.power_watts(Site.HALL), 56000.0 * 1.15, 0.001, "15 percent")
	near(s.full_hall_watts(), 56000.0 * 1.15, 0.001, "the full load")
	near(s.hall_power_per_hour() * 720.0, HallPower.WATER_FEE, 0.001, "the plumber")


func test_a_leak_stops_the_water_until_the_plumber_is_done() -> void:
	var s: GameState = _hall(2)
	_give(s, HallPower.WATER)
	for i: int in 4:
		_add(s, Site.HALL)
	_rent_all(s)
	var time: Vector2i = HallPower.leak(SEED, 3 * HallPower.LEAK_DAYS * 24)
	s.hour = time.x - 1
	s.find_site(Site.HALL).since = time.x
	var before: float = s.ledger.day_total(time.x / 24, "power")
	s.step_hour()
	equal([_of("water_leak").size(), _of("water_leak")[0]["hours"]], [1, time.y - time.x], "the event")
	check(s.ledger.day_total(time.x / 24, "power") <= before - HallPower.LEAK_COST, "the plumber costs money")
	near(s.temperature(Site.HALL), 27.0, 0.001, "nothing takes the heat away")
	s.buy_cooling(1, Site.HALL)
	near(s.temperature(Site.HALL), RoomPower.ROOM_C, 0.001, "an air unit helps")
	near(s.power_watts(Site.HALL), 7000.0 * 1.4, 0.001, "and it draws its own watts")
	equal(_copy(s, s.to_dict()).to_dict()["sites"], s.to_dict()["sites"], "a save in the leak")
	_until(s, time.y)
	check(s.hall_power().is_water_on(), "the water is back")
	equal(_of("leak_fixed").size(), 1, "one event")


func test_the_air_units_do_not_trip_the_breaker_in_a_leak() -> void:
	var power: HallPower = HallPower.new()
	power.has_water = true
	power.leak_until = 5
	near(power.cooled(45000.0, 58400.0) * power.draw(), 5000.0, 0.001, "only the power that is left")
	equal(power.cooled(51000.0, 58400.0), 0.0, "no power is left")


func test_the_water_has_no_leak_in_its_first_days() -> void:
	var power: HallPower = HallPower.new()
	power.has_water = true
	var time: Vector2i = HallPower.leak(SEED, 3 * HallPower.LEAK_DAYS * 24)
	power.water_since = time.x - 24
	equal(power.step(time.x, SEED).size(), 0, "one day after the water came")
	power.water_since = 0
	equal(power.step(time.x, SEED)[0]["type"], "water_leak", "later")


func test_each_kind_of_cut_comes() -> void:
	var harbor: int = 0
	for index: int in 400:
		var hour: int = index * FaultBook.CUT_DAYS * 24
		var time: Vector2i = HallPower.cut(SEED, hour)
		var short: Vector2i = FaultBook.cut(SEED, hour, Site.HALL)
		var is_long: bool = HallPower.is_harbor_cut(SEED, time.x)
		harbor += int(is_long)
		equal(time.y - short.y, HallPower.MORE_HOURS + (HallPower.HARBOR_HOURS if is_long else 0), "the hours")
	check(harbor > 70 and harbor < 130, "one of four cuts: %d of 400" % harbor)


func test_the_second_line_carries_the_hall_in_a_cut_of_one_line() -> void:
	var s: GameState = _hall(2)
	_give(s, HallPower.LINE)
	near(s.hall_power_per_hour() * 720.0, HallPower.LINE_FEE, 0.001, "the fee")
	for i: int in 4:
		_add(s, Site.HALL)
	_rent_all(s)
	var time: Vector2i = _go_to_cut(s, false)
	equal([_of("power_line_cut").size(), _of("power_cut").size()], [1, 0], "only the line is out")
	check(s.machines.all(func(m: Machine) -> bool: return m.is_on), "each server works")
	check(s.end_power_line().contains("carries"), "not now: " + s.end_power_line_problem())
	equal(_copy(s, s.to_dict()).to_dict()["sites"], s.to_dict()["sites"], "a save in this hour")
	_until(s, time.y)
	equal(s.end_power_line(), "", "the player gives it back")
	equal(s.hall_power_per_hour(), 0.0, "no fee")
	check(not s.end_power_line().is_empty(), "not two times")


func test_a_cut_of_the_harbor_takes_both_lines() -> void:
	var s: GameState = _hall(2)
	_give(s, HallPower.LINE)
	_add(s, Site.HALL)
	_go_to_cut(s, true)
	equal([_of("power_line_cut").size(), _of("power_cut").size()], [0, 1], "the hall is dark")
	check(not s.machines[0].is_on, "the server too")


func test_the_generator_starts_after_one_hour_and_the_ups_covers_it() -> void:
	var s: GameState = _hall(2)
	_give(s, HallPower.GENERATOR)
	s.buy_ups(1, Site.HALL)
	for i: int in 5:
		_add(s, Site.HALL)
	_rent_all(s)
	var time: Vector2i = _go_to_cut(s, true)
	check(s.find_site(Site.HALL).is_cut(), "the first hour has no power")
	check(s.machines[0].is_on and not s.machines[4].is_on, "the UPS holds the first rack")
	s.machines[4].dead_part = ""
	var is_dark: Array[bool] = []
	s.step_hour()
	is_dark.append(s.find_site(Site.HALL).is_cut())
	equal(_of("generator_on").size(), 1, "the event")
	check(s.machines.all(func(m: Machine) -> bool: return m.is_on), "all servers work")
	equal(s.find_site(Site.HALL).rack(1).ups_wh, Site.UPS_WH, "the battery is full again")
	equal(_copy(s, s.to_dict()).to_dict()["sites"], s.to_dict()["sites"], "a save while it runs")
	var watts: float = s.power_watts(Site.HALL)
	near(s.hall_power_per_hour(), maxf(watts, HallPower.LEAST_W) / 1000.0 * HallPower.FUEL_PER_KWH, 0.0001, "the fuel")
	equal(s.cost_per_hour, 0.0, "no electricity from the street")
	_until(s, time.y)
	equal([is_dark, _of("ups_empty").size(), _of("power_back").size()], [[false], 0, 1], "no server stopped")
	equal([s.hall_power().is_running, s.hall_power_per_hour()], [false, 0.0], "the generator stops")


func test_the_generator_runs_a_test_on_the_first_day_of_a_month() -> void:
	var s: GameState = _hall(1)
	s.hour = 30 * 24
	_until(s, 32 * 24)
	equal(_of("generator_test").size(), 0, "no generator, no test")
	s.hall_power().has_generator = true
	s.hour = 59 * 24
	_until(s, 62 * 24)
	equal(_of("generator_test").size(), 1, "1 March 2020")
	near(s.ledger.day_total(60, "power"), -HallPower.TEST_COST, 0.001, "its fuel")


func test_a_full_contract_brings_one_letter() -> void:
	var s: GameState = _hall(8)
	for i: int in 25:
		_add(s, Site.HALL)
	_rent_all(s)
	s.step_hour()
	equal(_of("hall_load").size(), 0, "43,750 W are 87 percent")
	_add(s, Site.HALL)
	s.rent_out(s.machines[-1].id)
	for i: int in 5:
		s.step_hour()
	equal(_of("hall_load").size(), 1, "45,500 W are too close, and one letter is enough")
	equal([_of("hall_load")[0]["percent"], _of("hall_load")[0]["kw"]], [91, 50], "the numbers")
	equal(_mails(s, "hall_load"), 1, "the mail")


func test_a_leak_and_a_test_run_bring_a_mail() -> void:
	var s: GameState = _hall(1)
	_give(s, HallPower.GENERATOR)
	s.hour = 60 * 24
	_until(s, 60 * 24 + HallPower.TEST_HOUR)
	equal(_mails(s, "generator_test"), 1, "the test run")
	_give(s, HallPower.WATER)
	s.hour = HallPower.leak(SEED, 3 * HallPower.LEAK_DAYS * 24).x - 1
	s.step_hour()
	equal(_mails(s, "water_leak"), 1, "the leak")


func test_the_goals_of_the_power() -> void:
	var s: GameState = _hall(8)
	equal(["more_power", "backup_power", "servers_32"].filter(func(id: String) -> bool: return Goals.is_done(id, s)), [], "none")
	_give(s, HallPower.CONTRACT)
	check(Goals.is_done("more_power", s), "75 kW")
	for work: String in [HallPower.LINE, HallPower.GENERATOR]:
		var other: GameState = _hall(1)
		_give(other, work)
		check(Goals.is_done("backup_power", other), work)
	s.catalog.add(TestParts.server_case())
	for i: int in 32:
		_add(s, Site.HALL)
	check(not Goals.is_done("servers_32", s), "32 PCs in rack cases are no servers")


func test_the_costs_are_in_the_ledger_and_in_the_profit() -> void:
	var s: GameState = _hall(1)
	_give(s, HallPower.CONTRACT)
	_give(s, HallPower.LINE)
	var fee: float = s.hall_power_per_hour()
	var net: float = s.net_per_hour()
	var cash: float = s.cash
	s.hour = 5 * 24
	s.step_hour()
	near(s.ledger.day_total(5, "power"), -fee, 0.0001, "the ledger")
	near(s.cash - cash, net, 0.0001, "the profit of now is the change of the cash")
	s.hour = 6 * 24
	near(s.daily_profit(), net / GameState.PROFIT_DAYS, 0.0001, "the profit of a day")


func test_the_log_has_the_watts_of_each_hour() -> void:
	var s: GameState = _hall(1)
	s.buy_cooling(1, Site.HALL)
	_add(s, Site.HALL)
	_rent_all(s)
	s.hour = 3 * 24 + 5
	s.step_hour()
	var power: HallPower = s.hall_power()
	near(power.servers[5], 1750.0, 0.001, "the servers")
	near(power.loads[5], 1750.0 * 1.4, 0.001, "with the cooling")
	equal([power.limits[5], power.loads[6]], [50000.0, 0.0], "the contract, and an hour that did not come")


## The garage and the office must not change at all: neither their rules nor their saves.
func test_the_garage_and_the_office_have_none_of_it() -> void:
	var s: GameState = _state()
	s.open_office()
	for site_id: String in [Site.GARAGE, Site.OFFICE]:
		var site: Site = s.find_site(site_id)
		equal([site.power, site.limit_w(), site.to_dict().has("power")], [null, SiteKind.of(site_id).limit_w, false], site_id)
	equal(s.find_site(Site.OFFICE).limit_w(), 30000.0, "the office")
	equal(s.power_limit(), RoomPower.LIMIT_W, "the garage")


## The same office runs next to an empty hall and next to one with each work. Each number of the garage and of
## the office stays the same for 100 days, with their cuts and faults.
func test_the_works_of_the_hall_do_not_reach_the_office() -> void:
	var plain: GameState = _office_with_hall()
	var rich: GameState = _office_with_hall()
	var power: HallPower = rich.hall_power()
	power.contract_w = HallPower.MOST_W
	power.has_water = true
	power.has_line = true
	power.has_generator = true
	var cuts: int = 0
	for i: int in 100 * 24:
		plain.step_hour()
		rich.step_hour()
		cuts += int(plain.find_site(Site.OFFICE).is_cut())
		if plain.find_site(Site.OFFICE).to_dict() != rich.find_site(Site.OFFICE).to_dict() \
				or plain.to_dict()["machines"] != rich.to_dict()["machines"] or plain.users != rich.users:
			check(false, "a difference in hour %d" % plain.hour)
			return
	check(cuts > 0, "the time had a cut of the office")
	for day: int in range(20, 100):
		for kind: String in ["income", "rent", "electricity", "office"]:
			equal(rich.ledger.day_total(day, kind), plain.ledger.day_total(day, kind), "%s on day %d" % [kind, day])


func test_an_old_save_with_a_hall_starts_with_the_first_contract() -> void:
	var s: GameState = _hall(3)
	_add(s, Site.HALL)
	s.hall_power().contract_w = 100000.0
	s.hall_power().has_water = true
	var d: Dictionary = s.to_dict()
	d["sites"][1].erase("power")
	var again: GameState = _copy(s, d)
	check(again != null, "it loads")
	if again == null:
		return
	equal(again.hall_power().to_dict(), HallPower.new().to_dict(), "50 kW, air, one line, and no generator")
	equal([again.find_site(Site.HALL).racks.size(), again.machines.size(), again.cash], [3, 1, s.cash], "all else stays")


func test_a_save_goes_on_in_the_same_way() -> void:
	var s: GameState = _hall(2)
	for i: int in 5:
		_add(s, Site.HALL)
	_rent_all(s)
	for work: String in HallPower.WORKS:
		s.order_power_work(work)
	var store: SaveStore = SaveStore.new("")
	var again: GameState = _copy(s, store._decode(JSON.parse_string(JSON.stringify(store._encode(s.to_dict())))))
	equal(again.to_dict() if again else {}, s.to_dict(), "all values")
	for i: int in 20 * 24:
		s.step_hour()
		again.step_hour()
	equal(again.to_dict(), s.to_dict(), "after 20 days")


func test_a_damaged_power_does_not_take_the_save_with_it() -> void:
	var s: GameState = _hall(1)
	for change: Array in [
			["contract_w", 60000.0], ["contract_w", 125000.0], ["water", "yes"], ["works", {"moon": 4}], ["works", []],
			["running", true], ["leak_until", 5], ["loads", [1.0]], ["line_out_until", -1]]:
		var d: Dictionary = s.to_dict()
		d["sites"][1]["power"][change[0]] = change[1]
		var again: GameState = _copy(s, d)
		equal(again.hall_power().to_dict() if again else {}, HallPower.new().to_dict(), "%s = %s" % change)
	for bad: Variant in [null, 5, []]:
		var d: Dictionary = s.to_dict()
		d["sites"][1]["power"] = bad
		check(_copy(s, d) != null, "power = %s" % str(bad))


# --------------------------------------------------------------------------------- helpers

func _copy(s: GameState, d: Dictionary) -> GameState:
	return GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)


func _of(type: String) -> Array[Dictionary]:
	return _events.filter(func(event: Dictionary) -> bool: return event["type"] == type)


func _mails(s: GameState, key: String) -> int:
	return s.mailbox.mails().filter(func(mail: Dictionary) -> bool: return mail["key"] == key).size()


## Moves the time to the hour in which a cut starts. `is_harbor` is the kind of the cut.
func _go_to_cut(s: GameState, is_harbor: bool) -> Vector2i:
	var index: int = 1
	while HallPower.is_harbor_cut(SEED, HallPower.cut(SEED, index * FaultBook.CUT_DAYS * 24).x) != is_harbor:
		index += 1
	var time: Vector2i = HallPower.cut(SEED, index * FaultBook.CUT_DAYS * 24)
	s.hour = time.x - 1
	s.step_hour()
	return time


func _until(s: GameState, hour: int) -> void:
	while s.hour < hour:
		s.step_hour()


## Orders one work and finishes it at once.
func _give(s: GameState, work: String) -> void:
	equal(s.order_power_work(work), "", "the order of " + work)
	s.hall_power().works[work] = 0
	s.hall_power().step(s.hour, SEED)


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	parts.add(TestParts.make("psu", {"id": "psu_big", "capacity_w": 3000}))
	parts.add(TestParts.make("gpu", {"id": "gpu_big", "watts": SERVER_CARD_W}))
	var s: GameState = GameState.create(parts, SEED, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


## A company with an office, and a hall with this many racks.
func _hall(racks: int) -> GameState:
	var s: GameState = _state()
	s.open_office()
	s.open_hall()
	for i: int in racks - 1:
		s.find_site(Site.HALL).racks.append(Site.Rack.new())
	return s


## An office with four PCs that rent, a PC in the garage, and an empty hall.
func _office_with_hall() -> GameState:
	var s: GameState = _hall(1)
	for i: int in 4:
		_add(s, Site.OFFICE, 0)
	_add(s, Site.GARAGE, 0)
	_rent_all(s)
	return s


func _add(s: GameState, site_id: String, card_watts: int = SERVER_CARD_W) -> void:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		var part: Part = s.catalog.find(id + "_big" if card_watts > 0 and id in ["gpu", "psu"] else id)
		build.place(part)
		s.inventory.append(part.id)
	equal(s.assemble(build, "PC", site_id), "", "a PC in the %s" % site_id)


func _rent_all(s: GameState) -> void:
	for machine: Machine in s.machines:
		equal(s.rent_out(machine.id), "", "a rental")


func test_each_place_has_its_own_letters_about_a_power_cut() -> void:
	var s: GameState = _hall(0)
	for site_id: String in [Site.OFFICE, Site.HALL]:
		MailRules._mail_event(s, {"type": "power_cut", "site": site_id, "hours": 2, "until": "14:00"})
	var keys: Array = s.mailbox.mails().map(func(mail: Dictionary) -> String: return mail["key"])
	equal(keys.slice(-2), ["power_cut", "hall_cut"], "the keys")
