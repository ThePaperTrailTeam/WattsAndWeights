extends TestCase
## Tests of the ways between the garage and the office in the full game: the keys, the paths, the
## step back, and the power of each place.

const SCENE: String = "res://ui/main.tscn"
const SIZE: Vector2 = Vector2(1280.0, 720.0)

static var SAVES: String = "user://test_office_way_%d" % OS.get_process_id()


func _open(pcs: int = 1, has_office: bool = true) -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]:
		catalog.add(TestParts.make(type))
	catalog.add(TestParts.rack_case())
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	if has_office:
		main.state.open_office()
		for index: int in pcs:
			_add(main.state, Site.OFFICE)
	main.advance(0.0)
	return main


func _add(s: GameState, site_id: String) -> Machine:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "PC %d" % (s.machines.size() + 1)), "", "a PC")
	return s.machines[-1]


func _close(main: Main) -> void:
	main.free()
	remove_folder(SAVES)


func _press(main: Main, code: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	check(main.handle_key(event, false), "the game uses the key %s" % OS.get_keycode_string(code))


func _office(main: Main) -> OfficeScene:
	return main.scenes["office"] as OfficeScene


func _where(main: Main) -> Array:
	return [main.scene_name, main.site_id]


func test_g_goes_between_the_two_rooms() -> void:
	var main: Main = _open()
	_press(main, KEY_G)
	equal(_where(main), ["office", Site.OFFICE], "to the office")
	_press(main, KEY_G)
	equal(_where(main), ["garage", Site.GARAGE], "and back")
	_press(main, KEY_A)
	_press(main, KEY_G)
	equal(_where(main), ["office", Site.OFFICE], "from the computer of the garage too")
	_close(main)


func test_a_company_with_no_office_stays_in_the_garage() -> void:
	var main: Main = _open(0, false)
	for path: String in ["office", "office/1"]:
		main.go(path)
	_press(main, KEY_G)
	equal(_where(main), ["computer", Site.GARAGE], "no way")
	main.show_scene("garage")
	check(not main.key_hints.letters.has("g"), "and no letter for it")
	_close(main)


func test_the_keys_of_the_office_stay_in_the_office() -> void:
	var main: Main = _open()
	main.go("office")
	_press(main, KEY_A)
	equal(_where(main), ["computer", Site.OFFICE], "the computer of the office")
	_press(main, KEY_S)
	equal(_where(main), ["office", Site.OFFICE], "one step back")
	_press(main, KEY_D)
	equal(_where(main), ["workshop", Site.OFFICE], "the workshop of the office")
	_press(main, KEY_W)
	equal(_where(main) + [_office(main).rack], ["office", Site.OFFICE, 1], "the first rack")
	_press(main, KEY_W)
	equal(_office(main).rack, 1, "the player is at the rack")
	_press(main, KEY_S)
	equal(_where(main) + [_office(main).rack], ["office", Site.OFFICE, 0], "back from the rack")
	_press(main, KEY_S)
	equal(_where(main), ["office", Site.OFFICE], "the room has nothing behind it")
	_close(main)


func test_a_path_goes_to_the_right_room() -> void:
	var main: Main = _open()
	var home: Machine = _add(main.state, Site.GARAGE)
	var id: int = main.state.machine_at(1, 1).id
	main.go("office/%d" % id)
	equal(_where(main) + [_office(main).keys.machine_id], ["office", Site.OFFICE, id], "the paper of a PC in the office")
	check(main.is_at("office/%d" % id), "the game knows the place")
	main.go("computer/mail")
	equal(_where(main), ["computer", Site.OFFICE], "a program opens on the computer of this room")
	main.go("back")
	equal(_where(main), ["office", Site.OFFICE], "the full room")
	main.go("rack/%d" % home.id)
	equal(_where(main), ["rack", Site.GARAGE], "a PC of the garage")
	main.go("workshop")
	main.go("back")
	equal(_where(main), ["garage", Site.GARAGE], "the garage is the full room now")
	_close(main)


func test_esc_goes_back_and_opens_the_menu_in_the_office() -> void:
	var main: Main = _open()
	main.go("office/%d" % main.state.machine_at(1, 1).id)
	main.press_escape()
	equal([_office(main).keys.visible, _office(main).rack], [false, 1], "the paper closes")
	main.press_escape()
	equal([_office(main).rack, main.menu.is_open()], [0, false], "the full room")
	main.press_escape()
	check(main.menu.is_open(), "the menu")
	main.press_escape()
	main.show_scene("workshop")
	main.press_escape()
	equal([main.scene_name, main.menu.is_open()], ["office", false], "from the workshop to the office")
	_close(main)


func test_the_letters_follow_the_room() -> void:
	var main: Main = _open()
	main.show_scene("garage")
	equal(main.key_hints.letters, ["a", "w", "d", "g"] as Array[String], "the garage")
	equal(main.key_hints.word("g"), "Office", "the word tells the goal")
	main.key_hints.keys["g"].pressed.emit()
	equal(main.scene_name, "office", "a click on the letter")
	equal([main.key_hints.letters, main.key_hints.word("g")], [["a", "w", "d", "g"] as Array[String], "Garage"], "the office")
	_office(main).open("rack")
	equal(main.key_hints.letters, ["s"] as Array[String], "a rack has only the way back")
	_office(main).go_back()
	_press(main, KEY_G)
	_press(main, KEY_G)
	check(main.key_hints.letters.has("g"), "the letter stays after its use")
	main.settings.choose("hints", false)
	equal(main.key_hints.letters.size(), 0, "with no hints, no letter")
	_close(main)


func test_each_computer_has_the_power_of_its_room() -> void:
	var main: Main = _open()
	var computer: ComputerScene = main.scenes["computer"] as ComputerScene
	main.go("office")
	main.go("computer")
	main.state.breaker_on = false
	main.advance(0.0)
	main._refresh()
	check(not computer.is_dark(), "the breaker of the garage")
	main.state.breaker_on = true
	main.state.find_site(Site.OFFICE).breaker_on = false
	main._refresh()
	check(computer.is_dark(), "the main breaker of the office")
	var workshop: WorkshopScene = main.scenes["workshop"] as WorkshopScene
	var pc: String = "workshop/%d" % main.state.machine_at(1, 1).id
	main.go(pc)
	check(workshop.bench.problem.begins_with("The main breaker of the office is off."), workshop.bench.problem)
	main.go("garage")
	main.go("computer")
	check(not computer.is_dark(), "the computer of the garage has power")
	main.go(pc)
	equal(workshop.bench.problem, "", "and so has its bench")
	_close(main)


func test_the_task_bar_shows_the_place_that_draws_the_most_in_each_room() -> void:
	var main: Main = _open()
	var office: String = StatusBar.power_text(main.state.power_watts(Site.OFFICE), 30000.0)
	main.go("computer")
	equal(main.status_bar.number("power"), office, "on the PC of the garage")
	main.go("office")
	main.go("computer")
	equal(main.status_bar.number("power"), office, "on the PC of the office")
	var tip: String = main.status_bar.value_tip("power")
	check(tip.begins_with("Rack 1: ") and tip.contains("of 7,300 W"), tip)
	_close(main)


func test_the_whole_screen_of_the_office_takes_clicks() -> void:
	var main: Main = _open()
	var computer: ComputerScene = main.scenes["computer"] as ComputerScene
	computer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	computer.size = SIZE
	var note: Vector2 = GarageLayout.note_rect("computer", SIZE).get_center()
	check(not computer._has_point(note), "the note in the garage takes its own clicks")
	main.go("office")
	main.go("computer")
	check(computer._has_point(note), "the office has no note")
	_close(main)


func test_the_stage_shows_the_room_and_a_new_game_starts_in_the_garage() -> void:
	var main: Main = _open()
	main.scenes["garage"].set_anchors_preset(Control.PRESET_TOP_LEFT)
	main.scenes["garage"].size = SIZE
	main.go("office/%d" % main.state.machine_at(1, 1).id)
	equal([main.stage.place, main.stage.site_id], ["rack_1", Site.OFFICE], "the near view")
	main.go("computer")
	equal([main.stage.place, main.stage.site_id], ["computer", Site.OFFICE], "the computer of the office")
	main.play(main.make_game())
	equal([main.stage.place, main.stage.site_id] + _where(main), ["computer", Site.GARAGE, "computer", Site.GARAGE], "the new game")
	_close(main)


func test_too_many_watts_at_the_reset_pause_the_game() -> void:
	var main: Main = _open()
	main.go("office")
	main.set_speed(3)
	_office(main).overloaded.emit()
	equal(main.clock.index, 0, "the time stands")
	check(main.speed_sign.line().contains("too much power"), main.speed_sign.line())
	_close(main)
