extends TestCase
## The processor, the memory, and the drives of a PC limit the work of its cards.


## A garage with one PC. A list of changes adds one part for each entry.
func _state(changes: Dictionary = {}) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1)
	_add(s, changes)
	return s


func _add(s: GameState, changes: Dictionary = {}) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		var list: Array = changes[type] if changes.get(type) is Array else [changes.get(type, {})]
		for index: int in list.size():
			var values: Dictionary = (list[index] as Dictionary).duplicate()
			values["id"] = "%s_%d_%d" % [type, s.machines.size(), index]
			var part: Part = TestParts.make(type, values)
			s.catalog.add(part)
			s.inventory.append(part.id)
			equal(build.place(part), null, "place %s" % part.id)
	equal(s.assemble(build, "Rig"), "", "assemble")
	return s.machines[-1]


## The cores and the cards with this speed in training.
func _speeds(cores: int, tflops: float) -> Dictionary:
	return {"cpu": {"cores": cores}, "gpu": {"tflops": tflops * 2.0, "efficiency": 0.5}}


func test_the_cores_limit_the_speed_for_work() -> void:
	var fed: float = 4.0 * ModelMath.TFLOPS_FOR_CORE
	for row: Array in [[fed - 0.1, fed - 0.1], [fed, fed], [fed + 0.1, fed]]:
		var m: Machine = _state(_speeds(4, row[0])).machines[0]
		near(m.speed_tflops, row[0], 1e-9, "the cards")
		near(m.fed_tflops, fed, 1e-9, "the processor")
		near(m.work_tflops(), row[1], 1e-9, "the work of cards with %s" % row[0])


func test_more_cores_than_the_cards_need_give_nothing() -> void:
	near(_state(_speeds(64, 3.0)).machines[0].work_tflops(), 3.0, 1e-9, "the speed of the cards")


func test_a_run_takes_the_speed_that_the_processor_feeds() -> void:
	var s: GameState = _state(_speeds(4, 9.0))
	equal(s.start_training(1, "Kevin", 0.1, 2.0), "", "start")
	near(s.runs[0].total_hours, ModelMath.train_hours(0.1, 2.0, 4.0 * ModelMath.TFLOPS_FOR_CORE), 1e-9, "the hours")


func test_a_rental_pays_for_the_speed_that_the_processor_feeds() -> void:
	var s: GameState = _state(_speeds(4, 9.0))
	equal(s.rent_out(1), "", "rent out")
	var hour: float = Market.rent(4.0 * ModelMath.TFLOPS_FOR_CORE)
	near(s.rent_per_hour(), hour, 1e-12, "the rent")
	near(MoneyReport.machine_lines(s)[0].income, hour * 24.0, 1e-9, "the report")


func test_the_cores_do_not_limit_the_users() -> void:
	var users: Array[float] = []
	for cores: int in [1, 64]:
		var s: GameState = _state(_speeds(cores, 9.0))
		_release(s, 0.1)
		equal(s.serve(1), "", "serve")
		users.append(s.capacity())
	equal(users[0], users[1], "the same users")


func _release(s: GameState, params_b: float) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Kevin"
	model.params_b = params_b
	model.tokens_b = 2.0
	model.quality = 10.0
	s.models.append(model)
	equal(s.release(model.id), "", "release")
	return model


## The customer looks only at the cards.
func test_a_customer_does_not_ask_for_cores() -> void:
	var s: GameState = _state(_speeds(1, 9.0))
	s.repair = RepairJob.new()
	s.repair.min_tflops = 9.0
	s.repair.min_vram_gb = 1.0
	equal(s._wish_problem(s.machines[0].build), "", "the cards are enough")


func test_the_first_pc_has_no_limit() -> void:
	var s: GameState = _state()
	var m: Machine = s.machines[0]
	equal(m.work_tflops(), m.speed_tflops, "the full speed of the card")
	var first: Vector2 = TrainForm.first_values(m, TrainForm.FIRST_HOURS)
	equal(s.start_training(1, "Kevin", first.x, first.y), "", "the first run")
