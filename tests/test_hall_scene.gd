extends TestCase
## Tests of the hall as a scene: its areas, its labels, its keys, its breakers, and its control room.

const SIZE: Vector2 = Vector2(1280.0, 720.0)


## A hall with this many servers, and the scene that shows it.
func _scene(servers: int, racks: int = 1, card_watts: int = 120) -> HallScene:
	var s: GameState = GameState.create(Catalog.new(), 1)
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]:
		s.catalog.add(TestParts.make(type, {"gpu": {"watts": card_watts}, "psu": {"capacity_w": 20000}}.get(type, {})))
	s.catalog.add(TestParts.rack_case())
	s.open_office()
	s.open_hall()
	for index: int in racks - 1:
		s.find_site(Site.HALL).racks.append(Site.Rack.new())
	for index: int in servers:
		_add(s, "S %d" % (index + 1), Site.HALL)
	var scene: HallScene = HallScene.new()
	scene.size = SIZE
	scene.bind(s)
	scene.enter()
	scene.refresh()
	return scene


func _add(s: GameState, name: String, site_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, name, site_id), "", "a server")


func _shown(scene: HallScene) -> Array:
	return scene.spots.keys().filter(func(name: String) -> bool: return scene.spots[name].visible)


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


func _paths(scene: HallScene) -> Array[String]:
	var paths: Array[String] = []
	scene.go_wanted.connect(func(path: String) -> void: paths.append(path))
	return paths


func test_the_full_hall_has_an_area_for_each_thing_that_is_there() -> void:
	var scene: HallScene = _scene(0, 3)
	var shown: Array = _shown(scene)
	shown.sort()
	equal(shown, ["breaker", "control", "hall_1", "hall_2", "hall_3", "office", "workshop"], "three racks and the other things")
	for name: String in shown:
		equal(scene.spots[name].get_rect(), HallLayout.spot_rect(name, SIZE), "%s at its place" % name)
	scene.free()


func test_a_click_leads_to_the_place() -> void:
	var scene: HallScene = _scene(0, 2)
	var paths: Array[String] = _paths(scene)
	for name: String in ["workshop", "office"]:
		scene.spots[name].pressed.emit()
	equal(paths, ["workshop", "office"] as Array[String], "the places")
	scene.spots["hall_2"].pressed.emit()
	equal([scene.rack, scene.view(), _shown(scene).size(), scene.places.size()], [2, "hall_2", 0, 4], "a rack stays in the scene")
	scene.places[2].pressed.emit()
	equal(paths[-1], "workshop", "a free place leads to the workshop")
	scene.free()


func test_the_control_room_has_its_own_things() -> void:
	var scene: HallScene = _scene(1)
	var paths: Array[String] = _paths(scene)
	scene.spots["control"].pressed.emit()
	equal([scene.view(), scene.is_at("control"), _shown(scene)], ["control", true, ["hall", "computer"]], "the PC and the window")
	equal(scene.spots["computer"].get_rect(), HallLayout.spot_rect("computer", SIZE), "the PC at its place")
	scene.spots["computer"].pressed.emit()
	equal(paths, ["computer"] as Array[String], "a click on the PC")
	check(not scene.handle_key(_key(KEY_LEFT)), "no rack to select")
	check(scene.handle_key(_key(KEY_ENTER)) and paths.size() == 2, "Return goes to the PC too")
	scene.spots["hall"].pressed.emit()
	equal([scene.view(), scene.is_at("control")], ["hall", false], "a click on the window leads to the hall")
	scene.open("control")
	check(scene.go_back() and scene.view() == "hall", "so does the step back")
	check(not scene.go_back(), "and no more")
	scene.open("control")
	scene.open("hall_1")
	equal([scene.view(), scene.is_control], ["hall_1", false], "a rack is not in the control room")
	scene.free()


func test_a_visit_can_start_in_the_control_room() -> void:
	var scene: HallScene = _scene(0)
	scene.starts_in_control = true
	scene.enter()
	equal(scene.view(), "control", "from the computer")
	scene.enter()
	equal(scene.view(), "hall", "the next visit starts in the hall")
	scene.free()


func test_a_click_on_a_server_opens_its_paper_and_the_steps_back_close_all() -> void:
	var scene: HallScene = _scene(6, 2)
	var last: Machine = scene._state.machine_at(2, 2, Site.HALL)
	scene.open("hall_2")
	equal(scene.places[1].get_rect(), HallLayout.cell_rect(1, 1, SIZE), "the area of the second place")
	scene.places[1].pressed.emit()
	equal([scene.keys.visible, scene.keys.machine_id, scene.is_at(str(last.id))], [true, last.id, true], "the paper of the server")
	check(scene.go_back() and scene.view() == "hall_2", "back to the rack")
	check(scene.go_back() and scene.view() == "hall", "back to the hall")
	scene.open("control")
	scene.open(str(last.id))
	equal([scene.view(), scene.keys.machine_id], ["hall_2", last.id], "a path leads to the server from each view")
	scene.free()


