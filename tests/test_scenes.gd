extends TestCase
## Tests of the status bar, the four scenes, the keys, and the alerts. The runner has no
## tree, so a test calls `start` and `advance` of the main scene itself.

const SCENE: String = "res://ui/main.tscn"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]},"training_done":{"fact":"{name} is ready.","dry":["Oh."],"absurd":["Moths."]}}'
const ORDER: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu",
]


## Writes down where a text stands, and draws nothing.
class Recorder:
	extends Ink
	var places: Dictionary[String, Vector2] = {}

	func _init() -> void:
		super(null)

	func text(_font: Font, at: Vector2, value: String, _size: int, _color: Color) -> void:
		calls += 1
		places[value] = at


# ---------------------------------------------------------------- the status bar

func _bar(state: GameState = null) -> StatusBar:
	var bar: StatusBar = StatusBar.new()
	bar.clock = SimClock.new()
	bar.size = Vector2(1280.0, StatusBar.HIGH)
	bar.bind(GameState.create(Catalog.new(), 1) if state == null else state)
	return bar


func test_each_number_stays_at_its_place_in_each_look() -> void:
	var bar: StatusBar = _bar()
	var want: Dictionary[String, Vector2] = {}
	for kind: StatusSkin.Kind in StatusSkin.Kind.values():
		bar.set_skin(kind)
		for name: String in StatusBar.VALUES:
			var ink: Recorder = Recorder.new()
			bar.draw_value(ink, name)
			var number: String = bar.number(name)
			check(ink.places.has(number), "%s shows %s in look %d" % [name, number, kind])
			var at: Vector2 = bar.value_rect(name).position + ink.places.get(number, Vector2.ZERO)
			if want.has(name):
				equal(at, want[name], "%s in look %d" % [name, kind])
			want[name] = at
	bar.free()


func test_the_parts_of_the_bar_do_not_overlap() -> void:
	for wide: float in [1280.0, 1600.0]:
		var bar: StatusBar = _bar()
		bar.size.x = wide
		var rects: Array[Rect2] = bar.item_rects()
		for index: int in rects.size():
			check(rects[index].position.x >= 34.0 and rects[index].end.x <= wide - 34.0,
					"item %d is on the screen of the computer: %s" % [index, rects[index]])
			if index > 0:
				check(rects[index].position.x >= rects[index - 1].end.x,
						"item %d is after item %d at %d" % [index, index - 1, wide])
		bar.free()


func test_large_numbers_fit() -> void:
	equal(StatusBar.short_money(1284.5, 10), "$1,284.50", "small")
	equal(StatusBar.short_money(123456.78, 10), "$123,456", "no cents")
	equal(StatusBar.short_money(-12345.6, 10), "-$12,345", "below zero")
	equal(StatusBar.short_money(1234567890.0, 10), "$1234.5M", "millions")
	var state: GameState = GameState.create(Catalog.new(), 1)
	state.cash = 98765432.1
	var bar: StatusBar = _bar(state)
	var room: float = bar.value_rect("cash").size.x - StatusSkin.NUMBER_X
	check(Ink.width_of(ArtFonts.typed_bold(), bar.number("cash"), StatusSkin.NUMBER_SIZE) <= room,
			bar.number("cash"))
	bar.free()


func test_bar_shows_the_state() -> void:
	var state: GameState = GameState.create(Catalog.new(), 1)
	state.hour = 31 * 24 + 22
	var bar: StatusBar = _bar(state)
	equal(bar.number("cash"), "$1,000.00", "cash")
	equal(bar.number("rate"), "$0.00", "rate")
	equal(bar.number("power"), "0 / 3,680 W", "power")
	equal(bar.number("time"), "22:00", "hour")
	equal(bar.head("time"), "SAT 1 FEB 2020", "date")
	state.cash = -12.5
	bar.refresh()
	bar.advance(10.0)
	equal(bar.number("cash"), "-$12.50", "the cash moves to its new value")
	for name: String in StatusBar.VALUES:
		check(not bar.value_tip(name).is_empty(), "%s has a tooltip" % name)
	bar.free()


