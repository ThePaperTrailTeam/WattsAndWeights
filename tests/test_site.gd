extends TestCase
## The places of the company: the garage and the office. Each one has its own power and heat.

const TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]

var _events: Array[Dictionary] = []


func test_a_new_company_has_only_the_garage() -> void:
	var s: GameState = _state()
	check(not s.has_office(), "no office")
	equal(s.sites.size(), 1, "one place")
	equal(s.office_rent_per_hour(), 0.0, "no rent")
	equal(s.power_watts(Site.OFFICE), 0.0, "no watts")
	equal(s.free_place(), Vector2i.ZERO, "no place in a rack")
	check(not s.reset_breaker(Site.OFFICE).is_empty(), "it has no breaker")
	_give_parts(s, Site.OFFICE)
	check(not s.assemble(_build(s, Site.OFFICE), "Early").is_empty(), "no PC can go there")
	equal(s.machines.size(), 0, "and the command changes nothing")


func test_the_office_opens_one_time_with_one_rack() -> void:
	var s: GameState = _state()
	var cash: float = s.cash
	equal(s.open_office(), "", "it opens")
	check(s.has_office(), "it is there")
	equal(s.cash, cash, "the opening takes no money")
	equal(s.find_site(Site.OFFICE).racks.size(), 1, "one rack")
	check(not s.open_office().is_empty(), "it cannot open two times")
	equal(s.sites.size(), 2, "two places")


func test_the_pcs_fill_the_racks_in_order() -> void:
	var s: GameState = _office(2)
	for i: int in 12:
		_add(s, Site.OFFICE)
	equal([s.machines[0].rack, s.machines[0].slot], [1, 1], "the first PC")
	equal([s.machines[5].rack, s.machines[5].slot], [1, 6], "the last one of the first rack")
	equal([s.machines[6].rack, s.machines[6].slot], [2, 1], "the first one of the second rack")
	check(s.full_racks_problem().contains("12"), "full: " + s.full_racks_problem())
	equal(s.full_garage_problem(), "", "the garage is empty")
	equal(s.take_apart(s.machines[3].id), "", "one PC goes away")
	equal(s.free_place(), Vector2i(1, 4), "its place is free")
	equal(s.machine_at(1, 4), null, "and empty")
	equal(s.machines_in(Site.OFFICE).size(), 11, "the others stay")


func test_a_full_garage_does_not_fill_the_office() -> void:
	var s: GameState = _office(1)
	for i: int in GameState.MAX_MACHINES:
		_add(s, Site.GARAGE)
	check(not s.full_garage_problem().is_empty(), "the garage is full")
	_add(s, Site.OFFICE)
	equal(s.machines_in(Site.OFFICE).size(), 1, "the office has space")


func test_a_trip_in_the_garage_leaves_the_office_on() -> void:
	var s: GameState = _office(1)
	for i: int in 8:
		_add(s, Site.GARAGE, 450)
	_add(s, Site.OFFICE, 450)
	_serve_all(s)
	s.step_hour()
	check(not s.breaker_on, "the garage is dark")
	check(s.find_site(Site.OFFICE).breaker_on, "the office is not")
	check(s.machines[8].is_on and not s.machines[0].is_on, "only the PC in the office works")
	check(s.capacity() > 0.0, "it serves users")
	equal(_types(), ["breaker_tripped"], "one event")


