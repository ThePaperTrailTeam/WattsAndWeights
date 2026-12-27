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
