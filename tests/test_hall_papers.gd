extends TestCase
## Tests of the words and the papers for a server of the hall. Each number must come from the hall, and not
## from the garage or the office.


## An office and a hall with this many PCs in the hall. The first machine is a PC of the garage.
func _state(count: int, gbit: int = 1) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1)
	for type: String in PcBuild.SLOTS:
		var more: Dictionary = {
			"gpu": {"vram_gb": 24, "tflops": 10.0, "efficiency": 1.0, "watts": 300}, "cpu": {"cores": 16},
			"memory": {"size_gb": 64}, "storage": {"size_gb": 4000}, "psu": {"capacity_w": 1500}}
		s.catalog.add(TestParts.make(type, more.get(type, {})))
	s.catalog.add(TestParts.rack_case())
	s.catalog.add(TestParts.server_case())
	s.cash = 1000.0
	s.open_office()
	s.open_hall()
	s.find_site(Site.HALL).switch_gb = gbit
	_add(s, "Garage PC", Site.GARAGE)
	for index: int in count:
		_add(s, "Server %d" % (index + 1), Site.HALL)
	return s


func _add(s: GameState, name: String, site_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		if id == "case_rack" and site_id == Site.HALL:
			id = "case_server"
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, name, site_id), "", name)


func test_the_path_and_the_words_of_a_server() -> void:
	var s: GameState = _state(1)
	var hall: Site = s.find_site(Site.HALL)
	var server: Machine = s.machines[1]
	equal(PowerWords.path(server), "hall/%d" % server.id, "the place of a server")
	equal(PowerWords.path(s.machines[0]), "rack/%d" % s.machines[0].id, "the place of a PC of the garage")
	equal([PowerWords.go_to(Site.HALL), PowerWords.go_to(Site.OFFICE)], ["Go to the hall", "Go to the office"], "the way")
	hall.breaker_on = false
	equal(PowerWords.long(s, server), "The main breaker of the hall is off.", "the main breaker")
	equal(PowerWords.of_place(s, Site.HALL), "The main breaker of the hall is off.", "the lamps")


func test_the_alerts_of_the_hall_lead_to_the_hall() -> void:
	var s: GameState = _state(2)
	var hall: Site = s.find_site(Site.HALL)
	var first: Callable = func() -> Array:
		var alert: Alerts.Alert = Alerts.list(s)[0]
		return [alert.kind, alert.path, alert.is_red]
	equal(Alerts.list(s).size(), 2, "one line for the servers and one for the PC of the garage")
	var idle: Alerts.Alert = Alerts.list(s)[1]
	equal([idle.text, idle.path], ["2 PCs in the hall have no job.", "hall/%d" % s.machines[1].id], "the servers")
	hall.rack(1).breaker_on = false
	equal(first.call(), ["breaker", "hall", true], "a rack")
	check(Alerts.list(s)[0].text.contains("rack 1 in the hall"), Alerts.list(s)[0].text)
	hall.breaker_on = false
	equal(first.call(), ["breaker", "hall", true], "the main breaker")
	check(Alerts.list(s)[0].text.contains("main breaker of the hall"), Alerts.list(s)[0].text)
	hall.breaker_on = true
	hall.rack(1).breaker_on = true
	hall.cut_until = 24 * 9 + 5
	equal(first.call(), ["cut", "hall", false], "a power cut")
	check(Alerts.list(s)[0].text.contains("The hall has no power"), Alerts.list(s)[0].text)


