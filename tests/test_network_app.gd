extends TestCase
## Tests of the program for the racks and the network of the office.

const SAVES: String = "user://test_network"


func _state() -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1)
	state.cash = 5000.0
	state.open_office()
	return state


func _app(state: GameState) -> NetworkApp:
	var app: NetworkApp = NetworkApp.new()
	app.bind(state)
	return app


func _add_pc(state: GameState, site_id: String, slot: int, tflops: float) -> void:
	var machine: Machine = Machine.new()
	machine.id = state._take_id()
	machine.site_id = site_id
	machine.rack = 1 if slot > 0 else 0
	machine.slot = slot
	machine.speed_tflops = tflops
	machine.fed_tflops = tflops
	state.machines.append(machine)


func test_it_shows_nothing_with_no_office() -> void:
	var app: NetworkApp = _app(GameState.create(Catalog.new(), 1))
	check(not app.button.visible, "nothing to buy")
	app.free()


func test_it_shows_the_racks_and_the_switches() -> void:
	var state: GameState = _state()
	_add_pc(state, Site.OFFICE, 1, 17.08)
	var app: NetworkApp = _app(state)
	equal(app.racks.ids(), ["rack_1", "rack_2"] as Array[String], "one rack and the space for the next")
	equal(app.racks.rows[0].cells, PackedStringArray(["Rack 1", "1 of 6", "0 of 7,300", "None", "None", "On"]), "the rack")
	equal(app.racks.rows[1].cells[5], "$900.00", "the price of the next")
	equal(app.switches.rows.map(func(row: OsList.Row) -> String: return row.cells[2]),
			["1.1 PCs", "3.2 PCs", "3.9 PCs"], "what each switch gives")
	equal(app.switches.rows[0].cells[3], "Your switch", "the present one")
	equal(app.power_label.text, "0 of 30,000 W", "the power")
	state.find_site(Site.OFFICE).rack(1).breaker_on = false
	app.refresh()
	equal(app.racks.rows[0].cells[5], "Breaker off", "no power")
	app.free()


func test_the_switches_count_with_the_garage_before_the_first_pc() -> void:
	var state: GameState = _state()
	_add_pc(state, Site.GARAGE, 0, 17.08)
	var app: NetworkApp = _app(state)
	equal(app.switches.rows[1].cells[2], "3.2 PCs", "a PC of the garage is the example")
	app.free()


func test_it_sells_a_cooling_unit_a_rack_and_a_switch() -> void:
	var state: GameState = _state()
	var app: NetworkApp = _app(state)
	var sales: Array[bool] = []
	app.bought.connect(func() -> void: sales.append(true))
	equal(app.button.text, "Buy a cooling unit for $2,200.00", "the first rack")
	app.button.pressed.emit()
	check(state.find_site(Site.OFFICE).rack(1).has_cooling, "it has one")
	check(not app.button.visible, "one is the most")
	app.select("rack_2")
	equal(app.button.text, "Buy for $900.00", "a rack")
	app.button.pressed.emit()
	equal(app.racks.ids().size(), 3, "two racks and one space")
	app.select("switch_10")
	equal(app.racks.selected, "", "only one thing is selected")
	equal(app.button.text, "Buy for $2,800.00", "the switch and twelve cards")
	check(app.button.disabled and app.reason_label.visible, "too little cash: " + app.reason_label.text)
	state.cash = 3000.0
	app.refresh()
	check(not app.button.disabled, "enough cash")
	app.button.pressed.emit()
	equal(state.find_site(Site.OFFICE).switch_gb, 10, "the switch")
	check(not app.button.visible, "it is the present one")
	app.select("switch_1")
	check(not app.button.visible, "no way back")
	equal(sales.size(), 3, "a sound for each")
	app.free()


