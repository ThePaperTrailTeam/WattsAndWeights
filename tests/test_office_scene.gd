extends TestCase
## Tests of the office as a scene: its areas, its labels, its keys, its breakers, and the papers of a PC.

const SIZE: Vector2 = Vector2(1280.0, 720.0)


## An office with this many PCs, and the scene that shows it.
func _scene(pcs: int, racks: int = 1, card_watts: int = 120) -> OfficeScene:
	var s: GameState = GameState.create(Catalog.new(), 1)
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]:
		s.catalog.add(TestParts.make(type, {"gpu": {"watts": card_watts}, "psu": {"capacity_w": 20000}}.get(type, {})))
	s.catalog.add(TestParts.rack_case())
	s.open_office()
	for index: int in racks - 1:
		s.find_site(Site.OFFICE).racks.append(Site.Rack.new())
	for index: int in pcs:
		var build: PcBuild = PcBuild.new()
		for id: String in TestParts.ids(Site.OFFICE):
			build.place(s.catalog.find(id))
			s.inventory.append(id)
		equal(s.assemble(build, "PC %d" % (index + 1)), "", "a PC")
	var scene: OfficeScene = OfficeScene.new()
	scene.size = SIZE
	scene.bind(s)
	scene.enter()
	scene.refresh()
	return scene


func _shown(scene: OfficeScene) -> Array:
	return scene.spots.keys().filter(func(name: String) -> bool: return scene.spots[name].visible)