func test_a_rack_has_its_own_breaker() -> void:
	var s: GameState = _office(2)
	_add(s, Site.GARAGE)
	for i: int in 7:
		_add(s, Site.OFFICE, 1200)
	_serve_all(s)
	check(s.rack_watts(1) > Site.RACK_LIMIT_W, "six strong PCs are too many: %s" % s.rack_watts(1))
	s.step_hour()
	var office: Site = s.find_site(Site.OFFICE)
	check(not office.rack(1).breaker_on and office.rack(2).breaker_on and office.breaker_on, "only the first rack trips")
	check(s.breaker_on and s.machines[0].is_on, "the garage goes on")
	check(not s.machines[1].is_on and s.machines[7].is_on, "the second rack goes on")
	equal(s.machines[1].job, Machine.Job.SERVE, "a PC keeps its job")
	equal([_types(), _events[0]["rack"]], [["office_tripped"], 1], "the event names the rack")
	s.stop(s.machines[1].id)
	check(not s.serve(s.machines[1].id).is_empty(), "no job without power")
	equal(s.reset_breaker(Site.OFFICE, 1), "", "the reset")
	check(s.machines[1].is_on and s.machines[2].is_on, "the PCs are on again")
	check(not s.reset_breaker(Site.OFFICE, 1).is_empty(), "it is on already")
	check(not s.reset_breaker(Site.OFFICE, 3).is_empty(), "there is no third rack")


func test_the_main_breaker_turns_the_whole_office_off() -> void:
	var s: GameState = _office(3)
	for rack: Site.Rack in s.find_site(Site.OFFICE).racks:
		rack.has_cooling = true
	_add(s, Site.GARAGE)
	for i: int in 18:
		_add(s, Site.OFFICE, 1000)
	_serve_all(s)
	# Three racks at 6,930 W each are less than each rack breaker, but the cooling draws 40 percent more.
	near(s.rack_watts(1), 6930.0, 0.001, "each rack is below its limit")
	near(s.power_watts(Site.OFFICE), 6930.0 * 3.0 * 1.4, 0.001, "29,106 W with the cooling")
	s.step_hour()
	check(s.find_site(Site.OFFICE).breaker_on, "it holds")
	for machine: Machine in s.machines_in(Site.OFFICE):
		machine.load_watts = 1200.0
	s.find_site(Site.OFFICE).rack(1).breaker_on = true
	near(s.power_watts(Site.OFFICE), 21600.0 * 1.4, 0.001, "too much for the room")
	s.step_hour()
	var office: Site = s.find_site(Site.OFFICE)
	check(not office.breaker_on, "the main breaker trips")
	check(s.machines_in(Site.OFFICE).all(func(m: Machine) -> bool: return not m.is_on), "each PC is off")
	equal(s.power_watts(Site.OFFICE), 0.0, "the cooling also stops")
	check(s.machines[0].is_on, "the garage goes on")
	equal(_events[-1]["rack"], 0, "the event has no rack")


func test_a_tripped_rack_stays_off_after_the_main_breaker() -> void:
	var s: GameState = _office(2)
	for i: int in 7:
		_add(s, Site.OFFICE)
	var office: Site = s.find_site(Site.OFFICE)
	office.breaker_on = false
	office.rack(1).breaker_on = false
	for machine: Machine in s.machines:
		machine.is_on = false
	equal(s.reset_breaker(Site.OFFICE), "", "the main breaker")
	check(not s.machines[0].is_on and s.machines[6].is_on, "the first rack still has no power")


func test_a_change_of_parts_looks_at_the_breaker_of_its_own_place() -> void:
	var s: GameState = _office(1)
	_add(s, Site.GARAGE)
	_add(s, Site.OFFICE)
	s.breaker_on = false
	s.machines[0].is_on = false
	equal(s.rebuild(s.machines[1].id, _build(s, Site.OFFICE), "Rack PC"), "", "new parts in the office")
	check(s.machines[1].is_on, "the office has power")
	s.breaker_on = true
	s.machines[0].is_on = true
	s.find_site(Site.OFFICE).rack(1).breaker_on = false
	s.machines[1].is_on = false
	equal(s.rebuild(s.machines[1].id, _build(s, Site.OFFICE), "Rack PC"), "", "again")
	check(not s.machines[1].is_on, "its rack has no power")


