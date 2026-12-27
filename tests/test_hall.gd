extends TestCase
## The hall: the third place of the company. It has racks as the office, with its own values.

## A server with these watts for its card needs 1,750 W in all.
const SERVER_CARD_W: int = 1595

var _events: Array[Dictionary] = []


func test_the_hall_opens_one_time_after_the_office() -> void:
	var s: GameState = _state()
	check(s.open_hall().contains("office"), "not before the office: " + s.open_hall())
	equal(s.sites.size(), 1, "a refused command changes nothing")
	s.open_office()
	var cash: float = s.cash
	equal(s.open_hall(), "", "it opens")
	check(s.has_hall() and s.has_office(), "both are there")
	equal(s.cash, cash, "the opening takes no money")
	equal(s.find_site(Site.HALL).racks.size(), 1, "one rack")
	check(not s.open_hall().is_empty(), "it cannot open two times")
	equal(s.sites.size(), 3, "three places")


func test_nothing_goes_to_the_hall_before_it_is_open() -> void:
	var s: GameState = _state()
	s.open_office()
	equal([s.power_watts(Site.HALL), s.free_place(Site.HALL)], [0.0, Vector2i.ZERO], "no watts and no place")
	_give_parts(s, Site.HALL)
	for problem: String in [
			s.assemble(_build(s, Site.HALL), "PC", Site.HALL), s.buy_rack(Site.HALL), s.buy_cooling(1, Site.HALL),
			s.buy_ups(1, Site.HALL), s.buy_switch(10, Site.HALL), s.reset_breaker(Site.HALL)]:
		equal(problem, "You do not have a hall.", "a command")


func test_the_hall_holds_32_pcs_in_8_racks() -> void:
	var s: GameState = _hall(1)
	for i: int in 7:
		equal(s.buy_rack(Site.HALL), "", "one more rack")
	check(s.buy_rack(Site.HALL).contains("8 racks"), "no ninth one: " + s.buy_rack(Site.HALL))
	equal(s.find_site(Site.OFFICE).racks.size(), 1, "the office gets none")
	for i: int in 32:
		_add(s, Site.HALL)
	equal([s.machines[3].rack, s.machines[3].slot], [1, 4], "the last PC of the first rack")
	equal([s.machines[4].rack, s.machines[4].slot], [2, 1], "the first PC of the second rack")
	equal([s.machines[31].rack, s.machines[31].slot], [8, 4], "the last PC")
	check(s.full_racks_problem(Site.HALL).contains("32"), "full: " + s.full_racks_problem(Site.HALL))
	equal(s.free_place(), Vector2i(1, 1), "the office is empty")
	equal(s.machine_at(1, 1), null, "and its first place too")
	equal(s.machine_at(2, 1, Site.HALL), s.machines[4], "a place of the hall")


func test_a_rack_case_with_no_named_place_goes_to_the_office() -> void:
	var s: GameState = _hall(1)
	_give_parts(s, Site.OFFICE)
	equal(s.assemble(_build(s, Site.OFFICE), "PC"), "", "a PC")
	equal(s.machines[0].site_id, Site.OFFICE, "its place")


func test_the_shop_sells_a_server_part_only_to_a_company_with_a_hall() -> void:
	var s: GameState = _state()
	s.catalog.add(TestParts.server_case())
	s.hour = 40 * 24
	s.open_office()
	check(s.buy_problem("case_server").contains("hall"), "an office is not enough: " + s.buy_problem("case_server"))
	equal(s.buy_problem("case_rack"), "", "a rack case is for the office")
	s.open_hall()
	equal(s.buy("case_server"), "", "with a hall")


