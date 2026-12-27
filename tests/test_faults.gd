extends TestCase
## Tests of the faults of the office: the dead parts, the spare parts, the power cuts, and the UPS.

const TYPES: Array[String] = PcBuild.SLOTS

var _events: Array[Dictionary] = []


func test_each_pc_has_one_fault_in_120_days() -> void:
	for id: int in [1, 2, 30]:
		for part: int in 2:
			var count: int = 0
			for hour: int in FaultBook.FAULT_DAYS * 24:
				count += int(FaultBook.is_fault(7, id, part * FaultBook.FAULT_DAYS * 24 + hour))
			equal(count, 1, "the PC %d in the part %d" % [id, part])


func test_each_type_of_part_can_die() -> void:
	var s: GameState = _office(1)
	var seen: Dictionary[String, int] = {}
	for hour: int in 600:
		var part: Part = FaultBook.dead_part(s.machines[0].build, 7, 1, hour)
		seen[part.type] = seen.get(part.type, 0) + 1
	for type: String in seen:
		check(FaultBook.WEIGHTS.has(type), "%s never dies" % type)
	equal(seen.size(), FaultBook.WEIGHTS.size(), "all types")
	check(seen["psu"] > seen["motherboard"], "a power supply dies more often")
	equal(FaultBook.dead_part(PcBuild.new(), 7, 1, 1), null, "no part")


func test_a_power_cut_comes_one_time_in_45_days() -> void:
	for part: int in 20:
		var first: int = part * FaultBook.CUT_DAYS * 24
		var time: Vector2i = FaultBook.cut(7, first)
		check(time.x >= first and time.y <= first + FaultBook.CUT_DAYS * 24, "inside its part")
		check(time.y - time.x >= 1 and time.y - time.x <= 4, "1 to 4 hours")
		equal(FaultBook.cut(7, time.y - 1), time, "the same cut in each hour")


func test_only_a_pc_of_the_office_gets_a_fault() -> void:
	var s: GameState = _office(1)
	_add(s, Site.GARAGE)
	for i: int in FaultBook.FAULT_DAYS * 48:
		s.step_hour()
	check(not s.machines[0].dead_part.is_empty(), "the PC of the office")
	equal(s.machines[1].dead_part, "", "the PC of the garage")
	equal(_types().count("pc_fault"), 1, "a dead PC has no second fault")


func test_a_dead_part_stops_the_pc_until_a_spare_one_is_in() -> void:
	var s: GameState = _office(1)
	var machine: Machine = s.machines[0]
	equal(s.rent_out(machine.id), "", "rent")
	FaultRules._break_part(s, machine)
	var dead: String = machine.dead_part
	check(not dead.is_empty() and not machine.is_on, "it is off")
	equal(machine.job, Machine.Job.RENT, "it keeps its job")
	equal(s.rent_per_hour(), 0.0, "it earns nothing")
	check(s.swap_problem(machine.id).contains("no spare"), s.swap_problem(machine.id))
	check(not s.swap_part(machine.id).is_empty(), "no spare part")
	equal(s.reset_breaker(Site.OFFICE, 0), "The breaker is already on.", "the breaker")
	s.hour = 60 * 24
	equal(s.buy(dead), "", "the order")
	check(s.swap_problem(machine.id).contains("on its way"), s.swap_problem(machine.id))
	s.inventory.append(dead)
	equal(s.swap_part(machine.id), "", "the spare part")
	check(machine.is_on and machine.dead_part.is_empty(), "it works")
	equal(s.inventory.count(dead), 0, "the spare part is used")
	check(s.rent_per_hour() > 0.0, "it earns again")
	check(not s.swap_part(machine.id).is_empty(), "nothing is dead now")


func test_a_breaker_does_not_start_a_pc_with_a_dead_part() -> void:
	var s: GameState = _office(2)
	FaultRules._break_part(s, s.machines[0])
	s.find_site(Site.OFFICE).breaker_on = false
	PowerRules._turn_off(s, Site.OFFICE)
	equal(s.reset_breaker(Site.OFFICE), "", "reset")
	check(not s.machines[0].is_on and s.machines[1].is_on, "only the good PC")
	check(s.rent_problem(s.machines[0].id).contains("dead"), s.rent_problem(s.machines[0].id))


