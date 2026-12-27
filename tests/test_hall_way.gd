extends TestCase
## Tests of the hall in the full game: the ways between the three places, and the ways inside the hall.

const SCENE: String = "res://ui/main.tscn"
const SIZE: Vector2 = Vector2(1280.0, 720.0)

static var SAVES: String = "user://test_hall_way_%d" % OS.get_process_id()


func _open(has_hall: bool = true) -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]:
		catalog.add(TestParts.make(type))
	catalog.add(TestParts.rack_case())
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.state.open_office()
	_add(main.state, Site.OFFICE)
	if has_hall:
		main.state.open_hall()
		_add(main.state, Site.HALL)
	main.scenes["garage"].set_anchors_preset(Control.PRESET_TOP_LEFT)
	main.scenes["garage"].size = SIZE
	main.advance(0.0)
	return main


func _add(s: GameState, site_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "PC %d" % (s.machines.size() + 1), site_id), "", "a PC")


func _close(main: Main) -> void:
	main.free()
	remove_folder(SAVES)


func _press(main: Main, code: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	main.handle_key(event, false)


func _hall(main: Main) -> HallScene:
	return main.scenes["hall"] as HallScene


## The open scene, the room, and the place of the stage.
func _where(main: Main) -> Array:
	return [main.scene_name, main.site_id, main.stage.place]


func test_a_company_with_no_hall_cannot_go_there() -> void:
	var main: Main = _open(false)
	for path: String in ["hall", "hall/control", "hall/hall_1", "hall/1"]:
		main.go(path)
		equal([main.scene_name, main.site_id, main.stage.hall], ["computer", Site.GARAGE, null], "no way to %s" % path)
	_close(main)


func test_without_a_hall_its_key_does_nothing() -> void:
	var main: Main = _open(false)
	for room: String in ["garage", "office"]:
		main.go(room)
		_press(main, KEY_H)
		equal(main.scene_name, room, "no way from the %s" % room)
		check(not main.key_hints.letters.has("h"), "and no letter")
	_close(main)


func test_g_and_h_lead_to_the_two_other_places() -> void:
	var main: Main = _open()
	var want: Dictionary[String, Array] = {
		"garage": ["office", "hall"], "office": ["garage", "hall"], "hall": ["office", "garage"]}
	for room: String in want:
		for index: int in 2:
			var letter: String = ["g", "h"][index]
			main.go(room)
			check(main.key_hints.letters.has(letter), "%s in the %s" % [letter, room])
			equal(main.key_hints.word(letter).to_lower(), want[room][index], "the word of %s in the %s" % [letter, room])
			_press(main, [KEY_G, KEY_H][index])
			equal(main.scene_name, want[room][index], "the key %s in the %s" % [letter, room])
			main.go(room)
			main.key_hints.keys[letter].pressed.emit()
			equal(main.scene_name, want[room][index], "a click on %s in the %s" % [letter, room])
	_close(main)


## The events of the office and of the hall are the same. The words and the ways are not.
func test_the_messages_of_a_place_lead_to_this_place() -> void:
	var main: Main = _open()
	main.go("garage")
	for site_id: String in [Site.OFFICE, Site.HALL]:
		var id: int = main.state.machine_at(1, 1, site_id).id
		for want: Array in [
				[{"type": "office_tripped", "rack": 0, "watts": 9, "limit": 8}, "The main breaker of the %s tripped." % site_id, site_id],
				[{"type": "power_cut", "hours": 5, "until": "09:00"}, "Power cut in the %s until 09:00." % site_id, site_id],
				[{"type": "power_back"}, "The %s has power again." % site_id, site_id],
				[{"type": "ups_empty", "rack": 1}, "The UPS of rack 1 is empty.", site_id],
				[{"type": "pc_fault", "machine": "PC 1", "machine_id": id, "part": "Fan"}, "PC 1 has a dead part.", "%s/%d" % [site_id, id]]]:
			var event: Dictionary = want[0]
			if event["type"] != "pc_fault":
				event["site"] = site_id
			main.state.happened.emit(event)
			equal([main.guide.text(), main.guide.path], [want[1], want[2]], "%s in the %s" % [event["type"], site_id])
			if event["type"] != "pc_fault":
				equal(main.guide.action(), "Go to the %s" % site_id, "the words of the way")
	main.state.happened.emit({"type": "copies_here", "site": Site.HALL, "name": "Box", "count": 4, "rack": 1, "machine_ids": [] as Array[int]})
	equal([main.guide.text(), main.guide.path], ["New servers in the hall: 4.", Site.HALL], "an order of copies")
	equal(main.guide.action(), "Go to the hall", "the words of the way of the order")
	_close(main)


func test_the_keys_of_the_hall_stay_in_the_hall() -> void:
	var main: Main = _open()
	main.go("hall")
	equal(_where(main), ["hall", Site.HALL, "hall"], "the hall")
	_press(main, KEY_A)
	equal(_where(main), ["computer", Site.HALL, "computer"], "the computer of the control room")
	_press(main, KEY_S)
	equal(_where(main), ["hall", Site.HALL, "control"], "one step back is the control room")
	_press(main, KEY_S)
	equal(_where(main), ["hall", Site.HALL, "hall"], "and then the hall")
	_press(main, KEY_D)
	equal(_where(main), ["workshop", Site.HALL, "workshop"], "the bench of the hall")
	_press(main, KEY_S)
	equal(_where(main), ["hall", Site.HALL, "hall"], "the bench is not in the control room")
	_press(main, KEY_W)
	equal(_where(main), ["hall", Site.HALL, "hall_1"], "the first rack")
	_press(main, KEY_G)
	equal(_where(main), ["office", Site.OFFICE, "office"], "the way to the office")
	_press(main, KEY_H)
	_press(main, KEY_A)
	_press(main, KEY_H)
	equal(_where(main), ["garage", Site.GARAGE, "garage"], "the way to the garage, also from the computer")
	_close(main)


func test_a_path_goes_to_a_server_and_to_the_control_room() -> void:
	var main: Main = _open()
	var id: int = main.state.machine_at(1, 1, Site.HALL).id
	main.go("hall/%d" % id)
	equal(_where(main) + [_hall(main).keys.machine_id], ["hall", Site.HALL, "hall_1", id], "the paper of a server")
	check(main.is_at("hall/%d" % id), "the game knows the place")
	main.go("hall/control")
	equal(_where(main), ["hall", Site.HALL, "control"], "the control room")
	main.go("computer/mail")
	main.go("hall/hall_1")
	equal(_where(main), ["hall", Site.HALL, "hall_1"], "from the computer to a rack")
	_close(main)


func test_the_letters_and_esc_follow_the_view() -> void:
	var main: Main = _open()
	main.go("hall")
	equal([main.key_hints.letters, main.key_hints.word("g")], [["a", "w", "d", "g", "h"] as Array[String], "Office"], "the hall")
	_hall(main).open("control")
	equal(main.key_hints.letters, ["s"] as Array[String], "the control room has only the way back")
	main.press_escape()
	equal([_hall(main).view(), main.menu.is_open()], ["hall", false], "Esc is the way back too")
	main.press_escape()
	check(main.menu.is_open(), "and then the menu")
	_close(main)


func test_the_computer_has_the_power_of_the_hall() -> void:
	var main: Main = _open()
	var computer: ComputerScene = main.scenes["computer"] as ComputerScene
	main.go("hall")
	main.go("computer")
	main.state.find_site(Site.OFFICE).breaker_on = false
	main._refresh()
	check(not computer.is_dark(), "the main breaker of the office")
	main.state.find_site(Site.HALL).breaker_on = false
	main._refresh()
	check(computer.is_dark(), "the main breaker of the hall")
	_close(main)


func test_a_new_game_leaves_the_hall() -> void:
	var main: Main = _open()
	main.go("hall/control")
	main.play(main.make_game())
	equal(_where(main), ["computer", Site.GARAGE, "computer"], "the garage")
	_close(main)