func test_a_server_case_goes_to_the_hall_and_never_to_the_office() -> void:
	var s: GameState = _hall(1)
	s.catalog.add(TestParts.server_case())
	_give_parts(s, Site.OFFICE)
	s.inventory.append("case_server")
	var build: PcBuild = _build(s, Site.OFFICE)
	build.place(s.catalog.find("case_server"))
	check(s.assemble(build, "PC", Site.OFFICE).contains("server case"), "not in the office")
	check(not s.assemble(build, "PC", Site.GARAGE).is_empty(), "not in the garage")
	equal(s.assemble(build, "PC"), "", "with no named place")
	equal(s.machines[0].site_id, Site.HALL, "its place")
	var saved: Dictionary = s.to_dict()
	check(_read(s, saved) != null, "the save is good")
	saved["machines"][0]["site"] = Site.OFFICE
	equal(_read(s, saved), null, "a save with the server in the office is damaged")


func test_a_pc_of_the_office_does_not_get_a_server_case() -> void:
	var s: GameState = _hall(1)
	s.catalog.add(TestParts.server_case())
	_add(s, Site.OFFICE)
	_add(s, Site.HALL)
	s.inventory.append("case_server")
	var build: PcBuild = _build(s, Site.OFFICE)
	build.place(s.catalog.find("case_server"))
	check(s.rebuild_problem(s.machines[0].id, build).contains("server case"), "the PC of the office")
	equal(s.rebuild_problem(s.machines[1].id, build), "", "the PC of the hall")


func test_only_a_company_with_a_hall_gets_the_mail_about_a_server_card() -> void:
	for has_hall: bool in [false, true]:
		var s: GameState = _hall(1) if has_hall else _state()
		s.catalog.add(TestParts.make("gpu", {"id": "gpu_server", "fans": 0, "launch": s.iso_date()}))
		MailRules._send_new_cards(s)
		var mails: int = s.mailbox.mails().filter(func(mail: Dictionary) -> bool: return mail["key"] == "new_card").size()
		equal(mails, 1 if has_hall else 0, "the mails with a hall: %s" % has_hall)


func test_a_new_pc_has_a_place_while_the_hall_has_space() -> void:
	var s: GameState = _hall(1)
	for i: int in GameState.MAX_MACHINES:
		_add(s, Site.GARAGE)
	for i: int in 6:
		_add(s, Site.OFFICE)
	equal(s.full_problem(), "", "the rack of the hall")
	for i: int in 4:
		_add(s, Site.HALL)
	check(not s.full_problem().is_empty(), "all is full")


func test_a_rack_holds_four_strong_servers() -> void:
	var s: GameState = _hall(2)
	for i: int in 5:
		_add(s, Site.HALL, SERVER_CARD_W)
	_rent_all(s)
	near(s.rack_watts(1, Site.HALL), 7000.0, 0.001, "four servers of 1,750 W")
	equal(s.rack_watts(1), 0.0, "the first rack of the office is another one")
	s.step_hour()
	check(s.machines.all(func(m: Machine) -> bool: return m.is_on), "the rack holds them")
	for machine: Machine in s.machines:
		machine.load_watts = 1850.0
	s.step_hour()
	var hall: Site = s.find_site(Site.HALL)
	check(not hall.rack(1).breaker_on and hall.rack(2).breaker_on and hall.breaker_on, "7,400 W are too many")
	check(not s.machines[0].is_on and s.machines[4].is_on, "only the first rack is off")
	equal([_of("office_tripped").size(), _of("office_tripped")[0]["site"], _of("office_tripped")[0]["rack"]],
			[1, Site.HALL, 1], "the event names the place and the rack")
	equal(s.reset_breaker(Site.HALL, 1), "", "the reset")
	check(s.machines[0].is_on, "on again")


func test_the_main_breaker_of_the_hall_leaves_the_office_on() -> void:
	var s: GameState = _hall(8)
	_add(s, Site.OFFICE)
	for i: int in 28:
		_add(s, Site.HALL, SERVER_CARD_W)
	_rent_all(s)
	near(s.power_watts(Site.HALL), 49000.0, 0.001, "28 servers")
	s.step_hour()
	check(s.find_site(Site.HALL).breaker_on, "50 kW hold them")
	s.find_site(Site.HALL).rack(1).has_cooling = true
	s.step_hour()
	check(not s.find_site(Site.HALL).breaker_on, "with a cooling unit, it is too much")
	check(s.find_site(Site.OFFICE).breaker_on and s.machines[0].is_on, "the office goes on")
	equal(s.power_watts(Site.HALL), 0.0, "the hall draws nothing")
	equal(_of("office_tripped")[-1]["rack"], 0, "the main breaker")