func test_cash_reaches_its_value_during_a_pause() -> void:
	var state: GameState = GameState.create(Catalog.new(), 1)
	var bar: StatusBar = _bar(state)
	bar.clock.select(0)
	state.cash = -20.0
	bar.refresh()
	for frame: int in 60:
		bar._process(1.0 / 60.0)
	equal(bar.number("cash"), "-$20.00", "after one second")
	state.cash = -314.1305
	bar.refresh()
	bar._process(1.0)
	check(Alerts.list(state)[0].text.contains(bar.number("cash")), "the alert shows the same cents")
	bar.free()


func test_bar_sends_what_the_player_chose() -> void:
	var bar: StatusBar = _bar()
	var got: Array = []
	bar.scene_chosen.connect(func(name: String) -> void: got.append(name))
	bar.speed_chosen.connect(func(index: int) -> void: got.append(index))
	bar.alerts_pressed.connect(func() -> void: got.append("alerts"))
	bar.menu_pressed.connect(func() -> void: got.append("menu"))
	bar.scene_buttons["rack"].pressed.emit()
	bar.speed_buttons[4].pressed.emit()
	bar.alert_button.pressed.emit()
	bar.menu_button.pressed.emit()
	equal(got, ["rack", 4, "alerts", "menu"], "the signals")
	equal(bar.speed_buttons.size(), SimClock.SPEEDS.size(), "one button for each speed")
	bar.free()


func test_text_of_the_bar_is_easy_to_read() -> void:
	for pair: Array in [
		[StatusSkin.K0, Metal.PLATE], [StatusSkin.K0, Metal.KEY], [StatusSkin.K0, Metal.KEY_DOWN],
		[StatusSkin.K0, Tone.SPOT], [Metal.TAPE_TEXT, Tone.NIGHT_2], [Tone.PRINT, Tone.PAPER],
		[Tone.PAPER, Tone.RED_PRINT], [StatusSkin.K0, Tone.RED], [Tone.RED_PRINT, Metal.PLATE],
		[StatusSkin.OFF_TEXT, Shutters.GLASS_OFF], [Tone.BONE, Metal.STEEL_HIGH],
	]:
		check(Tone.contrast(pair[0], pair[1]) >= 4.5, "%s on %s: %.1f" % [
			pair[0], pair[1], Tone.contrast(pair[0], pair[1])])


# ---------------------------------------------------------------- the scenes and the keys

static var SAVES: String = "user://test_scenes_%d" % OS.get_process_id()


func _open(folder: String = SAVES) -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in ORDER:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = folder
	main.start()
	main.advance(0.0)
	return main


func _close(main: Main) -> void:
	main.free()
	if DirAccess.dir_exists_absolute(SAVES):
		for file: String in DirAccess.get_files_at(SAVES):
			DirAccess.remove_absolute(SAVES.path_join(file))
		DirAccess.remove_absolute(SAVES)


func _computer(main: Main) -> ComputerScene:
	return main.scenes["computer"] as ComputerScene


func _workshop(main: Main) -> WorkshopScene:
	return main.scenes["workshop"] as WorkshopScene


func _rack(main: Main) -> RackScene:
	return main.scenes["rack"] as RackScene


func _add_machine(main: Main, card_watts: float = 120.0) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in ORDER:
		var changes: Dictionary = {}
		if type == "gpu":
			changes = {"watts": card_watts}
		elif type == "psu":
			changes = {"capacity_w": 9000}
		build.place(TestParts.make(type, changes))
	var machine: Machine = Machine.new()
	machine.id = main.state.machines.size() + 90
	machine.name = "Rig %d" % machine.id
	machine.build = build
	main.state.machines.append(machine)
	main.state.changed.emit()
	main.advance(0.0)
	return machine


## Uses so many watts that the breaker trips in the next hour.
func _trip(main: Main) -> void:
	_add_machine(main, 4000.0).job = Machine.Job.SERVE
	main.clock.select(4)
	main.advance(0.25)
	check(not main.state.breaker_on, "the breaker tripped")


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


func test_the_game_starts_at_the_computer() -> void:
	var main: Main = _open()
	equal(main.scene_name, "computer", "the first scene")
	equal(main.scenes.keys(), ["computer", "workshop", "rack", "garage"], "the scenes")
	equal(_computer(main).desktop.front(), "shop", "the shop is open")
	_close(main)