func test_the_case_decides_the_place_of_a_pc() -> void:
	var s: GameState = _office(1)
	equal(GameState.place_of(_build(s, Site.GARAGE)), Site.GARAGE, "a tower")
	equal(GameState.place_of(_build(s, Site.OFFICE)), Site.OFFICE, "a rack case")
	equal(GameState.place_of(PcBuild.new()), Site.GARAGE, "no case")
	_add(s, Site.GARAGE)
	_add(s, Site.OFFICE)
	for index: int in 2:
		var other: String = Site.OFFICE if index == 0 else Site.GARAGE
		_give_parts(s, other)
		check(s.rebuild_problem(s.machines[index].id, _build(s, other)).contains("rack"), "a PC keeps its kind of case")


func test_the_player_can_name_the_place_of_a_new_pc() -> void:
	var s: GameState = _office(1)
	_give_parts(s, Site.OFFICE)
	_give_parts(s, Site.GARAGE)
	for wrong: Array in [[Site.OFFICE, Site.GARAGE], [Site.GARAGE, Site.OFFICE], [Site.OFFICE, "moon"]]:
		check(not s.assemble(_build(s, wrong[0]), "PC", wrong[1]).is_empty(), "the case of the %s in the %s" % wrong)
	equal(s.machines.size(), 0, "a refused command changes nothing")
	equal(s.assemble(_build(s, Site.OFFICE), "PC", Site.OFFICE), "", "a rack case in the office")
	equal(s.assemble(_build(s, Site.GARAGE), "PC", Site.GARAGE), "", "a tower in the garage")
	equal([s.machines[0].site_id, s.machines[1].site_id], [Site.OFFICE, Site.GARAGE], "their places")


func test_the_shop_sells_a_rack_case_only_to_a_company_with_a_rack() -> void:
	var s: GameState = _state()
	s.hour = 24 * 400
	check(s.buy_problem("case_rack").contains("no rack"), "no rack: " + s.buy_problem("case_rack"))
	s.open_office()
	equal(s.buy_problem("case_rack"), "", "a rack")


func test_a_new_pc_has_a_place_while_one_of_the_two_places_has_space() -> void:
	var s: GameState = _state()
	for i: int in GameState.MAX_MACHINES:
		_add(s, Site.GARAGE)
	check(not s.full_problem().is_empty(), "a full garage and no office")
	s.open_office()
	equal(s.full_problem(), "", "the rack has space")
	for i: int in 6:
		_add(s, Site.OFFICE)
	check(s.full_problem().contains("each rack"), "all is full: " + s.full_problem())


func test_the_office_buys_racks_up_to_three() -> void:
	var s: GameState = _state()
	for problem: String in [s.buy_rack(), s.buy_cooling(1), s.buy_switch(10)]:
		check(not problem.is_empty(), "nothing with no office")
	s.open_office()
	s.cash = 899.0
	check(s.buy_rack().contains("$1"), "too little cash: " + s.buy_rack())
	equal(s.cash, 899.0, "a refused command costs nothing")
	s.cash = 2000.0
	equal(s.buy_rack() + s.buy_rack(), "", "two more racks")
	near(s.cash, 200.0, 0.0001, "$900 each")
	near(s.ledger.day_total(0, "items"), -1800.0, 0.0001, "the ledger")
	s.cash = 2000.0
	check(not s.buy_rack().is_empty(), "no space for a fourth one")
	equal(s.find_site(Site.OFFICE).racks.size(), 3, "three")


func test_each_rack_gets_one_cooling_unit() -> void:
	var s: GameState = _office(2)
	s.cash = 5000.0
	equal(s.buy_cooling(2), "", "the second rack")
	near(s.cash, 2800.0, 0.0001, "$2,200")
	check(not s.find_site(Site.OFFICE).rack(1).has_cooling, "the first one has none")
	check(not s.buy_cooling(2).is_empty(), "not two times")
	check(not s.buy_cooling(3).is_empty(), "no third rack")
	near(s.cash, 2800.0, 0.0001, "no more money")


