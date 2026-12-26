extends TestCase
## Tests of the office as a room of the stage: what it shows of the state of the game, and its light.


func _state(pcs: int, racks: int = 1) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1)
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]:
		s.catalog.add(TestParts.make(type))
	s.catalog.add(TestParts.rack_case())
	s.open_office()
	for index: int in racks - 1:
		s.find_site(Site.OFFICE).racks.append(Site.Rack.new())
	for index: int in pcs:
		_add(s, Site.OFFICE)
	return s


func _add(s: GameState, site_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "PC %d" % (s.machines.size() + 1)), "", "a PC")


func test_the_room_shows_the_racks_of_the_game() -> void:
	var s: GameState = _state(7, 2)
	_add(s, Site.GARAGE)
	var site: Site = s.find_site(Site.OFFICE)
	site.switch_gb = 10
	site.racks[1].has_cooling = true
	site.racks[1].has_ups = true
	site.racks[1].ups_wh = Site.UPS_WH / 2.0
	site.racks[0].breaker_on = false
	var shown: OfficeWorld.State = OfficeRoom.state_of(s)
	equal(shown.racks.size(), 2, "the racks")
	equal(shown.racks.map(func(rack: OfficeWorld.RackState) -> int:
		return rack.pcs.filter(func(pc: OfficeWorld.RackPc) -> bool: return pc != null).size()), [6, 1], "the PCs of the office only")
	equal([shown.racks[0].pcs[0].id, shown.racks[0].pcs[0].name], [s.machines[0].id, "PC 1"], "the first PC is at the lowest place")
	equal([shown.racks[0].breaker_on, shown.racks[1].breaker_on], [false, true], "the breaker of each rack")
	equal([shown.racks[0].has_cooling, shown.racks[1].has_cooling], [false, true], "the cooling")
	equal([shown.racks[1].has_ups, shown.racks[1].ups_charge], [true, 0.5], "the battery")
	equal(shown.racks[0].switch_level, 1, "the switch")


func test_the_boxes_and_the_chair_go_when_the_company_grows() -> void:
	var first: OfficeWorld.State = OfficeRoom.state_of(_state(0))
	equal([first.is_first_day, first.has_dentist_chair], [true, true], "the first day")
	var later: OfficeWorld.State = OfficeRoom.state_of(_state(1, 2))
	equal([later.is_first_day, later.has_dentist_chair], [false, false], "a PC is there, and the second rack took the place of the chair")


func test_a_desk_waits_for_a_person() -> void:
	var s: GameState = _state(0)
	const NONE: OfficeWorld.Desk = OfficeWorld.Desk.NONE
	const FREE: OfficeWorld.Desk = OfficeWorld.Desk.FREE
	const USED: OfficeWorld.Desk = OfficeWorld.Desk.USED
	equal(OfficeRoom.state_of(s).desks, [NONE, NONE] as Array[OfficeWorld.Desk], "the first day")
	s.hire(Staff.SALES)
	equal(OfficeRoom.state_of(s).desks, [NONE, USED] as Array[OfficeWorld.Desk], "a person before the first PC")
	equal(OfficeRoom.state_of(_state(1)).desks, [FREE, FREE] as Array[OfficeWorld.Desk], "two free desks")


func test_the_light_of_a_pc_tells_its_state() -> void:
	var s: GameState = _state(3)
	s.machines[0].dead_part = "gpu"
	s.machines[0].is_on = false
	s.machines[1].is_on = false
	equal(s.machines.map(OfficeRoom.light_of), [RackModel.Light.BAD, RackModel.Light.OFF, RackModel.Light.GOOD], "dead, off, and good")


func test_the_power_of_the_room_is_the_power_of_the_office() -> void:
	var s: GameState = _state(1)
	var room: OfficeRoom = OfficeRoom.new()
	room.bind(s)
	s.breaker_on = false
	check(room.has_power(), "the breaker of the garage does nothing here")
	s.find_site(Site.OFFICE).cut_until = s.hour + 3
	check(not room.has_power() and OfficeRoom.state_of(s).is_power_cut, "a cut")
	s.find_site(Site.OFFICE).cut_until = 0
	s.find_site(Site.OFFICE).breaker_on = false
	check(not room.has_power(), "the main breaker")
	room.free()


func test_only_a_change_of_the_racks_needs_new_pictures() -> void:
	var s: GameState = _state(1)
	var room: OfficeRoom = OfficeRoom.new()
	room.bind(s)
	var before: int = room.still().requests
	s.hour += 1
	s.cash += 50.0
	room.refresh()
	equal(room.still().requests, before, "money and time change no shape")
	_add(s, Site.OFFICE)
	room.refresh()
	equal(room.still().requests, before + 1, "a new PC does")
	room.free()


func test_the_light_follows_the_hour() -> void:
	var s: GameState = _state(0)
	s.hour = 36
	var room: OfficeRoom = OfficeRoom.new()
	room.bind(s)
	equal(room.light_hour(), 12, "noon")
	s.hour = 47
	room.advance(0.1)
	equal(room.light_hour(), 23, "one hour before midnight")
	room.free()


func test_the_letter_shows_only_on_a_monitor_with_power() -> void:
	var s: GameState = _state(0)
	var room: OfficeRoom = OfficeRoom.new()
	room.bind(s)
	check(not room.shows_letter(), "no message")
	room.is_waiting = true
	check(room.shows_letter(), "a message waits")
	room.has_system = true
	check(not room.shows_letter(), "the system itself shows it")
	room.has_system = false
	s.find_site(Site.OFFICE).breaker_on = false
	check(not room.shows_letter(), "no power")
	room.free()