func test_the_alerts_of_the_power_of_the_hall() -> void:
	var s: GameState = _state(2)
	var hall: Site = s.find_site(Site.HALL)
	var power: HallPower = hall.power
	var kinds: Callable = func() -> Array:
		return Alerts.list(s).filter(func(one: Alerts.Alert) -> bool: return one.path == "computer/power").map(
				func(one: Alerts.Alert) -> String: return one.kind)
	equal(kinds.call(), [], "all is well")
	power.has_water = true
	power.leak_until = s.hour + 3
	equal(kinds.call(), ["leak"], "a leak")
	power.leak_until = 0
	power.has_line = true
	power.line_out_until = s.hour + 3
	equal(kinds.call(), ["second"], "the second line")
	power.line_out_until = 0
	power.has_generator = true
	power.is_running = true
	hall.cut_until = s.hour + 3
	equal(kinds.call(), ["generator"], "the generator, and no line for the cut")
	check(not Alerts.list(s).any(func(one: Alerts.Alert) -> bool: return one.kind == "cut"), "no line for the cut")
	power.is_running = false
	hall.cut_until = 0
	s.machines[1].load_watts = 60000.0
	equal(kinds.call(), ["load"], "a contract that is too small")
	power.contract_w = 100000.0
	equal(kinds.call(), [], "a larger one")


func test_the_hot_servers_of_the_hall_share_one_line() -> void:
	var s: GameState = _state(3)
	for index: int in [1, 2, 3]:
		s.machines[index].job = Machine.Job.SERVE
		s.machines[index].load_watts = 9000.0 + 1000.0 * index
	var hot: Array = Alerts.list(s).filter(func(one: Alerts.Alert) -> bool: return one.kind == "hot")
	equal(hot.size(), 1, "one line")
	check(hot[0].text.begins_with("3 servers") and hot[0].is_red, hot[0].text)


func test_the_paper_of_a_server_shows_its_rack() -> void:
	var s: GameState = _state(2, 10)
	var server: Machine = s.machines[1]
	var paper: JobPaper = JobPaper.new()
	paper.bind(s)
	s.breaker_on = false
	paper.show_machine(server.id)
	equal(paper.power_label.text, "Rack 1 uses %s of 7,360 W." % UiKit.count(roundi(s.rack_watts(1, Site.HALL))), "the rack of the hall")
	check(s.rack_watts(1, Site.HALL) > 0.0, "the servers draw power")
	var pay: float = 24.0 * (Market.rent(server.work_tflops())
			* RoomPower.speed_factor(s.team_outlook([server.id] as Array[int])["hottest_c"]) - Market.electricity(server.load_watts))
	near(JobPaper.rent_a_day(s, server), pay, 0.001, "the rental uses the heat of the hall")
	equal(s.start_training(server.id, "One", 0.1, 1.0), "", "a run")
	paper.show_machine(s.machines[2].id)
	check(paper.join_key.visible, "the other server can help")
	check(paper.join_key.tooltip_text.contains("the switch of 10 Gbit/s"), paper.join_key.tooltip_text)
	s.find_site(Site.HALL).rack(1).breaker_on = false
	paper.refresh()
	equal(paper.power_label.text, "The breaker of rack 1 is off.", "no power")
	paper.free()


func test_the_form_of_a_server_uses_the_limits_of_the_hall() -> void:
	var s: GameState = _state(4, 10)
	var form: TrainForm = TrainForm.new()
	form.show_machine(s, s.machines[1].id)
	equal([form.size_slider.max_value, form.tokens_slider.max_value],
			[TrainForm.RACK_SIZE_MAX, TrainForm.RACK_TOKENS_MAX], "a large model")
	form.team_slider.value = 4.0
	form.refresh()
	check(form.network_label.text.contains("10 Gbit/s"), form.network_label.text)
	# Between the limit of a rack in the office and the one of a rack in the hall.
	for machine: Machine in s.machines:
		machine.load_watts = 1830.0
		machine.supply_watts = 9000.0
	form.refresh()
	check(not form.warning_label.visible, form.warning_label.text)
	for machine: Machine in s.machines:
		machine.load_watts = 1850.0
	form.refresh()
	check(form.warning_label.text.contains("above 7,360 W"), form.warning_label.text)
	form.free()