func test_a_switch_comes_with_a_card_for_each_place() -> void:
	var s: GameState = _office(1)
	var office: Site = s.find_site(Site.OFFICE)
	s.cash = 40000.0
	equal(s.buy_switch(10), "", "10 Gbit/s")
	near(s.cash, 40000.0 - 1600.0 - 600.0, 0.0001, "the switch and six cards")
	equal(s.buy_rack(), "", "one more rack")
	near(s.cash, 37800.0 - 900.0 - 600.0, 0.0001, "it comes with six cards")
	near(office.switch_price(100), 9000.0 + 500.0 * 12.0, 0.0001, "the next switch needs cards for both racks")
	equal(s.buy_switch(100), "", "100 Gbit/s")
	for gb: int in [1, 10, 100, 25]:
		check(not s.buy_switch(gb).is_empty(), "not %d" % gb)
	equal(office.switch_gb, 100, "the fast one stays")


func test_the_cooling_takes_the_heat_and_draws_power() -> void:
	var office: Site = Site.office()
	near(office.temperature_at(5000.0), 30.0, 0.0001, "with no cooling")
	equal(office.cooling_watts(5000.0), 0.0, "no power for it")
	office.rack(1).has_cooling = true
	near(office.temperature_at(5000.0), 20.0, 0.0001, "one unit takes all of it")
	near(office.cooling_watts(5000.0), 2000.0, 0.0001, "and draws 40 percent")
	near(office.temperature_at(8300.0), 22.0, 0.0001, "above its limit, the room gets warmer")
	near(office.cooling_watts(8300.0), 2920.0, 0.0001, "its highest power")
	office.breaker_on = false
	equal(office.cooling_watts(5000.0), 0.0, "with no power, it stands still")


func test_the_heat_of_one_place_does_not_reach_the_other() -> void:
	var s: GameState = _office(1)
	_add(s, Site.GARAGE)
	var garage: float = s.temperature()
	for i: int in 6:
		_add(s, Site.OFFICE, 600)
	_serve_all(s)
	s.stop(s.machines[0].id)
	near(s.temperature(), garage, 0.0001, "the garage")
	check(s.temperature(Site.OFFICE) > 25.0, "the office is warm: %s" % s.temperature(Site.OFFICE))
	equal(s.room_of(s.machines[1]), s.temperature(Site.OFFICE), "the room of a PC")
	near(s.machines[1].heat_cut, Site.RACK_CUT, 0.0001, "the rack cools each PC")
	equal(s.machines[0].heat_cut, s.machine_cut(), "the garage has its own equipment")


func test_a_hot_office_makes_only_its_own_runs_slow() -> void:
	var s: GameState = _office(1)
	_add(s, Site.GARAGE)
	for i: int in 6:
		_add(s, Site.OFFICE, 1000)
	for machine: Machine in s.machines:
		equal(s.start_training(machine.id, "Run", 0.1, 1.0), "", "a run")
	s.step_hour()
	near(s.runs[0].done_hours, 1.0, 0.0001, "the garage has full speed")
	check(s.runs[1].done_hours < 1.0, "the office is slow: %s" % s.runs[1].done_hours)


func test_the_rent_of_the_office_is_a_cost_of_each_hour() -> void:
	var s: GameState = _office(1)
	var cash: float = s.cash
	var fee: float = s.internet.fee_per_hour()
	for i: int in 24:
		s.step_hour()
	near(s.ledger.day_total(0, "office"), -90.0, 0.0001, "$90 for the day")
	near(s.cash, cash - 90.0 - fee * 24.0, 0.0001, "the cash")
	near(s.net_per_second(), -(90.0 / 24.0 + fee) * SimClock.HOURS_PER_SECOND, 0.0001, "the rate")
	for i: int in 24 * 6:
		s.step_hour()
	near(s.daily_profit(), -90.0 - fee * 24.0, 0.0001, "the profit of a day")