func test_the_hall_has_its_own_heat() -> void:
	var s: GameState = _hall(2)
	for i: int in 8:
		_add(s, Site.HALL, SERVER_CARD_W)
	_rent_all(s)
	near(s.temperature(Site.HALL), 34.0, 0.001, "14 kW with no cooling")
	equal(s.temperature(Site.OFFICE), RoomPower.ROOM_C, "the office stays cool")
	check(s.machines[0].temperature(s.temperature(Site.HALL)) > RoomPower.HOT_C, "the servers are hot")
	for rack: int in [1, 2]:
		equal(s.buy_cooling(rack, Site.HALL), "", "a cooling unit")
	near(s.temperature(Site.HALL), RoomPower.ROOM_C, 0.001, "two units take all of it")
	check(s.machines[0].temperature(s.temperature(Site.HALL)) < RoomPower.HOT_C, "the servers have full speed")
	near(s.temperature_without(s.machines[0].id, Site.HALL), RoomPower.ROOM_C, 0.001, "without one server")
	near(s.machines[0].heat_cut, SiteKind.HALL_RACK_CUT, 0.0001, "the rack cools each server")
	near(RoomPower.C_PER_WATT * (1.0 + s.heat_change(Site.HALL)), SiteKind.HALL_C_PER_WATT, 1e-9, "the heat of one watt")
	near(s.power_limit(Site.HALL), 50000.0, 0.001, "the limit")


func test_the_rent_of_the_hall_is_a_cost_of_each_hour() -> void:
	var s: GameState = _hall(1)
	for i: int in 24:
		s.step_hour()
	var first: float = SiteKind.HALL_RENT_PER_DAY + SiteKind.HALL_RACK_RENT_PER_DAY
	near(s.ledger.day_total(0, "office"), -90.0 - first, 0.0001, "$90 for the office, and the rent of the hall with one rack")
	near(s.office_rent_per_hour(), (90.0 + first) / 24.0, 0.0001, "the rate")


func test_each_rack_of_the_hall_adds_to_its_rent() -> void:
	var s: GameState = _hall(1)
	for count: int in range(1, SiteKind.HALL_RACKS + 1):
		if count > 1:
			equal(s.buy_rack(Site.HALL), "", "one more rack")
		near(s.find_site(Site.HALL).rent_per_day(), SiteKind.HALL_RENT_PER_DAY + SiteKind.HALL_RACK_RENT_PER_DAY * float(count), 0.0001, "%d racks" % count)
	near(s.find_site(Site.HALL).rent_per_day(), 2000.0, 100.0, "a full hall")
	equal(s.buy_rack(Site.OFFICE), "", "a rack of the office")
	near(s.find_site(Site.OFFICE).rent_per_day(), 90.0, 0.0001, "the office has one rent")
	near(s.find_site(Site.GARAGE).rent_per_day(), 0.0, 0.0001, "the garage has none")
	# The rent comes from the racks, so a save has no value for it.
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog)
	near(again.office_rent_per_hour(), s.office_rent_per_hour(), 0.0001, "after the load")


func test_a_rack_of_the_hall_has_four_network_cards() -> void:
	var s: GameState = _hall(1)
	equal(s.buy_switch(10, Site.HALL), "", "a switch")
	near(s.ledger.day_total(0, "items"), -1600.0 - 400.0, 0.0001, "with four cards")
	equal([s.find_site(Site.HALL).switch_gb, s.find_site(Site.OFFICE).switch_gb], [10, 1], "only the hall has it")
	near(s.find_site(Site.HALL).rack_price(), 900.0 + 400.0, 0.0001, "the next rack")


