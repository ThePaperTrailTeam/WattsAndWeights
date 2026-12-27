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


func test_the_room_shows_the_generator_and_the_water() -> void:
	var s: GameState = _state(1)
	var shown: HallWorld.State = HallRoom.state_of(s)
	equal([shown.has_generator, shown.generator_runs, shown.has_water, shown.is_leaking], [false, false, false, false], "nothing at the start")
	var power: HallPower = s.hall_power()
	power.has_generator = true
	power.is_running = true
	power.has_water = true
	power.leak_until = s.hour + 3
	shown = HallRoom.state_of(s)
	equal([shown.has_generator, shown.generator_runs, shown.has_water, shown.is_leaking], [true, true, true, true], "all of them")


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


func test_a_new_server_is_dark_until_the_stage_lights_it() -> void:
	var s: GameState = _state(2)
	var shown: HallWorld.RackState = HallRoom.state_of(s, [s.machines[1].id]).racks[0]
	equal([shown.servers[0].show, shown.servers[1].show], [HallWorld.Show.IDLE, HallWorld.Show.OFF], "only the new one is dark")
	shown = HallRoom.state_of(s, [], [s.machines[1].id]).racks[0]
	equal([shown.servers[0].show, shown.servers[1].show], [HallWorld.Show.IDLE, HallWorld.Show.START], "it starts")
	s.machines[1].job = Machine.Job.RENT
	equal(HallRoom.state_of(s, [], [s.machines[1].id]).racks[0].servers[1].show, HallWorld.Show.RENT, "a job is more important")


func test_the_new_servers_get_their_light_in_steps_while_the_player_looks() -> void:
	var s: GameState = _state(12, 3)
	var stage: WorldStage = WorldStage.new()
	stage.bind(s)
	var steps: Array[int] = [0]
	stage.servers_lit.connect(func() -> void: steps[0] += 1)
	var ids: Array[int] = []
	for machine: Machine in s.machines:
		ids.append(machine.id)
	stage.add_servers(ids)
	for place: String in ["garage", "control"]:
		stage.go_to(place, true)
		stage.advance(1.0)
		equal(stage.dark_servers(), 12, "all wait while the player is at: " + place)
	stage.go_to("hall_3", true)
	equal(stage.hall.dark.size(), 12, "the room knows them")
	stage.advance(1.0)
	equal([stage.dark_servers(), steps[0]], [10, 1], "one step")
	equal(stage.hall.starting.size(), 2, "they start")
	check(not stage.hall.dark.has(s.machines[8].id) and not stage.hall.dark.has(s.machines[9].id), "the rack that shows is first")
	for step: int in 20:
		stage.advance(0.3)
	equal([stage.dark_servers(), steps[0]], [0, 6], "all have light")
	equal(stage.hall.starting.size(), 0, "and then their normal light")
	stage.add_servers(ids)
	stage.use_settings(false, true)
	stage.advance(0.01)
	equal(stage.dark_servers(), 0, "with less motion, all at once")
	stage.add_servers(ids)
	stage.bind(s)
	equal(stage.dark_servers(), 0, "a loaded game has no new server")
	stage.free()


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


func test_the_load_of_the_api_has_a_few_steps() -> void:
	var s: GameState = _state(1)
	equal(HallRoom.load_step(s, 2), 2, "with no API, the load is the same all day")
	s.api.is_open = true
	var steps: Array[int] = []
	for hour: int in 24:
		steps.append(HallRoom.load_step(s, hour))
	equal([steps[2], steps[ShiftPlan.night_end()], steps[ApiDesk.NOON], steps[20]], [0, 1, 2, 1], "the night, the morning, the peak, and the evening")
	var changes: int = 0
	for hour: int in 24:
		changes += int(steps[hour] != steps[hour - 1])
	equal(changes, 4, "each change needs new pictures")


## Fast, the light of the room moves in slow steps, and the servers must go with it.
func test_a_shift_shows_the_job_of_the_light() -> void:
	var s: GameState = _state(2)
	s.cash = 1000000.0
	s.hour = 24 * 40 + 12
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Kevin"
	model.params_b = 0.1
	model.tokens_b = 1.0
	model.quality = 50.0
	s.models.append(model)
	s.live_model_id = model.id
	equal(s.start_shift(1) + s.start_night_training(1, "Owl", 0.1, 5.0), "", "the shift")
	s.machines[1].dead_part = "gpu"
	var shows: Callable = func(hour: int) -> Array:
		return HallRoom.state_of(s, [], [], hour).racks[0].servers.slice(0, 2).map(func(one: HallWorld.Server) -> HallWorld.Show: return one.show)
	equal(shows.call(-1), [HallWorld.Show.SERVE, HallWorld.Show.BAD], "now")
	equal(shows.call(2), [HallWorld.Show.TRAIN, HallWorld.Show.BAD], "the light of the night")
	while not ShiftPlan.is_night(s.hour):
		s.step_hour()
	equal(shows.call(-1), [HallWorld.Show.TRAIN, HallWorld.Show.BAD], "the night of the game")
	equal(shows.call(12), [HallWorld.Show.SERVE, HallWorld.Show.BAD], "the light of the day")


func test_the_pictures_follow_the_light_and_not_each_hour() -> void:
	var s: GameState = _state(1)
	s.machines[0].job = Machine.Job.SERVE
	s.api.is_open = true
	s.hour = 24 * 40 + 14
	var room: HallRoom = HallRoom.new()
	room.bind(s)
	room.set_clock_speed(100.0)
	var before: int = room.still().requests
	for hour: int in 48:
		s.hour += 1
		room.refresh()
		room.advance(0.01)
	check(room.still().requests <= before + 1, "two fast days in half a second: %d" % (room.still().requests - before))
	room.set_clock_speed(1.0)
	s.hour = 24 * 50 + 23
	room.refresh()
	room.advance(0.01)
	check(room.world().key().ends_with("load 0"), room.world().key())
	room.free()
