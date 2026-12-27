extends TestCase
## Tests of the people in the office: the desks, the wages, the technician, and the save.

var _events: Array[Dictionary] = []


## An office with PCs that rent out their cards.
func _office(count: int) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	for type: String in PcBuild.SLOTS:
		s.catalog.add(TestParts.make(type, {"capacity_w": 900} if type == "psu" else {}))
	s.catalog.add(TestParts.rack_case())
	s.cash = 5000.0
	s.hour = 24 * 200
	equal(s.open_office(), "", "the office")
	for index: int in count:
		var build: PcBuild = PcBuild.new()
		for id: String in TestParts.ids(Site.OFFICE):
			build.place(s.catalog.find(id))
			s.inventory.append(id)
		equal(s.assemble(build, "PC %d" % index), "", "a PC")
		equal(s.rent_out(s.machines[-1].id), "", "it earns money")
	_events.clear()
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


func _count(type: String) -> int:
	return _events.filter(func(event: Dictionary) -> bool: return event["type"] == type).size()


## Kills one part of a PC, with a spare part or without one.
func _kill(s: GameState, machine: Machine, has_spare: bool = true) -> void:
	FaultRules._break_part(s, machine)
	check(not machine.dead_part.is_empty(), "a part is dead")
	if has_spare:
		s.inventory.append(machine.dead_part)


func _steps(s: GameState, hours: int) -> void:
	for index: int in hours:
		s.step_hour()


func test_only_the_office_has_desks() -> void:
	var s: GameState = GameState.create(Catalog.new(), 1)
	check(not s.hire(Staff.TECHNICIAN).is_empty(), "the garage has no desk")
	s.open_office()
	check(not s.hire("boss").is_empty(), "no such job")
	equal(Goals.progress("first_hire", s), Vector2(0, 1), "nobody works here")
	equal(s.hire(Staff.TECHNICIAN), "", "the technician")
	equal(Goals.progress("first_hire", s), Vector2(1, 1), "the goal")
	check(not s.hire(Staff.TECHNICIAN).is_empty(), "one desk for each job")
	equal(s.hire(Staff.SALES), "", "the salesperson")
	near(s.wages_per_hour() * 24.0, Staff.WAGES[Staff.TECHNICIAN] + Staff.WAGES[Staff.SALES], 1e-9, "the wages")


func test_the_wages_are_a_cost_of_each_day() -> void:
	var s: GameState = _office(0)
	var other: GameState = _office(0)
	s.hire(Staff.TECHNICIAN)
	near(other.net_per_hour() - s.net_per_hour(), s.wages_per_hour(), 1e-9, "the profit of now")
	_steps(s, 24)
	_steps(other, 24)
	near(other.cash - s.cash, Staff.WAGES[Staff.TECHNICIAN], 1e-6, "the cash")
	near(s.ledger.day_total(200, "wages"), -Staff.WAGES[Staff.TECHNICIAN], 1e-6, "the ledger")
	near(other.daily_profit() - s.daily_profit(), Staff.WAGES[Staff.TECHNICIAN] / 7.0, 1e-6, "the mean profit")


func test_a_person_who_must_go_gets_the_last_wages() -> void:
	var s: GameState = _office(0)
	check(not s.let_go(Staff.SALES).is_empty(), "nobody is there")
	s.hire(Staff.SALES)
	var first: String = s.person(Staff.SALES).key
	s.cash = 10.0
	equal(s.let_go(Staff.SALES), "", "also with little cash")
	near(s.cash, 10.0 - Staff.WAGES[Staff.SALES] * Staff.NOTICE_DAYS, 1e-9, "the last wages")
	equal(s.staff.size(), 0, "the desk is free")
	check(s.applicant(Staff.SALES) != first, "the next person is another one")


func test_the_technician_changes_a_dead_part_in_4_hours() -> void:
	var s: GameState = _office(1)
	s.hire(Staff.TECHNICIAN)
	var machine: Machine = s.machines[0]
	_kill(s, machine)
	_steps(s, Staff.REPAIR_HOURS - 1)
	check(not machine.is_on, "it is not ready")
	equal(s.person(Staff.TECHNICIAN).machine_id, machine.id, "the PC in work")
	_steps(s, 1)
	check(machine.is_on and machine.dead_part.is_empty(), "it works")
	equal(machine.job, Machine.Job.RENT, "it goes on with its job")
	equal(s.person(Staff.TECHNICIAN).machine_id, 0, "no work is left")
	equal(_count("pc_fixed"), 1, "one event")
	check(s.inventory.is_empty(), "the spare part is used")