func test_an_empty_hall_does_not_change_the_office() -> void:
	var alone: GameState = TestParts.no_events(_busy_office())
	var both: GameState = TestParts.no_events(_busy_office())
	both.open_hall()
	for i: int in 24 * 100:
		alone.step_hour()
		both.step_hour()
	var want: Dictionary = alone.to_dict()
	var got: Dictionary = both.to_dict()
	near(both.cash, alone.cash - both.find_site(Site.HALL).rent_per_day() * 100.0, 0.001, "only the rent is new")
	for key: String in want:
		# The bank makes its offer with the hall, and the hall has its own power cuts with reports and
		# its own achievement.
		if not key in ["cash", "sites", "ledger", "mailbox", "bank", "incidents", "records"]:
			equal(got[key], want[key], key)
	equal(got["sites"][0], want["sites"][0], "the office")


func test_a_game_with_a_hall_saves_and_loads() -> void:
	var s: GameState = _busy_office()
	s.open_hall()
	s.find_site(Site.HALL).racks.append(Site.Rack.new())
	s.buy_ups(1, Site.HALL)
	s.buy_cooling(2, Site.HALL)
	s.buy_switch(10, Site.HALL)
	for i: int in 7:
		_add(s, Site.HALL)
	for i: int in range(8, 11):
		equal(s.rent_out(s.machines[i].id), "", "a rental")
	for i: int in 30:
		s.step_hour()
	var folder: String = OS.get_cache_dir().path_join("ww_hall_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var store: SaveStore = SaveStore.new(folder)
	store.lines = s.internet.plans
	equal(store.save(s), "", "save")
	var again: GameState = store.load_latest(s.catalog, s.item_catalog)
	remove_folder(folder)
	equal(again.to_dict() if again else {}, s.to_dict(), "equal after the load")
	if again != null:
		for i: int in 24 * 50:
			s.step_hour()
			again.step_hour()
		equal(again.to_dict(), s.to_dict(), "the same future")


func test_a_hall_that_does_not_agree_makes_a_bad_save() -> void:
	var s: GameState = _hall(1)
	_add(s, Site.HALL)
	check(_read(s, s.to_dict()) != null, "the state is good")
	var d: Dictionary = s.to_dict()
	d["sites"].reverse()
	equal(_read(s, d), null, "the hall before the office")
	d = s.to_dict()
	d["sites"].remove_at(0)
	equal(_read(s, d), null, "a hall with no office")
	d = s.to_dict()
	d["sites"].append(d["sites"][1].duplicate(true))
	equal(_read(s, d), null, "two halls")
	d = s.to_dict()
	d["machines"][0]["slot"] = 5
	equal(_read(s, d), null, "a fifth place in a rack")
	d = s.to_dict()
	for i: int in 8:
		d["sites"][1]["racks"].append(d["sites"][1]["racks"][0].duplicate())
	equal(_read(s, d), null, "nine racks")


func test_a_team_stays_inside_one_place() -> void:
	var s: GameState = _hall(1)
	for site_id: String in [Site.OFFICE, Site.HALL, Site.HALL, Site.HALL, Site.GARAGE]:
		_add(s, site_id)
	var ids: Array[int] = []
	for machine: Machine in s.machines:
		ids.append(machine.id)
	var problem: String = s.start_training(ids[0], "Team", 0.1, 5.0, [ids[1]])
	check(problem.contains("hall") and problem.contains("office"), "not in two places: " + problem)
	check(s.start_training(ids[1], "Team", 0.1, 5.0, [ids[4]]).contains("garage"), "not with the garage")
	equal(s.runs.size(), 0, "no run starts")
	equal(s.team_mates(ids[1]), [ids[2], ids[3]] as Array[int], "the free PCs of the hall")
	equal(s.team_mates(ids[0]), [] as Array[int], "the PC of the office is alone")
	equal(s.start_training(ids[1], "Team", 0.1, 5.0, [ids[2]]), "", "a team of the hall")
	check(s.join_training(ids[0], s.runs[0].model.id).contains("office"), "the PC of the office cannot join")
	equal(s.join_training(ids[3], s.runs[0].model.id), "", "one more PC of the hall can")
	var d: Dictionary = s.to_dict()
	check(_read(s, d) != null, "the save is good")
	(d["runs"][0]["machines"] as Array).append(ids[0])
	d["machines"][0]["job"] = int(Machine.Job.TRAIN)
	equal(_read(s, d), null, "a team in two places makes a bad save")


func test_a_team_uses_the_network_of_its_own_place() -> void:
	var s: GameState = _hall(1)
	for site_id: String in [Site.OFFICE, Site.OFFICE, Site.HALL, Site.HALL]:
		_add(s, site_id)
	var ids: Array[int] = []
	for machine: Machine in s.machines:
		ids.append(machine.id)
	near(s.team_tflops([ids[0], ids[1]]), s.team_tflops([ids[2], ids[3]]), 1e-9, "two equal switches")
	var before: float = s.team_tflops([ids[0], ids[1]])
	s.start_training(ids[2], "Team", 0.1, 5.0, [ids[3]])
	var hours: float = s.runs[0].total_hours
	equal(s.buy_switch(100, Site.HALL), "", "a fast switch in the hall")
	near(s.team_tflops([ids[0], ids[1]]), before, 1e-9, "the office is as before")
	check(s.team_tflops([ids[2], ids[3]]) > before, "the hall is faster")
	check(s.runs[0].total_hours < hours, "its run too")


func test_the_outlook_reads_the_racks_of_the_hall() -> void:
	var s: GameState = _hall(2)
	for i: int in 5:
		_add(s, Site.HALL, SERVER_CARD_W)
	var ids: Array[int] = []
	for machine: Machine in s.machines:
		ids.append(machine.id)
	var look: Dictionary = s.team_outlook(ids)
	equal(look["rack"], 0, "each rack holds it")
	equal(s.start_training(ids[0], "Team", 0.1, 5.0, ids.slice(1)), "", "start")
	near(look["speed"], s.run_speed(s.runs[0]), 1e-9, "the speed")
	near(look["room_watts"], s.power_watts(Site.HALL), 1e-6, "the watts")
	for machine: Machine in s.machines:
		machine.load_watts = 1850.0
	equal(s.team_outlook(ids)["rack"], 1, "7,400 W are too many")


func test_the_servers_of_the_hall_carry_users_and_contracts() -> void:
	var s: GameState = _hall(1)
	for site_id: String in [Site.GARAGE, Site.OFFICE, Site.HALL, Site.HALL]:
		_add(s, site_id)
	_model(s)
	equal(s.serve(s.machines[0].id) + s.serve(s.machines[1].id), "", "the garage and the office")
	var one: float = s.office_capacity()
	near(s.capacity(), one * 2.0, 0.001, "two PCs")
	equal(s.serve(s.machines[2].id) + s.serve(s.machines[3].id), "", "the hall")
	near(s.office_capacity(), one * 3.0, 0.001, "a contract counts the office and the hall")
	near(s.capacity(), one * 4.0, 0.001, "all PCs")
	equal(s.ports_used(), 1, "a rack has its own switch")
	var contract: Contract = ContractBook.offer(7, 0, 50.0)
	contract.id = s._take_id()
	contract.users = floori(one * 2.5)
	contract.start = 1
	contract.end = 10000
	s.contracts.append(contract)
	s.step_hour()
	s.step_hour()
	check(not contract.is_down, "the office alone is too small, but both together are not")


func test_a_part_of_a_server_can_die() -> void:
	var s: GameState = _hall(1)
	_add(s, Site.HALL)
	for i: int in FaultBook.FAULT_DAYS * 48:
		s.step_hour()
	check(not s.machines[0].dead_part.is_empty(), "one fault in 120 days")
	equal(_of("pc_fault").size(), 1, "one event")
	s.hire(Staff.TECHNICIAN)
	for i: int in 24 * 3:
		s.step_hour()
	equal(s.machines[0].dead_part, "", "the technician also repairs a server")


func test_each_street_has_its_own_power_cut() -> void:
	var s: GameState = _hall(2)
	for site_id: String in [Site.OFFICE, Site.HALL, Site.HALL, Site.HALL, Site.HALL, Site.HALL]:
		_add(s, site_id)
	equal(s.buy_ups(1, Site.HALL), "", "a UPS for the first rack")
	var length: int = FaultBook.CUT_DAYS * 24
	var time: Vector2i = HallPower.cut(s.rng.seed, length)
	check(time != FaultBook.cut(s.rng.seed, length), "two streets")
	s.hour = time.x - 1
	s.step_hour()
	check(s.find_site(Site.HALL).is_cut() and not s.find_site(Site.OFFICE).is_cut(), "only the hall has no power")
	check(s.machines[0].is_on, "the PC of the office is on")
	check(s.machines[1].is_on and not s.machines[5].is_on, "the UPS holds the first rack")
	equal([_of("power_cut").size(), _of("power_cut")[0]["site"]], [1, Site.HALL], "the event names the place")
	check(s.mailbox.mails().all(func(mail: Dictionary) -> bool: return mail["key"] != "power_cut"), "no letter")
	var again: GameState = _read(s, s.to_dict())
	equal(again.to_dict()["sites"] if again else [], s.to_dict()["sites"], "a save in the cut")
	s.machines[5].dead_part = ""
	while s.hour < time.y:
		s.step_hour()
	check(s.machines[5].is_on and not s.find_site(Site.HALL).is_cut(), "the power is back")
	equal(_of("power_back").size(), 1, "one event")


func test_a_new_hall_has_no_cut_in_its_first_days() -> void:
	var s: GameState = _hall(1)
	var time: Vector2i = HallPower.cut(s.rng.seed, FaultBook.CUT_DAYS * 24)
	s.hour = time.x - 1
	s.find_site(Site.HALL).since = time.x - 24
	s.step_hour()
	check(not s.find_site(Site.HALL).is_cut(), "one day after the opening")


# --------------------------------------------------------------------------------- helpers

func _read(s: GameState, d: Dictionary) -> GameState:
	return GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)