func test_a_pc_in_the_office_needs_no_port_of_the_router() -> void:
	var s: GameState = _office(1)
	for i: int in 3:
		_add(s, Site.GARAGE)
	_add(s, Site.OFFICE)
	_model(s)
	equal(s.ports(), 2, "the router")
	equal(s.serve(s.machines[0].id) + s.serve(s.machines[1].id), "", "two PCs")
	check(not s.serve(s.machines[2].id).is_empty(), "no port for a third one")
	equal(s.serve(s.machines[3].id), "", "the rack has its own switch")
	equal(s.ports_used(), 2, "the router does not see it")


func test_the_network_takes_a_part_of_each_pc() -> void:
	near(ModelMath.joint_tflops([17.08], 1.0), 17.08, 1e-9, "one PC alone needs no network")
	near(ModelMath.joint_tflops([17.08, 17.08], 1.0) / 17.08, 0.572, 0.001, "two PCs on the slow switch are worse than one")
	near(ModelMath.joint_tflops([17.08, 17.08], 10.0) / 17.08, 1.601, 0.001, "two PCs on 10 Gbit/s")
	near(ModelMath.joint_tflops([17.08, 17.08, 17.08, 17.08], 100.0) / 17.08, 3.903, 0.001, "four PCs on 100 Gbit/s")
	equal(ModelMath.joint_tflops([1.0, 1.0], 0.0), 0.0, "no network")


func test_only_free_pcs_of_the_office_train_together() -> void:
	var s: GameState = _team(3)
	_add(s, Site.GARAGE)
	_add(s, Site.GARAGE)
	var ids: Array[int] = _all_ids(s)
	check(s.start_training(ids[0], "Team", 0.1, 1.0, [ids[3]]).contains("garage"), "not with the garage")
	check(s.start_training(ids[3], "Team", 0.1, 1.0, [ids[4]]).contains("garage"), "not in the garage")
	check(not s.start_training(ids[0], "Team", 0.1, 1.0, [ids[0]]).is_empty(), "not two times")
	check(not s.start_training(ids[0], "Team", 0.1, 1.0, [999]).is_empty(), "no such PC")
	equal(s.rent_out(ids[1]), "", "one is busy")
	check(s.start_training(ids[0], "Team", 0.1, 1.0, [ids[1]]).contains("busy"), "a busy one")
	equal(s.runs.size(), 0, "no run starts")
	equal(s.start_training(ids[0], "Team", 0.1, 1.0, [ids[2]]), "", "two free ones")
	equal(s.find_run(ids[2]), s.find_run(ids[0]), "both have the same run")
	equal(s.machines[2].job, Machine.Job.TRAIN, "both train")


func test_a_run_of_two_pcs_is_faster_with_a_faster_switch() -> void:
	var s: GameState = _team(2)
	var ids: Array[int] = _all_ids(s)
	s.find_site(Site.OFFICE).switch_gb = 10
	var alone: float = ModelMath.train_hours(0.3, 20.0, s.machines[0].work_tflops())
	equal(s.start_training(ids[0], "Team", 0.3, 20.0, [ids[1]]), "", "start")
	var run: TrainingRun = s.runs[0]
	var like: float = s.team_tflops(ids) / s.machines[0].work_tflops()
	check(like > 1.0 and like < 2.0, "more than one PC, but less than two: %s" % like)
	near(run.total_hours, alone / like, 1e-6, "its hours")
	s.step_hour()
	near(run.done_hours, 1.0, 1e-9, "one hour of work")
	var progress: float = run.progress()
	s.cash = 50000.0
	equal(s.buy_switch(100), "", "a faster switch")
	near(run.progress(), progress, 1e-9, "the progress stays")
	check(run.total_hours < alone / like, "the run is shorter")
	near(run.total_hours, ModelMath.train_hours(0.3, 20.0, s.team_tflops(ids)), 1e-9, "by the new speed")