func test_the_bar_shows_the_power_of_the_place_that_draws_the_most() -> void:
	var s: GameState = _state(1)
	for machine: Machine in s.machines:
		machine.is_on = true
		machine.job = Machine.Job.RENT
		machine.load_watts = 900.0 if machine.site_id == Site.HALL else 400.0
	var bar: StatusBar = StatusBar.new()
	bar.bind(s)
	equal(StatusBar.power_place(s), Site.HALL, "the server draws more")
	equal(bar.number("power"), StatusBar.power_text(s.power_watts(Site.HALL), 50000.0), "the hall")
	check(bar.number("power").ends_with("/ 50 kW"), "a large limit in kW: " + bar.number("power"))
	check(bar.value_tip("power").contains("The garage: 400 / 3,680 W"), "the other places: " + bar.value_tip("power"))
	s.machines[0].load_watts = 3700.0
	equal(StatusBar.power_place(s), Site.GARAGE, "a place above its limit goes first, also with fewer watts")
	bar.refresh()
	check(bar.number("power").ends_with("/ 3,680 W"), bar.number("power"))
	bar.free()


func test_the_note_leads_to_the_place_with_the_power_problem() -> void:
	var s: GameState = _state(1)
	var guide: GuideLine = GuideLine.new()
	var hall: Site = s.find_site(Site.HALL)
	hall.breaker_on = false
	guide.refresh(s, 1, {"done": true}, false)
	equal([guide.step, guide.path], ["breaker", "hall"], "the main breaker")
	equal(guide.text(), "The main breaker of the hall is off.", "its words")
	hall.breaker_on = true
	hall.rack(1).breaker_on = false
	guide.refresh(s, 1, {"done": true}, false)
	equal([guide.text(), guide.path], ["The breaker of rack 1 in the hall is off.", "hall"], "a rack")
	hall.rack(1).breaker_on = true
	s.machines[1].is_on = true
	s.machines[1].job = Machine.Job.RENT
	s.machines[1].load_watts = 9000.0
	guide.refresh(s, 1, {"done": true}, false)
	equal([guide.step, guide.path], ["power", "hall"], "too many watts for one rack")
	check(guide.text().begins_with("Rack 1 in the hall needs"), guide.text())
	check(guide.text().length() <= GuideLine.MOST_LETTERS, "it fits on the note: " + guide.text())
	s.machines[1].load_watts = 60000.0
	guide.refresh(s, 1, {"done": true}, false)
	equal([guide.step, guide.path], ["power", "hall"], "too many watts")
	check(guide.text().begins_with("The hall needs"), guide.text())
	check(guide.text().length() <= GuideLine.MOST_LETTERS, "it fits on the note: " + guide.text())


func test_the_power_value_on_the_bar_has_the_racks_of_the_hall() -> void:
	var s: GameState = _state(1)
	s.find_site(Site.HALL).racks.append(Site.Rack.new())
	s.find_site(Site.HALL).rack(2).breaker_on = false
	var bar: StatusBar = StatusBar.new()
	bar.bind(s)
	var lines: PackedStringArray = bar.value_tip("power").split("\n")
	equal(lines[0], "Rack 1: %s of 7,360 W" % UiKit.count(roundi(s.rack_watts(1, Site.HALL))), "the rack")
	equal(lines[1], "Rack 2: 0 of 7,360 W (breaker off)", "the second rack")
	equal(lines[3], "Above 50,000 W the main breaker trips.", "the limit")
	bar.free()