func _key(action: String) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = {"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "accept": KEY_ENTER}[action]
	event.pressed = true
	return event


func _paths(scene: OfficeScene) -> Array[String]:
	var paths: Array[String] = []
	scene.go_wanted.connect(func(path: String) -> void: paths.append(path))
	return paths


func test_the_full_room_has_an_area_for_each_thing_that_is_there() -> void:
	var scene: OfficeScene = _scene(0)
	check(not _shown(scene).has("rack_2"), "one rack: %s" % [_shown(scene)])
	equal(_shown(scene).size(), OfficeLayout.SPOTS.size() - 2, "all other things")
	equal(scene.spots["computer"].get_rect(), OfficeLayout.spot_rect("computer", SIZE), "at its place")
	scene._state.find_site(Site.OFFICE).racks.append(Site.Rack.new())
	scene.refresh()
	check(_shown(scene).has("rack_2"), "a new rack gets its area")
	scene.free()


func test_a_click_leads_to_the_place() -> void:
	var scene: OfficeScene = _scene(0)
	var paths: Array[String] = _paths(scene)
	for name: String in ["computer", "workshop", "garage"]:
		scene.spots[name].pressed.emit()
	equal(paths, ["computer", "workshop", "garage"] as Array[String], "the places")
	scene.spots["rack_1"].pressed.emit()
	equal([scene.rack, scene.view(), _shown(scene).size()], [1, "rack_1", 0], "a rack stays in the scene")
	scene.places[2].pressed.emit()
	equal(paths[-1], "workshop", "a free place leads to the workshop")
	scene.free()


func test_a_click_on_a_pc_opens_its_paper_and_the_steps_back_close_all() -> void:
	var scene: OfficeScene = _scene(2)
	scene.open("rack")
	equal(scene.places[1].get_rect(), OfficeLayout.cell_rect(0, 1, SIZE), "the area of the second place")
	scene.places[1].pressed.emit()
	var id: int = scene._state.machine_at(1, 2).id
	equal([scene.keys.visible, scene.keys.machine_id, scene.is_at(str(id))], [true, id, true], "the paper of the PC")
	check(not scene.places[0].visible, "no other place takes a click")
	check(scene.go_back() and not scene.keys.visible and scene.rack == 1, "back to the rack")
	check(scene.go_back() and scene.rack == 0, "back to the room")
	check(not scene.go_back(), "and no more")
	scene.free()


func test_a_topic_opens_a_rack_or_a_pc() -> void:
	var scene: OfficeScene = _scene(7, 2)
	var last: Machine = scene._state.machine_at(2, 1)
	scene.open(str(last.id))
	equal([scene.rack, scene.selected, scene.keys.machine_id], [2, 0, last.id], "the PC in the second rack")
	scene.enter()
	equal([scene.rack, scene.keys.visible], [0, false], "a new visit starts with the full room")
	scene.open("rack_2")
	check(scene.is_at("rack_2") and scene.is_at("rack") and not scene.is_at("rack_1"), "the second rack")
	scene.go_back()
	scene.open("rack")
	equal(scene.rack, 2, "the last rack")
	scene.open("rack_3")
	equal(scene.rack, 2, "a rack that is not there")
	scene.open("9999")
	equal(scene.keys.visible, false, "a PC that is not there")
	scene.free()


func test_the_labels_tell_the_state() -> void:
	var scene: OfficeScene = _scene(1)
	equal(scene.label_text().size(), 0, "no label with no pointer")
	scene.spots["rack_1"].mouse_entered.emit()
	equal(scene.label_text()[0], "Rack 1", "the rack")
	var watts: String = UiKit.count(roundi(scene._state.rack_watts(1)))
	check(scene.label_text()[1].begins_with("1 of 6 PCs") and scene.label_text()[1].contains(watts), scene.label_text()[1])
	scene.spots["computer"].mouse_entered.emit()
	equal(scene.label_text()[1], "On", "the computer")
	scene.note_text = "Buy a part."
	equal(scene.label_text()[1], "Buy a part.", "the text of the note")
	scene.spots["breaker"].mouse_entered.emit()
	check(scene.label_text()[1].ends_with("of 30,000 W"), scene.label_text()[1])
	scene._state.find_site(Site.OFFICE).racks[0].breaker_on = false
	check(scene.label_text()[1].begins_with("Tripped"), scene.label_text()[1])
	scene.spots["breaker"].mouse_exited.emit()
	equal(scene.label_text().size(), 0, "the pointer is away")
	scene.free()


func test_a_click_on_the_box_turns_each_breaker_on() -> void:
	var scene: OfficeScene = _scene(1, 2)
	var office: Site = scene._state.find_site(Site.OFFICE)
	var calls: Array[int] = [0]
	scene.overloaded.connect(func() -> void: calls[0] += 1)
	office.breaker_on = false
	office.racks[0].breaker_on = false
	scene._state.machines[0].is_on = false
	scene.spots["breaker"].pressed.emit()
	equal([office.breaker_on, office.racks[0].breaker_on, scene._state.machines[0].is_on], [true, true, true], "all on")
	equal(calls[0], 0, "the PC needs little power")
	scene.free()


func test_too_many_watts_tell_it_at_the_reset() -> void:
	var scene: OfficeScene = _scene(1, 1, 9000)
	var calls: Array[int] = [0]
	scene.overloaded.connect(func() -> void: calls[0] += 1)
	scene._state.machines[0].job = Machine.Job.RENT
	scene._state.find_site(Site.OFFICE).racks[0].breaker_on = false
	scene.reset_breakers()
	check(scene._state.rack_watts(1) > Site.RACK_LIMIT_W, "the test PC needs %d W" % roundi(scene._state.rack_watts(1)))
	equal(calls[0], 1, "one signal")
	scene.reset_breakers()
	equal(calls[0], 1, "a breaker that is on does nothing")
	scene.free()


func test_the_arrows_move_between_the_racks_and_their_places() -> void:
	var scene: OfficeScene = _scene(7, 2)
	scene.handle_key(_key("right"))
	equal([scene.rack, scene.label_text()[0]], [0, "Rack 2"], "the room marks the next rack")
	scene.handle_key(_key("accept"))
	equal(scene.rack, 2, "Return goes to it")
	scene.handle_key(_key("up"))
	equal([scene.selected, scene.label_text()[0]], [1, "Free place"], "up is the next place")
	scene.handle_key(_key("left"))
	equal([scene.rack, scene.selected, scene.label_text()[0]], [1, 1, "PC 2"], "the rack at the left, at the same height")
	scene.handle_key(_key("accept"))
	equal(scene.keys.machine_id, scene._state.machine_at(1, 2).id, "Return opens the paper")
	scene.free()


func test_the_papers_are_dark_with_no_light_in_the_office() -> void:
	var scene: OfficeScene = _scene(1)
	var light: Color = scene.keys.modulate
	scene._state.breaker_on = false
	scene.refresh()
	equal(scene.keys.modulate, light, "the breaker of the garage changes nothing")
	scene._state.find_site(Site.OFFICE).breaker_on = false
	scene.refresh()
	check(scene.keys.modulate.get_luminance() < light.get_luminance(), "the main breaker does")
	scene.free()


func test_the_view_of_the_stage_follows() -> void:
	var scene: OfficeScene = _scene(1)
	var stage: WorldStage = WorldStage.new()
	stage.size = SIZE
	stage.bind(scene._state)
	scene.stage = stage
	scene.open("rack")
	equal(stage.place, "garage", "only the game starts the way to the office")
	scene.enter()
	stage.go_to("office", true)
	scene.open("rack")
	equal(stage.place, "rack_1", "the near view")
	scene.go_back()
	equal(stage.place, "office", "and back")
	stage.free()
	scene.free()
