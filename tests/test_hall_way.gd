extends TestCase
## Tests of the hall in the full game: the ways inside it, and that no way of the player leads to it.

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


## The move to the hall comes later. Until then, no key, no letter, and no thing of a room leads there.
func test_nothing_in_the_other_rooms_leads_to_the_hall() -> void:
	var main: Main = _open()
	for room: String in ["garage", "office"]:
		for start: String in [room, "computer", "workshop", "rack"]:
			for way: String in Main.WAYS:
				main.go(room)
				main.take_way(start)
				main.take_way(way)
				check(main.scene_name != "hall" and main.site_id != Site.HALL, "%s, %s, %s" % [room, start, way])
	check(not Main.WAYS.has("hall") and not KeyHints.SCENES.has("hall"), "no key and no letter")
	check(not (main.scenes["office"] as OfficeScene).spots.has("hall"), "no thing of the office")
	for note: String in Main.NOTES:
		check(not str(Main.NOTES[note][2]).begins_with("hall"), "no way on the note %s" % note)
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
	equal([main.key_hints.letters, main.key_hints.word("g")], [["a", "w", "d", "g"] as Array[String], "Office"], "the hall")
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