func test_a_pc_can_join_and_leave_a_run() -> void:
	var s: GameState = _team(3)
	var ids: Array[int] = _all_ids(s)
	s.find_site(Site.OFFICE).switch_gb = 100
	equal(s.start_training(ids[0], "Team", 0.3, 20.0), "", "one PC starts")
	for i: int in 5:
		s.step_hour()
	var run: TrainingRun = s.runs[0]
	var hours: float = run.total_hours
	var progress: float = run.progress()
	check(not s.join_training(ids[1], 999).is_empty(), "no such run")
	equal(s.join_training(ids[1], run.model.id), "", "the second joins")
	check(not s.join_training(ids[1], run.model.id).is_empty(), "it is in the run")
	check(run.total_hours < hours, "the run gets faster")
	near(run.progress(), progress, 1e-9, "with the same progress")
	equal(s.stop(ids[0]), "", "the first one leaves")
	equal([s.runs.size(), run.machine_id], [1, ids[1]], "the run goes on with the other")
	near(run.total_hours, hours, 1e-6, "at the speed of one PC")
	near(run.progress(), progress, 1e-9, "and the progress stays")
	equal(s.stop(ids[1]), "", "the last one leaves")
	equal(s.runs.size(), 0, "the run ends")


func test_the_light_of_a_place_follows_its_main_breaker_and_the_street() -> void:
	var s: GameState = GameState.create(Catalog.new(), 1)
	equal([s.has_light(), s.has_light(Site.OFFICE)], [true, false], "no office, no light in it")
	s.open_office()
	var office: Site = s.find_site(Site.OFFICE)
	office.racks[0].ups_wh = Site.UPS_WH
	office.racks[0].breaker_on = false
	equal(s.has_light(Site.OFFICE), true, "the breaker of a rack is only for the rack")
	office.cut_until = 10
	equal([s.has_light(), s.has_light(Site.OFFICE)], [true, false], "a cut hits the office, and the UPS gives no light")
	office.cut_until = 0
	office.breaker_on = false
	equal(s.has_light(Site.OFFICE), false, "the main breaker")
	s.breaker_on = false
	equal(s.has_light(), false, "the breaker of the garage")


func test_a_place_knows_its_heat_without_one_pc() -> void:
	var s: GameState = _state()
	s.open_office()
	_add(s, Site.GARAGE)
	_add(s, Site.OFFICE)
	_add(s, Site.OFFICE)
	var garage: Machine = s.machines_in(Site.GARAGE)[0]
	var office: Machine = s.machines_in(Site.OFFICE)[0]
	near(s.temperature_without(0, Site.OFFICE), s.temperature(Site.OFFICE), 1e-9, "all PCs of the office")
	near(s.temperature(Site.OFFICE) - s.temperature_without(office.id, Site.OFFICE), office.watts() * Site.OFFICE_C_PER_WATT, 1e-9, "without one")
	near(s.temperature_without(office.id), s.temperature(), 1e-9, "a PC of the office does not heat the garage")
	check(s.temperature_without(garage.id) < s.temperature(), "the garage without its PC")
	equal([s.machine_cut(Site.OFFICE), office.heat_cut], [Site.RACK_CUT, Site.RACK_CUT], "a rack cools its PCs")
	near(RoomPower.C_PER_WATT * (1.0 + s.heat_change(Site.OFFICE)), Site.OFFICE_C_PER_WATT, 1e-9, "the heat of one watt")


func test_a_run_goes_on_when_one_rack_has_no_power() -> void:
	var s: GameState = _team(7)
	var ids: Array[int] = _all_ids(s)
	s.find_site(Site.OFFICE).switch_gb = 100
	equal(s.start_training(ids[0], "Team", 0.3, 20.0, [ids[6]]), "", "one PC in each rack")
	near(s.run_speed(s.runs[0]), 1.0, 1e-9, "full speed")
	s.find_site(Site.OFFICE).rack(2).breaker_on = false
	s.machines[6].is_on = false
	var one: float = s.machines[0].work_tflops()
	near(s.run_speed(s.runs[0]), one / s.team_tflops([ids[0], ids[6]]), 1e-9, "one PC, and it waits for nobody")
	s.find_site(Site.OFFICE).rack(1).breaker_on = false
	for machine: Machine in s.machines:
		machine.is_on = false
	equal(s.run_speed(s.runs[0]), 0.0, "no power")
	s.step_hour()
	equal(s.runs[0].done_hours, 0.0, "the run waits")
	check(_read(s, s.to_dict()) != null, "the save of it is good")