func test_the_shop_and_the_models_are_open_together() -> void:
	var main: Main = _open()
	var desktop: OsDesktop = _computer(main).desktop
	main.go("computer/shop/gpu")
	check(main.is_at("computer/shop") and main.is_at("computer/shop/gpu"), "the path of the shop")
	main.go("computer/models")
	check(main.is_at("computer/models") and not main.is_at("computer/shop"), "the front window counts")
	check(desktop.is_shown("shop") and desktop.is_shown("models"), "both are on the screen")
	desktop.tasks["shop"].pressed.emit()
	check(main.is_at("computer/shop/gpu"), "the shop shows the same type")
	_close(main)


func test_the_save_has_the_windows() -> void:
	var main: Main = _open()
	var desktop: OsDesktop = _computer(main).desktop
	desktop.size = Vector2(1212.0, 543.0)
	main.go("computer/models")
	desktop.move_window("models", Vector2(140.0, 20.0))
	desktop.minimize_app("shop")
	equal(main.save_now(), "", "the save is good")
	var place: Rect2 = desktop.window_rect("models")
	desktop.close_app("models")
	desktop.close_app("shop")
	main.play(main.store.load_latest(main.catalog))
	equal(desktop.front(), "models", "the front window")
	equal(desktop.window_rect("models"), place, "at its place")
	check(desktop.open_ids().has("shop") and not desktop.is_shown("shop"), "the shop is on the task bar")
	_close(main)


func test_the_second_monitor_holds_one_more_window() -> void:
	var main: Main = _open()
	var desktop: OsDesktop = _computer(main).desktop
	main.state.cash = 1000.0
	var ids: Array[String] = ["shop", "inventory", "finances"]
	for id: String in ids:
		main.go("computer/" + id)
	check(not desktop.is_shown("shop"), "two windows are on the screen")
	equal(main.state.buy_item("desk_monitor"), "", "the purchase")
	main.advance(0.0)
	main.go("computer/shop")
	for id: String in ids:
		check(desktop.is_shown(id), "%s is on the screen" % id)
	equal(main.save_now(), "", "the save")
	main.play(main.store.load_latest(main.catalog))
	for id: String in ids:
		check(desktop.is_shown(id), "%s is on the screen after a load" % id)
	main.play(GameState.create(main.catalog, 2))
	equal(desktop.max_open, 2, "a new game has one monitor")
	_close(main)


func test_a_save_with_no_windows_loads() -> void:
	var main: Main = _open()
	main.state.text_memory.erase("desktop")
	main.play(main.state)
	equal(_computer(main).desktop.front(), "shop", "the first program")
	_close(main)


func test_shut_down_opens_the_menu_of_the_game() -> void:
	var main: Main = _open()
	var desktop: OsDesktop = _computer(main).desktop
	desktop.open_begin()
	desktop.begin_menu.shut_down.pressed.emit()
	check(main.menu.visible, "the menu of the game")
	_close(main)


func test_the_computer_uses_what_the_player_bought() -> void:
	var main: Main = _open()
	var computer: ComputerScene = _computer(main)
	main.state.item_catalog = ItemCatalog.from_text(JSON.stringify([
		{"id": "wall_brick", "kind": "wallpaper", "name": "Brick", "price": 0},
		{"id": "saver_loss", "kind": "saver", "name": "Loss", "price": 0},
		{"id": "scheme_teal", "kind": "scheme", "name": "Teal", "price": 0},
		{"id": "cursor_big", "kind": "cursor", "name": "Big", "price": 0},
		{"id": "desk_plant", "kind": "desk", "name": "Plant", "price": 0},
	]))
	for id: String in ["wall_brick", "saver_loss", "scheme_teal", "cursor_big", "desk_plant"]:
		equal(main.state.buy_item(id), "", "buy %s" % id)
	for id: String in ["wall_brick", "saver_loss", "scheme_teal", "cursor_big"]:
		equal(main.state.use_item(id), "", "use %s" % id)
	main.advance(0.0)
	equal(computer.desktop.wallpaper.id, "wall_brick", "the wallpaper")
	equal(computer.desktop.saver.id, "saver_loss", "the saver")
	equal(computer.desktop.scheme.id, "scheme_teal", "the scheme")
	equal(main.status_bar.scheme.id, "scheme_teal", "the scheme of the bar")
	equal(computer.cursor_id, "cursor_big", "the pointer")
	equal(computer._art.items, main.state.items, "the desk")
	equal(computer._art.scheme.id, "scheme_teal", "the second monitor")
	main.show_scene("rack")
	equal(computer.cursor_id, "", "a different scene has the pointer of the player")
	main.show_scene("computer")
	equal(computer.cursor_id, "cursor_big", "the pointer is back")
	main.play(GameState.create(main.catalog, 1))
	equal(computer.desktop.scheme.id, "scheme_slat", "a new game has the standard looks")
	equal(computer.desktop.wallpaper.id, "wall_shutter", "and the standard wallpaper")
	_close(main)