func test_the_workbench_takes_another_part_in_the_place_of_the_dead_one() -> void:
	var s: GameState = _office(1)
	var machine: Machine = s.machines[0]
	machine.dead_part = "psu"
	machine.is_on = false
	check(not s.rebuild_problem(machine.id, machine.build).is_empty(), "the dead part cannot stay")
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(Site.OFFICE):
		build.place(s.catalog.find("psu_big" if id == "psu" else id))
	s.inventory.append("psu_big")
	equal(s.rebuild(machine.id, build, "PC"), "", "the other part")
	check(machine.is_on and machine.dead_part.is_empty(), "it works")
	equal(s.inventory, [] as Array[String], "the dead part is waste")


func test_a_dead_part_brings_no_money_and_no_part() -> void:
	var s: GameState = _office(2)
	var full: float = s.machine_value(s.machines[0])
	for machine: Machine in s.machines:
		machine.dead_part = "gpu"
		machine.is_on = false
	near(full - s.machine_value(s.machines[0]), s.catalog.find("gpu").price * s.sell_share(), 0.001, "the value")
	equal(s.take_apart(s.machines[1].id), "", "take it apart")
	equal(s.inventory.count("gpu"), 0, "no dead card")
	equal(s.inventory.size(), TYPES.size() - 1, "all other parts")


func test_a_run_goes_on_without_the_dead_pc() -> void:
	var s: GameState = _office(2)
	equal(s.start_training(s.machines[0].id, "Team", 0.3, 10.0, [s.machines[1].id]), "", "a run")
	var run: TrainingRun = s.runs[0]
	FaultRules._break_part(s, s.machines[0])
	check(s.run_speed(run) > 0.0, "the other PC works")
	equal(run.machine_ids.size(), 2, "both stay in the run")
	FaultRules._break_part(s, s.machines[1])
	equal(s.run_speed(run), 0.0, "it waits")


# ---------------------------------------------------------------- the power cut

func test_a_cut_turns_the_office_off_and_on_again() -> void:
	var s: GameState = _office(3)
	_add(s, Site.GARAGE)
	var time: Vector2i = _go_to_cut(s)
	var office: Site = s.find_site(Site.OFFICE)
	check(office.is_cut(), "the cut")
	equal(_types().count("power_cut"), 1, "the event")
	check(s.machines.slice(0, 3).all(func(m: Machine) -> bool: return not m.is_on), "the office is off")
	check(s.machines[3].is_on, "the garage is on")
	for machine: Machine in s.machines:
		machine.dead_part = ""
	while s.hour < time.y:
		check(not s.machines[0].is_on, "off at %d" % s.hour)
		s.step_hour()
	check(not office.is_cut(), "the end")
	equal(_types().count("power_back"), 1, "the second event")
	check(s.machines.all(func(m: Machine) -> bool: return m.is_on), "all PCs are on")


func test_the_first_days_have_no_cut() -> void:
	var s: GameState = _office(1)
	var time: Vector2i = FaultBook.cut(s.rng.seed, 0)
	s.hour = time.x - 1
	s.find_site(Site.OFFICE).since = time.x - 24
	s.step_hour()
	check(not s.find_site(Site.OFFICE).is_cut(), "one day after the move")


func test_a_ups_holds_its_rack_until_it_is_empty() -> void:
	var s: GameState = _office(7)
	s.cash = 9000.0
	equal(s.buy_ups(1), "", "a UPS")
	near(s.cash, 9000.0 - Site.UPS_PRICE, 0.001, "its price")
	check(not s.buy_ups(1).is_empty(), "only one for each rack")
	check(not s.buy_ups(3).is_empty(), "no such rack")
	_go_to_cut(s)
	var office: Site = s.find_site(Site.OFFICE)
	check(s.machines[0].is_on, "the rack with the UPS")
	check(not s.machines[6].is_on, "the rack with no UPS")
	equal(s.machines.slice(0, 6).filter(func(m: Machine) -> bool: return not m.dead_part.is_empty()).size(), 0,
			"no damage with a UPS")
	office.cut_until = s.hour + 4
	office.rack(1).ups_wh = s.rack_watts(1) * 1.5
	s.step_hour()
	check(s.machines[0].is_on, "one more hour")
	s.step_hour()
	check(not s.machines[0].is_on, "the UPS is empty")
	equal(_types().count("ups_empty"), 1, "the event")
	s.step_hour()
	s.step_hour()
	equal(office.rack(1).ups_wh, Site.UPS_WH, "full again")
	check(s.machines[0].is_on, "on again")


