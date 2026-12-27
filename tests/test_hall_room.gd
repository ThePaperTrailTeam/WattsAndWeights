extends TestCase
## Tests of the hall as a room of the stage: what it shows of the state of the game, and its power.


func _state(servers: int, racks: int = 1) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1)
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]:
		s.catalog.add(TestParts.make(type))
	s.catalog.add(TestParts.rack_case())
	s.open_office()
	s.open_hall()
	for index: int in racks - 1:
		s.find_site(Site.HALL).racks.append(Site.Rack.new())
	for index: int in servers:
		_add(s, Site.HALL)
	return s


func _add(s: GameState, site_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "S %d" % (s.machines.size() + 1), site_id), "", "a server")


func test_the_room_shows_the_racks_of_the_hall() -> void:
	var s: GameState = _state(5, 2)
	_add(s, Site.OFFICE)
	var site: Site = s.find_site(Site.HALL)
	site.switch_gb = 10
	site.racks[1].has_cooling = true
	site.racks[1].has_ups = true
	site.racks[1].ups_wh = Site.UPS_WH / 2.0
	site.racks[0].breaker_on = false
	var shown: HallWorld.State = HallRoom.state_of(s)
	equal(shown.racks.map(func(rack: HallWorld.RackState) -> int:
		return rack.servers.filter(func(one: HallWorld.Server) -> bool: return one != null).size()), [4, 1], "the servers of the hall only")
	equal([shown.racks[0].servers[0].id, shown.racks[0].servers[0].name], [s.machines[0].id, "S 1"], "the first one is at the lowest place")
	equal([shown.racks[0].breaker_on, shown.racks[1].breaker_on], [false, true], "the breaker of each rack")
	equal([shown.racks[0].has_cooling, shown.racks[1].has_cooling], [false, true], "the cooling")
	equal([shown.racks[1].has_ups, shown.racks[1].ups_charge], [true, 0.5], "the battery")
	equal(shown.racks[0].switch_level, 1, "the switch")


func test_the_first_day_ends_with_the_first_server() -> void:
	check(HallRoom.state_of(_state(0)).is_first_day, "the first day")
	check(not HallRoom.state_of(_state(1)).is_first_day, "a server is there")


func test_a_game_with_no_hall_shows_an_empty_room() -> void:
	equal(HallRoom.state_of(GameState.create(Catalog.new(), 1)).racks.size(), 0, "no rack")


func test_a_server_shows_its_job() -> void:
	var s: GameState = _state(6, 2)
	var jobs: Array[Machine.Job] = [Machine.Job.SERVE, Machine.Job.TRAIN, Machine.Job.RENT, Machine.Job.IDLE, Machine.Job.SERVE, Machine.Job.SERVE]
	for index: int in 6:
		s.machines[index].job = jobs[index]
	s.machines[4].is_on = false
	s.machines[5].is_on = false
	s.machines[5].dead_part = "gpu"
	equal(s.machines.map(HallRoom.show_of), [HallWorld.Show.SERVE, HallWorld.Show.TRAIN, HallWorld.Show.RENT, HallWorld.Show.IDLE,
			HallWorld.Show.OFF, HallWorld.Show.BAD], "the jobs, off, and dead")


func test_the_power_of_the_room_is_the_power_of_the_hall() -> void:
	var s: GameState = _state(1)
	var room: HallRoom = HallRoom.new()
	room.bind(s)
	s.find_site(Site.OFFICE).breaker_on = false
	check(room.has_power(), "the breaker of the office does nothing here")
	s.find_site(Site.HALL).cut_until = s.hour + 3
	check(not room.has_power() and HallRoom.state_of(s).is_power_cut, "a cut")
	s.find_site(Site.HALL).cut_until = 0
	s.find_site(Site.HALL).breaker_on = false
	check(not room.has_power(), "the main breaker")
	room.free()


func test_only_a_change_of_the_hall_needs_new_pictures() -> void:
	var s: GameState = _state(1)
	var room: HallRoom = HallRoom.new()
	room.bind(s)
	var before: int = room.still().requests
	s.hour += 1
	s.cash += 50.0
	_add(s, Site.OFFICE)
	room.refresh()
	equal(room.still().requests, before, "money, time, and the office change no shape")
	s.machines[0].job = Machine.Job.RENT
	room.refresh()
	equal(room.still().requests, before + 1, "a new job does")
	room.free()
