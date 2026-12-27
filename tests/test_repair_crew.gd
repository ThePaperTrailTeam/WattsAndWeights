extends TestCase
## Tests of the repairs in the office and in the hall: the hours of each person, and the spare parts.

const NIGHT_HOUR: int = 200 * 24 + 1


func test_the_hall_waits_for_the_morning() -> void:
	var s: GameState = _state(Site.HALL, 1)
	s.hire(Staff.TECHNICIAN)
	_kill(s, 0)
	_steps(s, 6)
	equal([s.hour % 24, s.person(Staff.TECHNICIAN).machine_id], [7, 0], "nobody starts before the morning")
	_steps(s, Staff.REPAIR_HOURS)
	equal([s.hour % 24, s.machines[0].dead_part], [11, ""], "the first repair of the day")


func test_the_office_waits_for_nobody() -> void:
	var s: GameState = _state(Site.OFFICE, 1)
	s.hire(Staff.TECHNICIAN)
	_kill(s, 0)
	_steps(s, Staff.REPAIR_HOURS)
	equal([s.hour % 24, s.machines[0].dead_part], [5, ""], "a repair in the night")


func test_a_repair_goes_on_after_the_last_bus() -> void:
	var s: GameState = _state(Site.HALL, 2)
	s.hire(Staff.TECHNICIAN)
	s.hour += 17
	_kill(s, 0)
	_kill(s, 1)
	_steps(s, Staff.REPAIR_HOURS)
	equal([s.hour % 24, s.machines[0].dead_part], [22, ""], "the PC that started at 19:00")
	_steps(s, 3)
	equal(s.person(Staff.TECHNICIAN).machine_id, 0, "the second one waits")


func test_nobody_orders_a_part_that_nobody_sees() -> void:
	var s: GameState = _state(Site.HALL, 1)
	s.hire(Staff.TECHNICIAN)
	_kill(s, 0, false)
	var id: String = s.machines[0].dead_part
	_steps(s, 6)
	equal(s.ordered_count(id), 0, "not in the night")
	_steps(s, 1)
	equal(s.ordered_count(id), 1, "in the morning, for the next day")
	_steps(s, 23)
	check(not s.machines[0].dead_part.is_empty(), "the part is not here")
	_steps(s, Staff.REPAIR_HOURS)
	equal(s.machines[0].dead_part, "", "the next day")


func test_the_night_job_needs_a_hall() -> void:
	var s: GameState = GameState.create(Catalog.new(), 1)
	s.cash = 100000.0
	check(not s.hire(Staff.NIGHT).is_empty(), "not in the garage")
	s.open_office()
	check(not s.hire(Staff.NIGHT).is_empty(), "not in the office")
	s.open_hall()
	equal(s.hire(Staff.NIGHT), "", "in the hall")
	check(not s.hire(Staff.NIGHT).is_empty(), "one person")
	near(s.wages_per_hour() * 24.0, Staff.WAGES[Staff.NIGHT], 1e-9, "the wage")


func test_the_night_technician_starts_at_once() -> void:
	var s: GameState = _state(Site.HALL, 1)
	s.hire(Staff.TECHNICIAN)
	s.hire(Staff.NIGHT)
	_kill(s, 0)
	_steps(s, Staff.REPAIR_HOURS)
	equal([s.hour % 24, s.machines[0].dead_part], [5, ""], "a repair in the night")


func test_the_night_technician_orders_a_part_for_the_same_morning() -> void:
	var s: GameState = _state(Site.HALL, 1)
	s.hire(Staff.TECHNICIAN)
	s.hire(Staff.NIGHT)
	_kill(s, 0, false)
	_steps(s, 7 + Staff.REPAIR_HOURS - 1)
	equal([s.hour % 24, s.machines[0].dead_part], [11, ""], "the technician of the day puts it in")


func test_the_night_technician_works_only_in_the_hall_at_night() -> void:
	var s: GameState = _state(Site.OFFICE, 1)
	s.hire(Staff.NIGHT)
	_kill(s, 0)
	_steps(s, 30)
	check(not s.machines[0].dead_part.is_empty(), "not in the office")
	s = _state(Site.HALL, 1)
	s.hire(Staff.NIGHT)
	s.hour += 8
	_kill(s, 0)
	_steps(s, 10)
	equal([s.hour % 24, s.person(Staff.NIGHT).machine_id], [19, 0], "not in the day")
	_steps(s, Staff.REPAIR_HOURS)
	equal([s.hour % 24, s.machines[0].dead_part], [23, ""], "in the night")