func test_the_cooling_stands_still_in_a_cut() -> void:
	var office: Site = Site.office()
	office.racks[0].has_cooling = true
	check(office.cooling_watts(5000.0) > 0.0, "it works")
	office.cut_until = 5
	equal(office.cooling_watts(5000.0), 0.0, "it stands still")
	check(office.temperature_at(5000.0) > RoomPower.ROOM_C, "the room gets hot")


func test_a_cut_can_hurt_a_pc() -> void:
	var hurt: int = 0
	for id: int in 2000:
		hurt += int(FaultBook.is_hurt(7, id, 900))
	near(hurt / 2000.0, FaultBook.CUT_CHANCE, 0.02, "the chance")


# ---------------------------------------------------------------- the save

func test_the_faults_are_in_the_save() -> void:
	var s: GameState = _office(2)
	s.cash = 9000.0
	s.buy_ups(1)
	FaultRules._break_part(s, s.machines[0])
	var time: Vector2i = FaultBook.cut(s.rng.seed, FaultBook.CUT_DAYS * 24)
	while s.hour < time.x:
		s.step_hour()
	check(s.find_site(Site.OFFICE).is_cut(), "a save in a cut")
	var d: Dictionary = s.to_dict()
	var again: GameState = GameState.from_dict(d, s.catalog, s.item_catalog)
	for key: String in d:
		equal(again.to_dict()[key], d[key], key)
	for i: int in 24:
		s.step_hour()
		again.step_hour()
	equal(again.to_dict(), s.to_dict(), "the same hours after the load")


func test_a_wrong_dead_part_makes_a_bad_save() -> void:
	var s: GameState = _office(1)
	_add(s, Site.GARAGE)
	FaultRules._break_part(s, s.machines[0])
	var d: Dictionary = s.to_dict()
	d["machines"][0]["dead"] = "psu_big"
	equal(GameState.from_dict(d, s.catalog, s.item_catalog), null, "a part that is not in the PC")
	d = s.to_dict()
	d["machines"][0]["is_on"] = true
	equal(GameState.from_dict(d, s.catalog, s.item_catalog), null, "a dead PC that is on")
	d = s.to_dict()
	d["machines"][1]["dead"] = "psu"
	equal(GameState.from_dict(d, s.catalog, s.item_catalog), null, "a fault in the garage")
	d = s.to_dict()
	d["sites"][0]["racks"][0]["ups_wh"] = 10.0
	equal(GameState.from_dict(d, s.catalog, s.item_catalog), null, "energy with no UPS")


# ---------------------------------------------------------------- helpers

func _types() -> Array:
	return _events.map(func(event: Dictionary) -> String: return event["type"])


## Goes to the first hour of the second power cut. The first one can be in the quiet days.
func _go_to_cut(s: GameState) -> Vector2i:
	var time: Vector2i = FaultBook.cut(s.rng.seed, FaultBook.CUT_DAYS * 24)
	s.hour = time.x - 1
	s.step_hour()
	return time


## An office with `count` PCs, in as many racks as they need.
func _office(count: int) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in TYPES:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	parts.add(TestParts.make("psu", {"id": "psu_big", "capacity_w": 3000}))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new())
	s.cash = 100000.0
	s.open_office()
	for i: int in ceili(count / float(Site.RACK_PLACES)) - 1:
		s.find_site(Site.OFFICE).racks.append(Site.Rack.new())
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	for i: int in count:
		_add(s, Site.OFFICE)
	return s


func _add(s: GameState, site_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for type: String in TestParts.ids(site_id):
		s.inventory.append(type)
		build.place(s.catalog.find(type))
	equal(s.assemble(build, "PC"), "", "a PC in the %s" % site_id)