func test_the_scene_knows_only_the_servers_of_the_hall() -> void:
	var scene: HallScene = _scene(0)
	_add(scene._state, "Box", Site.OFFICE)
	var id: int = scene._state.machines[-1].id
	scene.open(str(id))
	equal(scene.view(), "hall", "a PC of the office is not here")
	scene.open("rack")
	equal([scene.rack, scene.selected_machine()], [1, null], "the place 1 of the hall is free")
	scene.free()


func test_the_labels_tell_the_state() -> void:
	var scene: HallScene = _scene(1)
	equal(scene.label_text().size(), 0, "no label with no pointer")
	scene.spots["hall_1"].mouse_entered.emit()
	var watts: String = UiKit.count(roundi(scene._state.rack_watts(1, Site.HALL)))
	equal(Array(scene.label_text()), ["Rack 1", "1 of 4 servers  %s of 7,360 W" % watts], "the rack")
	scene.spots["breaker"].mouse_entered.emit()
	check(scene.label_text()[1].ends_with("of 50,000 W"), scene.label_text()[1])
	scene._state.find_site(Site.HALL).racks[0].breaker_on = false
	check(scene.label_text()[1].begins_with("Tripped"), scene.label_text()[1])
	for name: String in HallScene.NAMES:
		scene.spots[name].mouse_entered.emit()
		equal(scene.label_text()[0], HallScene.NAMES[name], "the name of %s" % name)
	scene.open("rack")
	scene.places[0].mouse_entered.emit()
	equal(scene.label_text()[0], "S 1", "a server")
	scene.places[1].mouse_entered.emit()
	equal(Array(scene.label_text()), ["Free place", "Build a server in the workshop"], "a free place")
	scene.free()


func test_a_place_that_waits_for_a_copy_tells_its_day() -> void:
	var scene: HallScene = _scene(1)
	var s: GameState = scene._state
	# The test case is on sale from day 31.
	s.hour = 40 * 24
	s.cash = 1000000.0
	equal(s.save_plan(s.machines[0].build, "Bertha"), "", "a plan")
	equal(s.order_copies(s.plan_book.plans[0].id, 2), "", "an order")
	var order: CopyOrder = s.plan_book.orders[0]
	scene.open("rack")
	scene.places[2].mouse_entered.emit()
	equal(Array(scene.label_text()), [order.name_of(1), "Ordered. It comes on day %d." % (order.hour / 24 + 1)], "the second copy")
	var paths: Array[String] = _paths(scene)
	scene.places[2].pressed.emit()
	equal(paths, ["computer/plans"] as Array[String], "the way of an ordered place")
	scene.open("rack")
	scene.places[3].pressed.emit()
	equal(paths[-1], "workshop", "the way of a free place")
	scene.free()


func test_a_click_on_the_box_turns_each_breaker_of_the_hall_on() -> void:
	var scene: HallScene = _scene(1, 2)
	var hall: Site = scene._state.find_site(Site.HALL)
	var office: Site = scene._state.find_site(Site.OFFICE)
	var calls: Array[int] = [0]
	scene.overloaded.connect(func() -> void: calls[0] += 1)
	hall.breaker_on = false
	hall.racks[1].breaker_on = false
	office.breaker_on = false
	scene.spots["breaker"].pressed.emit()
	equal([hall.breaker_on, hall.racks[1].breaker_on, office.breaker_on], [true, true, false], "the hall only")
	equal(calls[0], 0, "the server needs little power")
	scene.free()


func test_too_many_watts_tell_it_at_the_reset() -> void:
	var scene: HallScene = _scene(1, 1, 9000)
	var calls: Array[int] = [0]
	scene.overloaded.connect(func() -> void: calls[0] += 1)
	scene._state.machines[0].job = Machine.Job.RENT
	scene._state.find_site(Site.HALL).racks[0].breaker_on = false
	scene.reset_breakers()
	equal(calls[0], 1, "one signal")
	scene.free()


func test_the_arrows_move_between_the_racks_and_their_places() -> void:
	var scene: HallScene = _scene(5, 2)
	scene.handle_key(_key(KEY_RIGHT))
	equal([scene.rack, scene.label_text()[0]], [0, "Rack 2"], "the hall marks the next rack")
	scene.handle_key(_key(KEY_ENTER))
	scene.handle_key(_key(KEY_UP))
	equal([scene.rack, scene.selected, scene.label_text()[0]], [2, 1, "Free place"], "up is the next place")
	scene.handle_key(_key(KEY_LEFT))
	equal([scene.rack, scene.label_text()[0]], [1, "S 2"], "the rack at the left")
	scene.free()


func test_the_view_of_the_stage_follows() -> void:
	var scene: HallScene = _scene(1)
	var stage: WorldStage = WorldStage.new()
	stage.size = SIZE
	stage.bind(scene._state)
	scene.stage = stage
	scene.open("control")
	equal(stage.place, "garage", "only the game starts the way to the hall")
	scene.enter()
	stage.go_to("hall", true)
	scene.open("rack")
	equal(stage.place, "hall_1", "the near view")
	scene.open("control")
	equal(stage.place, "control", "the control room")
	scene.go_back()
	equal(stage.place, "hall", "and back")
	stage.free()
	scene.free()