func test_the_bar_takes_the_colors_of_the_computer() -> void:
	var main: Main = _open()
	_computer(main).set_scheme("scheme_teal")
	equal(main.status_bar.scheme.id, "scheme_teal", "the bar")
	equal(_computer(main).desktop.scheme.id, "scheme_teal", "the desktop")
	_close(main)


func test_each_key_opens_its_scene() -> void:
	var main: Main = _open()
	var keys: Dictionary[Key, String] = {
		KEY_D: "workshop", KEY_W: "rack", KEY_S: "garage", KEY_A: "computer"}
	for code: Key in keys:
		check(main.handle_key(_key(code), false), "the game uses the key")
		equal(main.scene_name, keys[code], "the scene")
		for name: String in main.scenes:
			equal(main.scenes[name].visible, name == keys[code], "%s at %s" % [name, keys[code]])
		equal(main.status_bar.skin, main.scenes[keys[code]].skin(), "the look of the bar")
	for code: Key in [KEY_Q, KEY_E, KEY_R]:
		check(not main.handle_key(_key(code), false), "the old key does nothing")
	equal(main.scene_name, "computer", "the player stays")
	main.status_bar.scene_buttons["rack"].pressed.emit()
	equal(main.scene_name, "rack", "a click on the bar")
	_close(main)


func test_scene_keys_do_nothing_while_the_player_is_busy() -> void:
	var main: Main = _open()
	check(not main.handle_key(_key(KEY_W), true), "a letter goes to the text field")
	equal(main.scene_name, "computer", "the player writes")
	main.open_menu()
	main.handle_key(_key(KEY_W), false)
	equal(main.scene_name, "computer", "the menu is open")
	main.menu.close()
	_add_machine(main)
	main.go("rack/90")
	_rack(main).keys.sell_key.pressed.emit()
	main.handle_key(_key(KEY_A), false)
	equal(main.scene_name, "rack", "a question is open")
	main.status_bar.scene_buttons["computer"].pressed.emit()
	equal(main.scene_name, "rack", "a click waits for the answer too")
	equal(main.toast.card_count(), 1, "the game says why")
	equal(main.state.machines.size(), 1, "nothing is sold")
	_rack(main).keys.ask.no_button.pressed.emit()
	main.handle_key(_key(KEY_A), false)
	equal(main.scene_name, "computer", "the question is gone")
	_close(main)


func test_a_part_in_the_hand_goes_back_before_the_scene_changes() -> void:
	var main: Main = _open()
	main.state.inventory.append("case")
	main.show_scene("workshop")
	var bench: WorkshopScene = _workshop(main)
	check(bench.take("case"), "the case is in the hand")
	main.handle_key(_key(KEY_A), false)
	equal(main.scene_name, "workshop", "a key does nothing during a drag")
	check(bench.desk.hand != null, "the part is still in the hand")
	main.status_bar.scene_buttons["computer"].pressed.emit()
	equal(main.scene_name, "computer", "a click on the bar opens the scene")
	equal(bench.desk.hand, null, "the hand is empty")
	equal(bench.desk.free_count("case"), 1, "the part is on the table")
	_close(main)