func test_the_end_of_a_run_frees_each_pc() -> void:
	var s: GameState = _team(2)
	s.find_site(Site.OFFICE).switch_gb = 100
	equal(s.start_training(s.machines[0].id, "Team", 0.1, 1.0, [s.machines[1].id]), "", "start")
	for i: int in ceili(s.runs[0].total_hours) + 1:
		s.step_hour()
	equal([s.runs.size(), s.models.size()], [0, 1], "one model")
	for machine: Machine in s.machines:
		equal(machine.job, Machine.Job.IDLE, "free")


func test_a_weak_supply_leaves_the_run_to_the_others() -> void:
	var s: GameState = _team(2)
	s.machines[0].supply_watts = 1.0
	equal(s.start_training(s.machines[0].id, "Team", 0.1, 1.0, [s.machines[1].id]), "", "start")
	check(not s.machines[0].is_on, "the first turns off")
	equal(s.runs[0].machine_ids, [s.machines[1].id] as Array[int], "the other one trains")


func test_the_outlook_agrees_with_the_run() -> void:
	var s: GameState = _office(2)
	for i: int in 8:
		_add(s, Site.OFFICE, 1000)
	s.find_site(Site.OFFICE).switch_gb = 10
	s.find_site(Site.OFFICE).rack(1).has_cooling = true
	var ids: Array[int] = _all_ids(s)
	var look: Dictionary = s.team_outlook(ids)
	equal(look["rack"], 0, "each rack holds it")
	equal(s.start_training(ids[0], "Team", 0.1, 1.0, ids.slice(1)), "", "start")
	near(look["speed"], s.run_speed(s.runs[0]), 1e-9, "the speed")
	near(look["room_watts"], s.power_watts(Site.OFFICE), 1e-6, "the watts of the room")
	near(look["hottest_c"], s.machines[0].temperature(s.temperature(Site.OFFICE)), 1e-9, "the heat")
	for machine: Machine in s.machines:
		machine.load_watts = 1300.0
	equal(s.team_outlook(ids)["rack"], 1, "six PCs are too many for the first rack")


func test_an_office_game_saves_and_loads() -> void:
	var s: GameState = _office(2)
	s.find_site(Site.OFFICE).rack(2).has_cooling = true
	s.find_site(Site.OFFICE).switch_gb = 10
	_add(s, Site.GARAGE)
	for i: int in 8:
		_add(s, Site.OFFICE)
	_serve_all(s)
	s.stop(s.machines[2].id)
	s.stop(s.machines[7].id)
	equal(s.start_training(s.machines[2].id, "Team", 0.3, 20.0, [s.machines[7].id]), "", "a run on two PCs")
	for i: int in 30:
		s.step_hour()
	var folder: String = OS.get_cache_dir().path_join("ww_site_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var store: SaveStore = SaveStore.new(folder)
	store.lines = s.internet.plans
	equal(store.save(s), "", "save")
	var again: GameState = store.load_latest(s.catalog, s.item_catalog)
	equal(again.to_dict() if again else {}, s.to_dict(), "equal after the load")
	if again != null:
		for i: int in 200:
			s.step_hour()
			again.step_hour()
		equal(again.to_dict(), s.to_dict(), "the same future")
	remove_folder(folder)


func test_a_place_that_does_not_agree_makes_a_bad_save() -> void:
	var s: GameState = _office(1)
	_add(s, Site.GARAGE)
	_add(s, Site.OFFICE)
	_add(s, Site.OFFICE)
	check(_read(s, s.to_dict()) != null, "the state is good")
	var changes: Array[Array] = [
		[["sites"], []], [["sites", 0, "id"], "garage"], [["sites", 0, "racks"], []], [["sites", 0, "breaker_on"], 1],
		[["sites", 0, "breaker_on"], false], [["sites", 0, "racks", 0, "breaker_on"], false],
		[["sites", 0, "racks", 0, "has_cooling"], null], [["sites", 0, "switch_gb"], 25], [["sites", 0, "switch_gb"], 0], [["machines", 1, "slot"], 2], [["machines", 1, "slot"], 0],
		[["machines", 1, "slot"], 7], [["machines", 1, "rack"], 2], [["machines", 1, "rack"], 0],
		[["machines", 0, "slot"], 1], [["machines", 1, "site"], "garage"], [["machines", 0, "site"], "moon"],
	]
	for change: Array in changes:
		var d: Dictionary = s.to_dict()
		var place: Variant = d
		for key: Variant in (change[0] as Array).slice(0, -1):
			place = place[key]
		place[change[0][-1]] = change[1]
		equal(_read(s, d), null, "%s = %s" % change)
	var twice: Dictionary = s.to_dict()
	twice["sites"].append(twice["sites"][0].duplicate(true))
	equal(_read(s, twice), null, "two offices")


func test_the_finances_show_the_office_only_after_the_move() -> void:
	var s: GameState = _state()
	check(not MoneyReport.kinds(s).has("office"), "no row in the garage")
	s.open_office()
	check(MoneyReport.kinds(s).has("office"), "a row after the move")


# --------------------------------------------------------------------------------- helpers

func _read(s: GameState, d: Dictionary) -> GameState:
	return GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)