## At 08:00 the technician of the day comes, and the other one still has the only spare part in the hand.
func test_two_technicians_and_one_spare_part() -> void:
	var s: GameState = _state(Site.HALL, 2)
	s.hire(Staff.TECHNICIAN)
	s.hire(Staff.NIGHT)
	s.cash = -1000.0
	s.hour += 4
	_kill(s, 0)
	_kill(s, 1, false)
	_steps(s, 3)
	equal(s.hour % 24, 8, "the morning")
	equal([s.person(Staff.NIGHT).machine_id, s.person(Staff.TECHNICIAN).machine_id], [s.machines[0].id, 0], "one works")
	_steps(s, 10)
	equal([s.machines[0].dead_part.is_empty(), s.machines[1].dead_part.is_empty()], [true, false], "one PC works")
	check(s.inventory.is_empty(), "the part is used one time")


func test_two_technicians_with_two_parts_do_not_take_the_same_pc() -> void:
	var s: GameState = _state(Site.HALL, 2)
	s.hire(Staff.TECHNICIAN)
	s.hire(Staff.NIGHT)
	s.hour += 4
	_kill(s, 0)
	_kill(s, 1)
	_steps(s, 3)
	equal([s.person(Staff.NIGHT).machine_id, s.person(Staff.TECHNICIAN).machine_id],
			[s.machines[0].id, s.machines[1].id], "each one has a PC")
	_steps(s, Staff.REPAIR_HOURS)
	check(s.inventory.is_empty() and s.machines.all(func(m: Machine) -> bool: return m.dead_part.is_empty()), "both work")


func test_a_person_who_goes_at_night_leaves_the_pc_and_the_part() -> void:
	var s: GameState = _state(Site.HALL, 1)
	s.hire(Staff.TECHNICIAN)
	s.hire(Staff.NIGHT)
	_kill(s, 0)
	_steps(s, 2)
	var key: String = s.person(Staff.NIGHT).key
	var before: float = s.cash
	equal(s.let_go(Staff.NIGHT), "", "in the middle of a repair")
	near(before - s.cash, Staff.WAGES[Staff.NIGHT] * Staff.NOTICE_DAYS, 1e-6, "the last wages")
	check(s.applicant(Staff.NIGHT) != key, "somebody else wants the job")
	equal(s.inventory.count(s.machines[0].dead_part), 1, "the part is still there")
	_steps(s, 4)
	check(not s.machines[0].dead_part.is_empty(), "nobody is there")
	_steps(s, Staff.REPAIR_HOURS)
	equal([s.hour % 24, s.machines[0].dead_part], [11, ""], "the morning begins the work again")


func test_a_save_keeps_a_repair_in_the_night() -> void:
	var s: GameState = _state(Site.HALL, 1)
	s.hire(Staff.NIGHT)
	_kill(s, 0)
	_steps(s, 2)
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog)
	check(again != null, "it loads")
	if again == null:
		return
	equal(again.to_dict()["staff"], s.to_dict()["staff"], "the person")
	_steps(again, 2)
	equal(again.machines[0].dead_part, "", "the work goes on")
	var bad: Dictionary = GameState.create(s.catalog, 1).to_dict()
	bad["staff"] = s.to_dict()["staff"]
	equal(GameState.from_dict(bad, s.catalog), null, "no night job without a hall")


# --------------------------------------------------------------------------------- helpers

## A company with this number of PCs in one place, at 01:00. No fault comes from `FaultBook`, because
## the PCs have no power.
func _state(site_id: String, count: int) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	for type: String in PcBuild.SLOTS:
		s.catalog.add(TestParts.make(type, {"capacity_w": 900} if type == "psu" else {}))
	s.catalog.add(TestParts.rack_case())
	s.cash = 100000.0
	s.hour = NIGHT_HOUR
	equal([s.open_office(), s.open_hall()], ["", ""], "the rooms")
	for index: int in count:
		var build: PcBuild = PcBuild.new()
		for id: String in TestParts.ids(site_id):
			build.place(s.catalog.find(id))
			s.inventory.append(id)
		equal(s.assemble(build, "PC %d" % index, site_id), "", "a PC")
		s.machines[-1].is_on = false
	return s


## Kills the power supply of a PC, with a spare part or without one.
func _kill(s: GameState, index: int, has_spare: bool = true) -> void:
	var id: String = s.machines[index].build.parts_in("psu")[0].id
	s.machines[index].dead_part = id
	s.machines[index].is_on = false
	if has_spare:
		s.inventory.append(id)


func _steps(s: GameState, hours: int) -> void:
	for index: int in hours:
		s.step_hour()