func test_orders_in_a_pause_need_the_time() -> void:
	var main: Main = _open()
	main.set_speed(0)
	for type: String in ORDER:
		_computer(main).shop.select(type)
		_computer(main).shop.buy_button.pressed.emit()
	main.advance(0.25)
	check(main.guide.visible and main.guide.text().contains("paused"), main.guide.text())
	_close(main)


func test_setting_for_the_scene_move() -> void:
	var main: Main = _open()
	check(main.settings.scene_move, "on at the start")
	main.open_menu()
	check(main.menu.move_switch.button_pressed, "the menu shows it")
	main.menu.move_switch.button_pressed = false
	check(not main.settings.scene_move, "off")
	main.free()
	main = _open()
	check(not main.settings.scene_move, "the next start keeps it")
	check(Main.MOVE_SECONDS <= 0.25, "the move is short")
	_close(main)


func test_a_letter_shows_until_the_player_used_it() -> void:
	var main: Main = _open()
	equal(main.key_hints.letters, ["s"] as Array[String], "the way back at the computer")
	main.show_scene("garage")
	equal(main.key_hints.letters, ["a", "w", "d"] as Array[String], "three ways out")
	main.handle_key(_key(KEY_W), false)
	equal(main.key_hints.letters, ["s"] as Array[String], "a click did not use the key S")
	main.press_escape()
	equal(main.key_hints.letters, ["a", "d"] as Array[String], "W is known")
	main.free()
	main = _open()
	equal(main.key_hints.letters, [] as Array[String], "the next start remembers S")
	main.show_scene("garage")
	equal(main.key_hints.letters, ["a", "d"] as Array[String], "and W")
	_close(main)


func test_setting_for_the_light_quality() -> void:
	var main: Main = _open()
	main.open_menu()
	check(main.menu.light_switch.button_pressed, "high at the start")
	main.menu.light_switch.button_pressed = false
	equal(main.settings.light_quality, "low", "the player selected the low quality")
	main.free()
	main = _open()
	equal(main.settings.light_quality, "low", "the next start keeps it")
	main.open_menu()
	check(not main.menu.light_switch.button_pressed, "the menu shows it")
	_close(main)


func test_one_line_at_a_time_tells_the_next_step() -> void:
	var main: Main = _open()
	main.show_scene("garage")
	check(main.guide.visible, "the guide shows")
	main.show_scene("rack")
	check(main.guide.visible, "the rack")
	_close(main)


func test_the_guide_line_does_not_cover_the_sticker() -> void:
	var main: Main = _open()
	var area: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)
	var computer: ComputerScene = _computer(main)
	computer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	computer.size = area.size
	# The text for a player with one part is the longest one.
	main.state.inventory.append("case")
	main.advance(0.0)
	main.state.changed.emit()
	main.advance(0.0)
	var line: Rect2 = Rect2(main.guide.position, main.guide.get_combined_minimum_size())
	check(main.guide.text().length() > 100, main.guide.text())
	check(area.encloses(line), "the line is on the screen: %s" % line)
	var sticker: Rect2 = DeskArt.sticker_rect(area.size)
	check(not line.intersects(sticker), "the line %s, the sticker %s" % [line, sticker])
	_close(main)


func test_a_look_at_a_different_scene_keeps_the_training_form() -> void:
	var main: Main = _open()
	_add_machine(main)
	main.go("rack/90")
	_rack(main).keys.train_key.pressed.emit()
	_rack(main).form.name_field.text = "My model"
	main.show_scene("computer")
	main.show_scene("rack")
	equal(_rack(main).form.name_field.text, "My model", "the text of the player stays")
	_close(main)


# ---------------------------------------------------------------- the alerts

func _kinds(main: Main) -> Array[String]:
	var kinds: Array[String] = []
	for alert: Alerts.Alert in Alerts.list(main.state):
		kinds.append(alert.kind)
	return kinds