func _of(type: String) -> Array[Dictionary]:
	return _events.filter(func(event: Dictionary) -> bool: return event["type"] == type)


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	parts.add(TestParts.make("psu", {"id": "psu_big", "capacity_w": 3000}))
	parts.add(TestParts.make("gpu", {"id": "gpu_big", "watts": SERVER_CARD_W}))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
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


## An office with 8 PCs that serve, train, and rent, and with a contract and a technician.
func _busy_office() -> GameState:
	var s: GameState = _state()
	s.open_office()
	s.buy_rack()
	for i: int in 8:
		_add(s, Site.OFFICE)
	_model(s)
	for i: int in 4:
		equal(s.serve(s.machines[i].id), "", "a server")
	equal(s.start_training(s.machines[4].id, "Team", 0.1, 20.0, [s.machines[5].id]), "", "a run")
	equal(s.rent_out(s.machines[6].id), "", "a rental")
	equal(s.hire(Staff.TECHNICIAN), "", "a technician")
	return s


func _give_parts(s: GameState, site_id: String, card_watts: int = 0) -> void:
	for part: Part in _build(s, site_id, card_watts).all_parts():
		s.inventory.append(part.id)


func _build(s: GameState, site_id: String, card_watts: int = 0) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		build.place(s.catalog.find(id + "_big" if card_watts > 0 and id in ["gpu", "psu"] else id))
	return build


func _add(s: GameState, site_id: String, card_watts: int = 0) -> void:
	_give_parts(s, site_id, card_watts)
	equal(s.assemble(_build(s, site_id, card_watts), "PC", site_id), "", "a PC in the %s" % site_id)


func _model(s: GameState) -> void:
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Test"
	model.params_b = 0.1
	model.tokens_b = 1.0
	model.quality = 50.0
	s.models.append(model)
	s.live_model_id = model.id


func _rent_all(s: GameState) -> void:
	for machine: Machine in s.machines:
		equal(s.rent_out(machine.id), "", "a rental")
