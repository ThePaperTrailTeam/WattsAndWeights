extends TestCase
## The bench must be right about the rack, so these tests also run each PC in the game.

const PAST: String = "2019-01-01"
const CARD_WATTS: Array[float] = [120.0, 250.0, 400.0, 460.0, 480.0, 600.0]


func test_a_good_pc_has_no_issue() -> void:
	equal(_codes(BenchTest.run(_build(120.0, 450.0), 20.0)), [] as Array[String], "no issue")


func test_a_weak_supply() -> void:
	var issues: Array[BuildIssue] = BenchTest.run(_build(120.0, 200.0), 20.0)
	equal(_codes(issues), ["supply_too_small"] as Array[String], "code")
	check(not issues[0].blocks, "the PC can still go to the rack")
	equal(issues[0].slot, "psu", "slot")
	check(issues[0].message.contains("200") and issues[0].message.contains("275"),
			"both numbers: " + issues[0].message)


func test_a_supply_with_exactly_the_load_is_good() -> void:
	equal(BenchTest.run(_build(120.0, 275.0), 20.0).size(), 0, "275 W of 275 W")


## 605 W make the garage 4.84 C warmer, and the PC is 61.275 C above the garage.
func test_a_hot_card() -> void:
	var issues: Array[BuildIssue] = BenchTest.run(_build(450.0, 1000.0), 20.0)
	equal(_codes(issues), ["too_hot"] as Array[String], "code")
	check(not issues[0].blocks, "the PC can still go to the rack")
	equal(issues[0].slot, "gpu", "slot")
	check(issues[0].message.contains("87 °C"), "the temperature: " + issues[0].message)
	check(issues[0].message.contains("84 percent"), "the speed: " + issues[0].message)


func test_a_warm_garage_makes_the_same_pc_hot() -> void:
	var build: PcBuild = _build(120.0, 450.0)
	equal(BenchTest.run(build, 30.0).size(), 0, "30 C")
	equal(_codes(BenchTest.run(build, 40.0)), ["too_hot"] as Array[String], "40 C")


## A PC with a weak supply turns off before it gets hot.
func test_a_weak_supply_hides_the_heat() -> void:
	equal(_codes(BenchTest.run(_build(600.0, 200.0), 20.0)), ["supply_too_small"] as Array[String],
			"one issue")


## A PC with no card gets no job, so it never works hard.
func test_a_pc_with_no_card_has_no_issue() -> void:
	var build: PcBuild = _build(120.0, 100.0)
	build.remove("gpu", 0)
	equal(BenchTest.run(build, 45.0).size(), 0, "no issue")


func test_a_pc_that_cannot_start_does_not_pass() -> void:
	var build: PcBuild = _build(120.0, 450.0)
	build.remove("cpu", 0)
	equal(_codes(BenchTest.run(build, 20.0)), ["missing_cpu"] as Array[String], "code")


## Each PC goes from the bench to a garage in which another PC works.
func test_the_result_is_true_in_the_rack() -> void:
	var seen: Dictionary[String, bool] = {}
	for other_watts: float in [0.0, 1500.0, 2300.0]:
		for card_watts: float in CARD_WATTS:
			for capacity: float in [300.0, 5000.0]:
				var s: GameState = _garage(other_watts)
				var build: PcBuild = _build(card_watts, capacity)
				var codes: Array[String] = _codes(BenchTest.run(build, s.temperature()))
				var m: Machine = _add(s, build)
				equal(s.serve(m.id), "", "serve")
				var place: String = "%d W next to %d W" % [m.load_watts, other_watts]
				equal(not m.is_on, codes.has("supply_too_small"), place + ": supply")
				var speed: float = RoomPower.speed_factor(m.temperature(s.temperature()))
				equal(speed < 1.0, codes.has("too_hot"), place + ": heat")
				seen["ok" if codes.is_empty() else codes[0]] = true
	equal(seen.size(), 3, "the PCs show each result")


func _codes(issues: Array[BuildIssue]) -> Array[String]:
	var codes: Array[String] = []
	for issue: BuildIssue in issues:
		codes.append(issue.code)
	return codes


## The other parts use 155 W.
func _build(card_watts: float, capacity: float) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		var changes: Dictionary = {"launch": PAST}
		if type == "gpu":
			changes.merge({"id": "gpu_%d" % card_watts, "watts": card_watts})
		elif type == "psu":
			changes.merge({"id": "psu_%d" % capacity, "capacity_w": capacity})
		equal(build.place(TestParts.make(type, changes)), null, "place " + type)
	return build


## A garage with a model on sale and one PC that serves it with this load.
func _garage(watts: float) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1)
	var model: AiModel = AiModel.new()
	model.id = 1000
	model.name = "Model"
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = 10.0
	s.models.append(model)
	equal(s.release(1000), "", "release")
	if watts > 0.0:
		equal(s.serve(_add(s, _build(watts - 155.0, 9000.0)).id), "", "serve")
		near(s.power_watts(), watts, 0.0001, "the load of the garage")
	return s


func _add(s: GameState, build: PcBuild) -> Machine:
	for part: Part in build.all_parts():
		if s.catalog.find(part.id) == null:
			s.catalog.add(part)
		s.inventory.append(part.id)
	equal(s.assemble(build, "Rig"), "", "assemble")
	return s.machines.back()