func test_it_sells_a_ups_and_shows_the_battery_in_a_power_cut() -> void:
	var state: GameState = _state()
	var app: NetworkApp = _app(state)
	var sales: Array[bool] = []
	app.bought.connect(func() -> void: sales.append(true))
	check(app.ups_button.visible and app.ups_button.text.contains(UiKit.money(Site.UPS_PRICE)), app.ups_button.text)
	app.ups_button.pressed.emit()
	check(state.find_site(Site.OFFICE).rack(1).has_ups and sales.size() == 1, "it has one")
	check(not app.ups_button.visible and app.button.visible, "the cooling unit is still for sale")
	equal(app.racks.rows[0].cells[4], "100 %", "a full battery")
	state.find_site(Site.OFFICE).cut_until = 24
	state.find_site(Site.OFFICE).rack(1).ups_wh = Site.UPS_WH / 2.0
	app.refresh()
	equal(app.racks.rows[0].cells.slice(4), PackedStringArray(["50 %", "On battery"]), "the cut")
	state.find_site(Site.OFFICE).rack(1).ups_wh = 0.0
	app.refresh()
	equal(app.racks.rows[0].cells.slice(4), PackedStringArray(["0 %", "Power cut"]), "an empty battery")
	app.select("rack_2")
	check(not app.ups_button.visible, "no UPS for a rack that is not there")
	state.cash = 10.0
	state.buy_rack()
	state.find_site(Site.OFFICE).racks.append(Site.Rack.new())
	app.refresh()
	check(app.ups_button.disabled and app.reason_label.visible, "too little cash")
	app.free()


func test_it_sells_the_things_of_the_hall_on_its_own_tab() -> void:
	var state: GameState = _state()
	var app: NetworkApp = _app(state)
	check(not app.tabs.visible, "one place needs no tab")
	app.show_place(Site.HALL)
	equal(app.site_id, Site.OFFICE, "there is no hall")
	state.open_hall()
	state.cash = 100000.0
	_add_pc(state, Site.HALL, 1, 17.08)
	app.refresh()
	check(app.tabs.visible, "a tab for each place")
	app.tabs.current_tab = 1
	equal(app.site_id, Site.HALL, "the tab")
	equal(app.racks.rows[0].cells, PackedStringArray(["Rack 1", "1 of 4", "0 of 7,360", "None", "None", "On"]), "the rack")
	app.select("rack_2")
	var rent: String = "adds %s to the rent" % UiKit.money(SiteKind.HALL_RACK_RENT_PER_DAY)
	check(app.detail_label.text.contains(rent), "the rent of one more rack: " + app.detail_label.text)
	app.tabs.current_tab = 0
	app.select("rack_2")
	check(not app.detail_label.text.contains("rent"), "a rack of the office adds none: " + app.detail_label.text)
	app.tabs.current_tab = 1
	app.select("rack_1")
	equal([app.power_label.text, app._power_head.text], ["0 of 50,000 W", "Power of the hall, with the cooling"], "the power")
	app.button.pressed.emit()
	app.ups_button.pressed.emit()
	app.select("rack_2")
	app.button.pressed.emit()
	app.select("switch_10")
	app.button.pressed.emit()
	var hall: Site = state.find_site(Site.HALL)
	var office: Site = state.find_site(Site.OFFICE)
	equal([hall.rack(1).has_cooling, hall.rack(1).has_ups, hall.racks.size(), hall.switch_gb], [true, true, 2, 10], "the hall has all")
	equal([office.rack(1).has_cooling, office.rack(1).has_ups, office.racks.size(), office.switch_gb], [false, false, 1, 1], "the office has nothing new")
	app.bind(_state())
	equal([app.site_id, app.tabs.visible], [Site.OFFICE, false], "a save with no hall")
	app.free()


func test_the_water_cooling_of_the_hall_has_its_own_words() -> void:
	var state: GameState = _state()
	state.open_hall()
	var app: NetworkApp = _app(state)
	app.show_place(Site.HALL)
	var power: HallPower = state.hall_power()
	power.has_water = true
	app.refresh()
	equal(app.racks.rows[0].cells[3], "Water", "the cooling of the rack")
	check(app.detail_label.text.contains("only while a pipe leaks"), app.detail_label.text)
	power.leak_until = state.hour + 4
	app.refresh()
	equal(app.racks.rows[0].cells[3], "None", "the water stands still")
	app.free()


func test_the_program_comes_with_the_office() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	var scene: ComputerScene = main.scenes["computer"] as ComputerScene
	check(not scene.desktop.icons["network"].visible, "not in the garage")
	main.state.open_office()
	scene.refresh()
	check(scene.desktop.icons["network"].visible, "after the move")
	main.state.open_hall()
	main.go("hall")
	main.go("computer")
	equal(scene.network.site_id, Site.HALL, "the PC of the hall shows the racks of the hall")
	main.free()
	remove_folder(SAVES)