## A rack case fits in the office and in the hall, so the room of the workbench decides.
func test_a_pc_goes_to_the_place_of_the_workbench() -> void:
	var s: GameState = _state(0)
	s.find_site(Site.OFFICE).racks.clear()
	s.find_site(Site.OFFICE).racks.append(Site.Rack.new())
	var desk: BuildDesk = BuildDesk.new()
	desk.bind(s)
	equal(desk.goal_id(), Site.GARAGE, "no case")
	for id: String in TestParts.ids(Site.OFFICE):
		desk.build.place(s.catalog.find(id))
		s.inventory.append(id)
	for want: Array in [[Site.GARAGE, Site.OFFICE], [Site.OFFICE, Site.OFFICE], [Site.HALL, Site.HALL]]:
		desk.site_id = want[0]
		equal(desk.goal_id(), want[1], "from the %s" % want[0])
	equal(desk.finish("One"), "", "it goes to the hall")
	equal(s.machines[-1].site_id, Site.HALL, "the place")
	desk.site_id = Site.GARAGE
	desk.open_machine(s.machines[-1].id)
	equal(desk.goal_id(), Site.HALL, "a PC of the hall goes back to the hall")
	desk.clear()
	for index: int in 3:
		_add(s, "Server", Site.HALL)
	desk.site_id = Site.HALL
	for id: String in TestParts.ids(Site.OFFICE):
		desk.build.place(s.catalog.find(id))
	equal(desk.goal_id(), Site.OFFICE, "the hall is full, and the office has space")


func test_the_paper_of_a_server_saves_a_plan() -> void:
	var s: GameState = _state(2)
	var paper: JobPaper = JobPaper.new()
	var wanted: Array[int] = []
	paper.plan_wanted.connect(func(id: int) -> void: wanted.append(id))
	paper.bind(s)
	paper.show_machine(s.machines[0].id)
	check(not paper.plan_key.visible, "not for a PC of the garage")
	paper.show_machine(s.machines[1].id)
	equal([paper.plan_key.visible, paper.plan_key.caption], [true, "Save as a plan"], "for a server")
	paper.plan_key.pressed.emit()
	equal(s.plan_book.plans[0].name, "Server 1", "the plan has the name of the server")
	paper.show_machine(s.machines[2].id)
	equal([paper.plan_key.caption, paper.plan_key.detail], ["Show the plan", "Server 1"], "a server with the same parts")
	paper.plan_key.pressed.emit()
	equal([wanted, s.plan_book.plans.size()], [[s.plan_book.plans[0].id], 1], "the way to the plan")
	paper.free()


func test_the_models_program_names_the_breaker_that_is_off() -> void:
	var s: GameState = _state(1)
	# Only the server of the hall can serve, because the PC of the garage has a job.
	s.machines[0].job = Machine.Job.RENT
	s.machines[1].job = Machine.Job.IDLE
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Kevin"
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = 40.0
	s.models.append(model)
	equal(s.release(model.id), "", "release")
	s.find_site(Site.HALL).breaker_on = false
	s.machines[1].is_on = false
	var app: ModelsApp = ModelsApp.new()
	app.bind(s)
	check(app.step_label.text.ends_with("The main breaker of the hall is off."), app.step_label.text)
	app.free()


## The API can fill all servers. The paper of a server must not say then that nobody uses it.
func test_the_paper_counts_the_users_of_the_api() -> void:
	var s: GameState = _state(1)
	equal(s.served_users(), 0.0, "no model")
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Kevin"
	model.params_b = 0.1
	model.tokens_b = 1.0
	model.quality = 50.0
	s.models.append(model)
	s.live_model_id = model.id
	s.machines[1].job = Machine.Job.SERVE
	s.hour = 24 * 40 + ApiDesk.NOON
	s.api.is_open = true
	s.api.reach = 1000000.0
	s.users = 500.0
	equal(s.paying_users(), 0.0, "the API takes the full server")
	check(s.served_users() > 1.0, "the users of the API: %f" % s.served_users())
	equal(s.served_users(), s.api_users(), "only the API")
	var paper: JobPaper = JobPaper.new()
	paper.bind(s)
	paper.show_machine(s.machines[1].id)
	equal(paper.models_key.detail, "%s users" % UiKit.count(floori(s.served_users())), "the paper")
	check(paper.models_key.tooltip_text.contains("from contracts and the API"), paper.models_key.tooltip_text)
	paper.free()