func test_alerts_are_the_conditions_that_are_true_now() -> void:
	var main: Main = _open()
	equal(_kinds(main), [] as Array[String], "a new game")
	var idle: Machine = _add_machine(main)
	var hot: Machine = _add_machine(main, 1000.0)
	hot.job = Machine.Job.SERVE
	main.state.buy("case")
	main.state.cash = -1.0
	equal(_kinds(main), ["hot", "cash", "idle", "delivery"] as Array[String], "the warnings are first")
	var list: Array[Alerts.Alert] = Alerts.list(main.state)
	equal(list.map(func(alert: Alerts.Alert) -> bool: return alert.is_red),
			[true, true, false, false], "red is only for a warning")
	equal(list.map(func(alert: Alerts.Alert) -> String: return alert.path),
			["rack/%d" % hot.id, "computer/models", "rack/%d" % idle.id, "workshop"], "the places")
	main.advance(0.0)
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.status_bar.alert_count(), 4, "the number on the bar")
	main.state.cash = 10.0
	hot.job = Machine.Job.IDLE
	equal(_kinds(main), ["idle", "idle", "delivery"] as Array[String], "a condition that ends")
	_close(main)


func test_a_trip_is_one_alert_and_a_save_keeps_it() -> void:
	var main: Main = _open()
	_trip(main)
	var list: Array[Alerts.Alert] = Alerts.list(main.state)
	equal(list.size(), 1, "with no power, the other PCs have nothing to say")
	equal(list[0].path, "garage", "the breaker is in the garage")
	check(list[0].is_red, "it is a warning")
	# The save does not take the test machine, because its card is not in the catalog.
	main.state.machines.clear()
	var other: GameState = GameState.from_dict(main.state.to_dict(), main.catalog)
	if other != null:
		equal(Alerts.list(other)[0].kind, "breaker", "the alert comes from the state")
	check(other != null, "the save loads")
	_close(main)


func test_a_click_on_an_alert_goes_to_its_place() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.status_bar.alerts_pressed.emit()
	check(main.alert_list.visible, "the list opens")
	equal(main.alert_list.buttons.size(), 1, "one alert")
	main.alert_list.buttons[0].pressed.emit()
	equal(main.scene_name, "rack", "the place")
	equal(_rack(main).selected_id(), machine.id, "the machine")
	check(not main.alert_list.visible, "the list closes")
	main.status_bar.alerts_pressed.emit()
	main.press_escape()
	check(not main.alert_list.visible and not main.menu.visible, "Esc closes the list only")
	main.status_bar.alerts_pressed.emit()
	main.status_bar.alerts_pressed.emit()
	check(not main.alert_list.visible, "a second click closes it")
	_close(main)


func test_the_empty_list_of_alerts_says_so() -> void:
	var main: Main = _open()
	main.status_bar.alerts_pressed.emit()
	check(main.alert_list.empty_label.visible, "no alert")
	_close(main)


# ---------------------------------------------------------------- the breaker

func test_a_trip_turns_the_computer_off() -> void:
	var main: Main = _open()
	var computer: ComputerScene = _computer(main)
	main.state.buy("case")
	_trip(main)
	check(computer.is_dark(), "the screen is black in the same frame")
	check(main.status_bar.is_dark, "the bar on the screen is black too")
	check(not computer.desktop.visible, "no window, no icon, and no task bar")
	check(computer.dark_note.visible, "a note says what to do")
	check(not main.guide.visible, "one line is sufficient")
	equal(main.state.ordered_count("case"), 1, "the purchase is complete")
	computer.garage_button.pressed.emit()
	equal(main.scene_name, "garage", "the way to the breaker")
	check(not main.status_bar.is_dark, "the bar of the garage has light")
	main.press_escape()
	check(main.menu.visible, "the menu works")
	main.menu.close()
	(main.scenes["garage"] as GarageScene).room.breaker_selected.emit()
	main.advance(0.0)
	main.show_scene("computer")
	check(not computer.is_dark(), "the power is back")
	check(computer.desktop.visible and computer.desktop.is_shown("shop"), "the window is as it was")
	equal(main.state.ordered_count("case"), 1, "the order is still there")
	_close(main)


func test_a_trip_in_the_other_scenes_leads_to_the_garage() -> void:
	for name: String in ["workshop", "rack"]:
		var main: Main = _open()
		main.show_scene(name)
		_trip(main)
		equal(main.scene_name, name, "the player stays at the %s" % name)
		check(main.guide.visible, "a line shows at the %s" % name)
		equal(main.guide.path, "garage", "it leads to the garage")
		main.guide.button.pressed.emit()
		equal(main.scene_name, "garage", "one click")
		_close(main)


