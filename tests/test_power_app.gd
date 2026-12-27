extends TestCase
## Tests of the program for the power of the hall.

const SAVES: String = "user://test_power_app"

var _answers: Array[Callable] = []


func test_the_program_comes_with_the_hall() -> void:
	var main: Main = _open()
	main.state.open_office()
	main.advance(0.0)
	var scene: ComputerScene = main.scenes["computer"] as ComputerScene
	scene.refresh()
	check(not scene.desktop.icons["power"].visible, "not in the office")
	main.state.open_hall()
	scene.refresh()
	check(scene.desktop.icons["power"].visible, "with a hall")
	_close(main)


func test_a_full_hall_shows_all_its_racks_and_the_cooling() -> void:
	var s: GameState = _state(1)
	var site: Site = s.find_site(Site.HALL)
	while site.racks.size() < site.kind.max_racks:
		site.racks.append(Site.Rack.new())
	var app: PowerApp = _app(s)
	equal(app.racks.rows.size(), site.kind.max_racks + 1, "eight racks and the cooling")
	check(app.racks.custom_minimum_size.y >= OsList.EDGE * 2.0 + OsList.HEAD + OsList.LINE * app.racks.rows.size(),
			"the list does not scroll")
	app.free()


func test_the_loads_add_up() -> void:
	var s: GameState = _state(3)
	var app: PowerApp = _app(s)
	var site: Site = s.find_site(Site.HALL)
	site.rack(1).has_cooling = true
	app.refresh()
	equal(app.racks.ids(), ["rack_1", "cooling"] as Array[String], "a rack and the cooling")
	equal(app.racks.rows[0].cells[1].get_slice(" ", 0), UiKit.count(roundi(s.rack_watts(1, Site.HALL))), "the rack")
	near(s.rack_watts(1, Site.HALL) + site.cooling_watts(s.rack_watts(1, Site.HALL)), s.power_watts(Site.HALL), 0.01, "the sum")
	check(app.load_label.text.ends_with("of 50 kW"), app.load_label.text)
	equal(app.racks.rows[1].cells[0], "Cooling units", "air")
	site.power.has_water = true
	app.refresh()
	equal(app.racks.rows[1].cells[0], "Water cooling", "water")
	app.free()


func test_the_day_shows_on_the_chart() -> void:
	var s: GameState = _state(2)
	var app: PowerApp = _app(s)
	for i: int in 24:
		s.step_hour()
	app.refresh()
	app.chart.size = Vector2(400.0, 130.0)
	equal(app.chart.wanted, s.hall_power().loads, "the load with the cooling")
	check(app.chart._get_tooltip(Vector2(DayChart.SIDE + 2.0, 5.0)).contains("Contract: 50 kW"), "the contract")
	app.free()


func test_it_orders_and_gives_the_reason_when_it_cannot() -> void:
	var s: GameState = _state(0)
	s.cash = HallPower.PRICES[HallPower.CONTRACT] - 1.0
	var app: PowerApp = _app(s)
	equal(app.works.selected, HallPower.CONTRACT, "the contract is first")
	check(app.button.disabled and app.reason_label.text.contains("You need"), app.reason_label.text)
	app.open(HallPower.LINE)
	check(not app.button.disabled and not app.reason_label.visible, "enough money")
	app.button.pressed.emit()
	near(s.cash, HallPower.PRICES[HallPower.CONTRACT] - 1.0 - HallPower.PRICES[HallPower.LINE], 0.01, "paid")
	check(app.works.rows[2].cells[3].begins_with("Ready in"), app.works.rows[2].cells[3])
	check(app.button.disabled and app.reason_label.text.contains("on its way"), app.reason_label.text)
	app.free()


func test_the_way_back_asks_first() -> void:
	var s: GameState = _state(0)
	s.hall_power().contract_w = 75000.0
	s.hall_power().has_line = true
	var app: PowerApp = _app(s)
	app.back_button.pressed.emit()
	_answers[0].call(1)
	equal(s.hall_power().contract_w, 75000.0, "the player said no")
	app.back_button.pressed.emit()
	_answers[1].call(0)
	equal(s.hall_power().contract_w, 50000.0, "one step down")
	check(not app.back_button.visible, "the first contract stays")
	app.select(HallPower.LINE)
	app.back_button.pressed.emit()
	_answers[2].call(0)
	check(not s.hall_power().has_line, "one line")
	app.free()


func test_a_contract_that_is_in_use_stays() -> void:
	var s: GameState = _state(1)
	s.hall_power().contract_w = 75000.0
	s.machines[-1].load_watts = 60000.0
	var app: PowerApp = _app(s)
	check(app.back_button.disabled and app.reason_label.text.contains("when all servers work"), app.reason_label.text)
	app.free()


func test_the_head_says_what_feeds_the_hall() -> void:
	var s: GameState = _state(1)
	var site: Site = s.find_site(Site.HALL)
	var power: HallPower = site.power
	check(PowerApp.state_text(s).contains("street"), "all is well")
	power.line_out_until = s.hour + 4
	check(PowerApp.state_text(s).contains("second line"), PowerApp.state_text(s))
	power.line_out_until = 0
	power.has_water = true
	power.leak_until = s.hour + 4
	check(PowerApp.state_text(s).contains("leaks"), PowerApp.state_text(s))
	site.cut_until = s.hour + 4
	check(PowerApp.state_text(s).contains("Power cut"), PowerApp.state_text(s))
	power.has_generator = true
	power.is_running = true
	check(PowerApp.state_text(s).contains("fuel"), PowerApp.state_text(s))
	site.breaker_on = false
	check(PowerApp.state_text(s).contains("main breaker"), PowerApp.state_text(s))


func _open() -> Main:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	return main


func _close(main: Main) -> void:
	main.free()
	remove_folder(SAVES)


## A company with a hall and this many servers in it.
func _state(servers: int) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.hour = 40 * 24
	s.open_office()
	s.open_hall()
	for i: int in servers:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			build.place(s.catalog.find({"case": "case_rack"}.get(type, type)))
		for part: Part in build.all_parts():
			s.inventory.append(part.id)
		equal(s.assemble(build, "PC", Site.HALL), "", "a server")
	return s


func _app(s: GameState) -> PowerApp:
	var app: PowerApp = PowerApp.new()
	_answers.clear()
	app.asked.connect(func(_head: String, _text: String, _buttons: PackedStringArray, answer: Callable) -> void:
		_answers.append(answer))
	app.bind(s)
	return app