func _types() -> Array:
	return _events.map(func(event: Dictionary) -> String: return event["type"])


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in TYPES:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	parts.add(TestParts.make("psu", {"id": "psu_big", "capacity_w": 3000}))
	for watts: int in [450, 600, 1000, 1200]:
		parts.add(TestParts.make("gpu", {"id": "gpu_%d" % watts, "watts": watts}))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new())
	s.cash = 1000.0
	s.happened.connect(func(event: Dictionary) -> void:
		if (event["type"] as String).ends_with("tripped"):
			_events.append(event))
	return s


func _office(racks: int) -> GameState:
	var s: GameState = _state()
	s.open_office()
	for i: int in racks - 1:
		s.find_site(Site.OFFICE).racks.append(Site.Rack.new())
	return s


## `count` free PCs in the office, in as many racks as they need.
func _team(count: int) -> GameState:
	var s: GameState = _office(ceili(count / float(Site.RACK_PLACES)))
	for i: int in count:
		_add(s, Site.OFFICE)
	return s


func _all_ids(s: GameState) -> Array[int]:
	var ids: Array[int] = []
	for machine: Machine in s.machines:
		ids.append(machine.id)
	return ids


func _ids(site_id: String, card_watts: int) -> Array[String]:
	var ids: Array[String] = TestParts.ids(site_id)
	if card_watts > 0:
		ids[ids.find("gpu")] = "gpu_%d" % card_watts
		ids[ids.find("psu")] = "psu_big"
	return ids


func _give_parts(s: GameState, site_id: String, card_watts: int = 0) -> void:
	s.inventory.append_array(_ids(site_id, card_watts))


func _build(s: GameState, site_id: String, card_watts: int = 0) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for id: String in _ids(site_id, card_watts):
		build.place(s.catalog.find(id))
	return build


func _add(s: GameState, site_id: String, card_watts: int = 0) -> void:
	_give_parts(s, site_id, card_watts)
	equal(s.assemble(_build(s, site_id, card_watts), "PC"), "", "a PC in the %s" % site_id)


func _model(s: GameState) -> void:
	var model: AiModel = AiModel.new()
	model.id = 5000
	model.name = "Test"
	model.params_b = 0.1
	model.tokens_b = 1.0
	model.quality = 40.0
	s.models.append(model)
	s._next_id = 5001
	s.live_model_id = model.id


func _serve_all(s: GameState) -> void:
	_model(s)
	for machine: Machine in s.machines:
		machine.job = Machine.Job.SERVE