func test_a_trip_stops_a_drag_and_keeps_a_question() -> void:
	var main: Main = _open()
	var computer: ComputerScene = _computer(main)
	main.go("computer/shop")
	computer.desktop.windows["shop"].grabbed.emit("move", Vector2(300.0, 100.0))
	computer.desktop.windows["shop"].pulled.emit(Vector2(330.0, 110.0))
	var place: Rect2 = computer.desktop.window_rect("shop")
	var answers: Array[int] = []
	_trip(main)
	check(not computer.is_busy(), "the player can go to the garage")
	computer.desktop.windows["shop"].pulled.emit(Vector2(900.0, 400.0))
	equal(computer.desktop.window_rect("shop"), place, "the window stays")
	main.state.reset_breaker()
	main.advance(0.0)
	computer.desktop.ask("Order", "Buy all parts?", ["Buy", "Cancel"],
			func(index: int) -> void: answers.append(index))
	main.show_scene("rack")
	equal(main.scene_name, "computer", "the question needs an answer first")
	_trip(main)
	main.show_scene("garage")
	equal(main.scene_name, "garage", "a dark computer keeps nobody")
	main.state.reset_breaker()
	main.advance(0.0)
	main.show_scene("computer")
	equal(computer.desktop.box.text(), "Buy all parts?", "the question is still there")
	equal(answers.size(), 0, "nothing was answered")
	_close(main)


func test_a_trip_puts_the_part_in_the_hand_back() -> void:
	var main: Main = _open()
	main.state.inventory.append("case")
	main.show_scene("workshop")
	_workshop(main).take("case")
	_trip(main)
	equal(_workshop(main).desk.hand, null, "the hand is empty")
	equal(_workshop(main).desk.free_count("case"), 1, "the part is on the table")
	_close(main)


func test_a_game_that_was_saved_with_no_power_starts_dark() -> void:
	var main: Main = _open()
	main.state.breaker_on = false
	main.play(main.state)
	check(_computer(main).is_dark(), "the computer has no power")
	check(main.status_bar.is_dark, "the bar")
	_close(main)


# ---------------------------------------------------------------- the windows of the computer

## The runner has no tree, so a control does not find the theme of the game itself.
## The warnings that the test saw.
var _warnings: int = 0
var _look: Theme = ThemeBuilder.build()
var _scheme: OsScheme = OsScheme.standard()


## The first type of a control for which the theme has a value.
func _type_with(control: Control, has: Callable) -> String:
	var type: String = control.theme_type_variation
	while not type.is_empty() and not has.call(type):
		type = _look.get_type_variation_base(type)
	return control.get_class() if type.is_empty() else type


func _box_of(control: Control, name: String) -> StyleBox:
	if control.has_theme_stylebox_override(name):
		return control.get_theme_stylebox(name)
	return _look.get_stylebox(name, _type_with(control, func(type: String) -> bool:
		return _look.has_stylebox(name, type)))


## The color behind a control: the first panel with a color around it, or the gray window.
func _color_behind(control: Control) -> Color:
	var up: Node = control
	while up is Control and not up is OsWindow:
		var box: StyleBox = null
		if up is PanelContainer:
			box = _box_of(up as Control, "panel")
		elif up is Button:
			box = _box_of(up as Control, "normal")
		if box is OsBevel:
			return (box as OsBevel).face
		if box is StyleBoxFlat and (box as StyleBoxFlat).draw_center \
				and (box as StyleBoxFlat).bg_color.a > 0.9:
			return (box as StyleBoxFlat).bg_color
		up = up.get_parent()
	return _scheme.face


func _is_shown(control: Control, top: Control) -> bool:
	var up: Control = control
	while up != top:
		if not up.visible:
			return false
		up = up.get_parent() as Control
	return true


## Looks at each text of a window in each color scheme.
func _check_contrast(main: Main, name: String, state: String) -> void:
	for scheme: OsScheme in OsScheme.all():
		_scheme = scheme
		_look = OsTheme.build(scheme)
		_check_texts(main, name, "%s, %s" % [state, scheme.name])