func test_a_pc_with_no_spare_waits_and_the_other_one_comes_first() -> void:
	var s: GameState = _office(2)
	s.hire(Staff.TECHNICIAN)
	# With no money, the technician cannot order the part.
	s.cash = -1000.0
	_kill(s, s.machines[0], false)
	_kill(s, s.machines[1])
	if s.machines[0].dead_part == s.machines[1].dead_part:
		# One spare part goes to the first PC.
		_steps(s, Staff.REPAIR_HOURS)
		equal([s.machines[0].dead_part.is_empty(), s.machines[1].dead_part.is_empty()], [true, false], "the first one")
		return
	_steps(s, Staff.REPAIR_HOURS)
	equal([s.machines[0].dead_part.is_empty(), s.machines[1].dead_part.is_empty()], [false, true], "the one with a spare")
	_steps(s, Staff.REPAIR_HOURS)
	check(not s.machines[0].dead_part.is_empty(), "it still waits")
	s.inventory.append(s.machines[0].dead_part)
	_steps(s, Staff.REPAIR_HOURS)
	check(s.machines[0].dead_part.is_empty(), "the part came")


func test_the_technician_orders_a_missing_part_once() -> void:
	var s: GameState = _office(1)
	_kill(s, s.machines[0], false)
	var id: String = s.machines[0].dead_part
	_steps(s, 1)
	equal(s.ordered_count(id), 0, "nobody orders it")
	s.hire(Staff.TECHNICIAN)
	var before: float = s.ledger.day_total(200, "parts")
	_steps(s, 3)
	equal(s.ordered_count(id), 1, "one order")
	near(before - s.ledger.day_total(200, "parts"), s.catalog.find(id).price, 1e-6, "the price")
	_steps(s, 24 + Staff.REPAIR_HOURS)
	check(s.machines[0].dead_part.is_empty(), "the PC works")
	equal([s.ordered_count(id), s.inventory.count(id)], [0, 0], "nothing is left")


func test_the_player_can_be_faster_than_the_technician() -> void:
	var s: GameState = _office(1)
	s.hire(Staff.TECHNICIAN)
	_kill(s, s.machines[0])
	_steps(s, 2)
	equal(s.swap_part(s.machines[0].id), "", "the player does it")
	_steps(s, 1)
	var person: Staff.Person = s.person(Staff.TECHNICIAN)
	equal([person.machine_id, person.work_hours], [0, 0], "the work ends")
	equal(_count("pc_fixed"), 0, "no event")


func test_with_no_technician_a_dead_part_stays() -> void:
	var s: GameState = _office(1)
	s.hire(Staff.SALES)
	_kill(s, s.machines[0])
	_steps(s, Staff.REPAIR_HOURS * 2)
	check(not s.machines[0].dead_part.is_empty(), "nobody changes it")


func test_a_salesperson_brings_an_offer_each_20_days() -> void:
	var s: GameState = _office(0)
	_steps(s, 24 * 5)
	equal(_count("contract_offer"), 1, "the first offer")
	var late: int = s.to_dict()["next_offer"]
	s.hire(Staff.SALES)
	var soon: int = s.to_dict()["next_offer"]
	check(soon < late and soon <= s.hour + 24 * 24, "the next one comes sooner")
	_steps(s, 24 * 200)
	check(_count("contract_offer") >= 9 and _count("contract_offer") <= 13, "one in 20 days: %d" % _count("contract_offer"))
	var other: GameState = _office(0)
	_steps(other, 24 * 205)
	check(_count("contract_offer") <= 6, "one in 45 days with nobody: %d" % _count("contract_offer"))


func test_a_new_salesperson_never_moves_an_offer_to_a_later_day() -> void:
	var s: GameState = _office(0)
	s.hire(Staff.SALES)
	_steps(s, 24 * 5)
	equal(_count("contract_offer"), 1, "the first offer comes as before")
	_steps(s, 24 * 10)
	var due: int = s.to_dict()["next_offer"]
	s.let_go(Staff.SALES)
	s.hire(Staff.SALES)
	check(int(s.to_dict()["next_offer"]) <= due, "not later")


func test_a_save_keeps_the_people_and_their_work() -> void:
	var s: GameState = _office(1)
	s.hire(Staff.SALES)
	s.let_go(Staff.SALES)
	s.hire(Staff.TECHNICIAN)
	_kill(s, s.machines[0])
	_steps(s, 2)
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog)
	check(again != null, "it loads")
	if again == null:
		return
	equal(again.to_dict()["staff"], s.to_dict()["staff"], "the people")
	equal(again.applicant(Staff.SALES), s.applicant(Staff.SALES), "the next person")
	_steps(again, 2)
	check(again.machines[0].dead_part.is_empty(), "the work goes on")
	for bad: Array in [["job", "boss"], ["key", "nobody"], ["since", s.hour + 1], ["work_hours", 99], ["machine", -1]]:
		var d: Dictionary = s.to_dict()
		d["staff"][0][bad[0]] = bad[1]
		equal(GameState.from_dict(d, s.catalog), null, "a bad %s" % bad[0])
	var two: Dictionary = s.to_dict()
	two["staff"].append(two["staff"][0])
	equal(GameState.from_dict(two, s.catalog), null, "two people at one desk")
