extends TestCase
## The blueprint: its boxes and wires follow the state, and a box leads to its program.


func test_the_office_has_its_own_boxes() -> void:
	var plan: BlueprintPlan = BlueprintPlan.of(_state(), Site.OFFICE)
	for id: String in ["street", "breaker", "rack_1", "room", "air", "switch", "line", "spare"]:
		check(plan.find(id) != null, id)
	for id: String in ["second", "generator", "water"]:
		check(plan.find(id) == null, id)
	equal(plan.find("rack_2").state, BlueprintPlan.State.NONE, "no second rack")


func test_no_box_stands_on_a_different_one() -> void:
	var plan: BlueprintPlan = BlueprintPlan.of(_state(), Site.HALL)
	var seen: Dictionary = {}
	for point: BlueprintPlan.Point in plan.points:
		check(not seen.has(point.id), point.id)
		seen[point.id] = true
		check(Rect2(Vector2.ZERO, BlueprintPlan.SIZE).encloses(point.box), "on the paper: " + point.id)
		for other: BlueprintPlan.Point in plan.points:
			check(other == point or not other.box.intersects(point.box), "%s on %s" % [point.id, other.id])


func test_a_cut_follows_the_generator_and_the_ups() -> void:
	var s: GameState = _state()
	var hall: Site = s.find_site(Site.HALL)
	hall.racks.append(Site.Rack.new())
	hall.rack(2).has_ups = true
	hall.rack(2).ups_wh = Site.UPS_WH
	check(BlueprintPlan.of(s, Site.HALL).find("street").fails.contains("Rack 1 stops"), "one bare rack")
	hall.cut_until = s.hour + 3
	var plan: BlueprintPlan = BlueprintPlan.of(s, Site.HALL)
	equal(plan.find("street").state, BlueprintPlan.State.BAD, "street")
	equal(plan.find("rack_1").state, BlueprintPlan.State.BAD, "no UPS")
	equal(plan.find("rack_2").note, "On battery", "UPS")
	equal(_live(plan, BlueprintPlan.Layer.POWER), 0, "no power in the wires")
	hall.power.has_generator = true
	hall.power.is_running = true
	plan = BlueprintPlan.of(s, Site.HALL)
	equal(plan.find("generator").line, "Runs", "generator")
	equal(plan.find("rack_1").state, BlueprintPlan.State.GOOD, "fed again")
	equal(_live(plan, BlueprintPlan.Layer.POWER), 3, "the generator and two racks")


func test_the_second_line_is_in_use_when_the_first_is_dead() -> void:
	var s: GameState = _state()
	var power: HallPower = s.hall_power()
	power.has_line = true
	equal(BlueprintPlan.of(s, Site.HALL).find("second").line, "Ready", "waits")
	power.line_out_until = s.hour + 3
	var plan: BlueprintPlan = BlueprintPlan.of(s, Site.HALL)
	equal(plan.find("second").line, "In use", "feeds")
	equal(plan.find("street").state, BlueprintPlan.State.BAD, "dead street")


func test_a_leak_and_an_outage_show() -> void:
	var s: GameState = _state()
	s.hall_power().has_water = true
	check(_live(BlueprintPlan.of(s, Site.HALL), BlueprintPlan.Layer.COOLING) > 0, "water runs")
	s.hall_power().leak_until = s.hour + 3
	s.internet.out_until = s.hour + 3
	var plan: BlueprintPlan = BlueprintPlan.of(s, Site.HALL)
	equal(plan.find("water").line, "Leak", "leak")
	equal(_live(plan, BlueprintPlan.Layer.COOLING), 0, "no water")
	equal(plan.find("line").state, BlueprintPlan.State.BAD, "internet")


func test_the_program_shows_a_box_and_goes_to_it() -> void:
	var app: BlueprintApp = BlueprintApp.new()
	var went: Array[String] = []
	app.go_wanted.connect(func(path: String) -> void: went.append(path))
	app.bind(_state())
	app.sheet.pick("water")
	equal(app.name_label.text, "Water cooling: Not built", "name")
	app.button.pressed.emit()
	equal(went, ["computer/power/water"] as Array[String], "the way")
	app.show_place(Site.OFFICE)
	equal(app.sheet.selected, "street", "the office has no water")
	equal(app.tabs.current_tab, 0, "tab")
	check(not app.button.visible, "the player cannot change the street of the office")
	app.show_layer(BlueprintPlan.Layer.COOLING)
	check(not app.layer_buttons[BlueprintSheet.ALL].button_pressed, "only one layer")
	check(app.sheet._is_dim(BlueprintPlan.Layer.POWER), "power is dim")
	check(not app.sheet._is_dim(BlueprintPlan.Layer.RACK), "racks are not")
	app.free()


func test_the_arrow_keys_reach_each_box() -> void:
	var sheet: BlueprintSheet = BlueprintSheet.new()
	sheet.show_plan(BlueprintPlan.of(_state(), Site.HALL))
	var seen: Dictionary = {"street": true}
	var open: Array[String] = ["street"]
	while not open.is_empty():
		var from: String = open.pop_back()
		for way: Vector2 in BlueprintSheet.WAYS.values():
			sheet.selected = from
			sheet._move(way)
			if not seen.has(sheet.selected):
				seen[sheet.selected] = true
				open.append(sheet.selected)
	equal(seen.size(), sheet.plan.points.size(), "each box")
	sheet.free()


func _live(plan: BlueprintPlan, layer: BlueprintPlan.Layer) -> int:
	return plan.wires.filter(func(wire: BlueprintPlan.Wire) -> bool: return wire.layer == layer and wire.is_live).size()


func _state() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	TestParts.no_events(s)
	s.open_office()
	s.open_hall()
	return s