func _check_texts(main: Main, name: String, state: String) -> void:
	var window: OsWindow = _computer(main).desktop.windows[name]
	var count: int = 0
	for found: Node in window.find_children("*", "Control", true, false):
		var control: Control = found as Control
		var text: String = ""
		if control is Label:
			text = (control as Label).text
		elif control is Button and not (control as Button).disabled:
			text = (control as Button).text
		if text.is_empty() or not _is_shown(control, window):
			continue
		count += 1
		var color: Color = control.get_theme_color("font_color")
		if not control.has_theme_color_override("font_color"):
			color = _look.get_color("font_color", _type_with(control, func(type: String) -> bool:
				return _look.has_color("font_color", type)))
		var ratio: float = Tone.contrast(color, _color_behind(control))
		check(ratio >= 4.5, "%s, %s: '%s' has a contrast of %.1f" % [name, state, text, ratio])
		if control.theme_type_variation == "BadLabel":
			_warnings += 1
			check(color.r > color.g * 1.5 and color.r > color.b * 1.5,
					"%s, %s: the warning '%s' is red" % [name, state, text])
	check(count > 0, "%s, %s: there is text" % [name, state])


func test_each_text_of_each_window_is_easy_to_read_in_each_scheme() -> void:
	var main: Main = _open()
	var computer: ComputerScene = _computer(main)
	_check_contrast(main, "shop", "the list")
	main.state.cash = 5.0
	main.state.orders.append({"part_id": "gpu", "hour": 8})
	main.state.inventory.append("cpu")
	computer.shop.refresh()
	_check_contrast(main, "shop", "no money")
	computer.shop.select("gpu")
	_check_contrast(main, "shop", "one part")
	computer.shop.open_basket()
	_check_contrast(main, "shop", "the basket")
	main.go("computer/inventory")
	_check_contrast(main, "inventory", "one part")
	main.go("computer/models")
	_check_contrast(main, "models", "no machine")
	var machine: Machine = _add_machine(main)
	_check_contrast(main, "models", "no model")
	main.state.start_training(machine.id, "Kevin", 0.1, 2.0)
	main.advance(0.0)
	_check_contrast(main, "models", "the first run")
	for live: bool in [false, true]:
		var model: AiModel = AiModel.new()
		model.id = main.state._take_id()
		model.name = "Kevin"
		model.params_b = 0.1
		model.tokens_b = 2.0
		main.state.models.append(model)
		if live:
			main.state.release(model.id)
		computer.models.select(model.id)
		_check_contrast(main, "models", "on sale" if live else "not on sale")
	computer.models.enter_price("free")
	_check_contrast(main, "models", "a wrong price")
	main.go("computer/chat")
	computer.chat.ask_question("who")
	_check_contrast(main, "chat", "an answer")
	main.go("computer/finances")
	_check_contrast(main, "finances", "the sums")
	main.go("computer/mail/%d" % main.state.mailbox.mails()[0]["id"])
	_check_contrast(main, "mail", "a mail")
	main.go("computer/news")
	computer.news.show_text("A headline", "A paper", "A text")
	_check_contrast(main, "news", "one item")
	main.go("computer/goals")
	computer.goals.end_label.text = "The end."
	for id: String in ["second_pc", "repairs_3"]:
		computer.goals.select(id)
		computer.goals.end_label.visible = true
		_check_contrast(main, "goals", id)
	computer.jobs.taken.visible = true
	computer.jobs.offer.visible = true
	main.go("computer/jobs")
	_check_contrast(main, "jobs", "the job and the offer")
	main.go("computer/display")
	_check_contrast(main, "display", "the looks")
	main.go("computer/store")
	computer.store.select("scheme_teal")
	_check_contrast(main, "store", "a look, and no cash")
	main.state.cash = 1000.0
	for id: String in computer.programs:
		equal(main.state.buy_item(id), "", "a purchase")
	computer.store.select("joke_toolbar")
	computer.store.refresh()
	_check_contrast(main, "store", "an item of the player")
	main.advance(0.0)
	for id: String in computer.programs:
		main.go("computer/" + id)
		_check_contrast(main, id, "the window")
	# The wrong price, the shop with no cash, and the store with no cash.
	check(_warnings >= 3 * OsScheme.all().size(), "%d warnings" % _warnings)
	_close(main)
