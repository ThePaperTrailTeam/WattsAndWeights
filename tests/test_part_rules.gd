extends TestCase
## The processor, the memory, and the drives of a PC limit the work of its cards.

## The gigabytes of PC memory for each gigabyte of card memory.
const PC: float = ModelMath.PC_GB_FOR_CARD_GB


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


func test_a_fast_card_for_a_server_needs_only_some_cores() -> void:
	var limit: float = ModelMath.SERVER_CARD_TFLOPS
	var cores: int = ModelMath.cores_for(limit)
	var make: Callable = func(count: int, tflops: float, fans: int) -> Machine:
		var m: Machine = Machine.new()
		var build: PcBuild = PcBuild.new()
		build.place(TestParts.make("cpu", {"cores": count}))
		build.place(TestParts.make("gpu", {"tflops": tflops, "efficiency": 1.0, "fans": fans}))
		m.build = build
		return m
	near((make.call(cores, limit * 3.0, 0) as Machine).work_tflops(), limit * 3.0, 1e-9, "all of a fast card")
	near((make.call(cores / 2, limit * 3.0, 0) as Machine).work_tflops(), limit * 1.5, 1e-9, "half of the cores, half of the speed")
	near((make.call(4, limit * 0.5, 0) as Machine).fed_tflops, ModelMath.fed_tflops(4), 1e-9, "a slow card has the old rule")
	near((make.call(cores, limit * 3.0, 2) as Machine).work_tflops(), limit, 1e-9, "a card with fans has the old rule")
	equal(ModelMath.cores_for((make.call(4, limit * 3.0, 0) as Machine).asked_tflops), cores, "the cores that it needs")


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
	equal(RepairRules._wish_problem(s, s.machines[0].build), "", "the cards are enough")


func test_the_first_pc_has_no_limit() -> void:
	var s: GameState = _state()
	var m: Machine = s.machines[0]
	equal(m.work_tflops(), m.speed_tflops, "the full speed of the card")
	var first: Vector2 = TrainForm.first_values(m, TrainForm.FIRST_HOURS)
	equal(s.start_training(1, "Kevin", first.x, first.y), "", "the first run")


## A PC with this memory on its cards, and with PC memory that feeds `fed_gb` of card memory.
func _memories(card_gb: float, fed_gb: float) -> Dictionary:
	return {"gpu": {"vram_gb": card_gb}, "memory": {"size_gb": fed_gb * PC}}


func test_the_pc_memory_limits_the_card_memory() -> void:
	for row: Array in [[23.0, 23.0], [24.0, 24.0], [32.0, 24.0]]:
		var m: Machine = _state(_memories(24.0, row[0])).machines[0]
		equal([m.memory_gb, m.pc_memory_gb], [24.0, row[0] * PC], "the two memories")
		equal(m.usable_memory_gb(), row[1], "for models with PC memory for %s GB" % row[0])


func test_a_kit_of_16_gb_feeds_8_gb_of_the_cards() -> void:
	var m: Machine = _state({"gpu": {"vram_gb": 24}, "memory": {"size_gb": 16}}).machines[0]
	equal(m.usable_memory_gb(), 8.0, "2 GB in the PC for each GB on the cards")


func test_two_kits_and_two_cards_add_up() -> void:
	var m: Machine = _state({
		"gpu": [{"vram_gb": 24}, {"vram_gb": 24}],
		"memory": [{"size_gb": 16.0 * PC}, {"size_gb": 24.0 * PC}]}).machines[0]
	equal([m.memory_gb, m.pc_memory_gb, m.usable_memory_gb()], [48.0, 40.0 * PC, 40.0], "the smaller sum")


## 1 billion parameters need 19.2 GB for the training.
func test_a_run_needs_the_memory_in_the_cards_and_in_the_pc() -> void:
	var pc_need: String = "Kevin needs %.1f GB of PC memory to train, but Rig has %.1f GB." % [19.2 * PC, 19.1 * PC]
	for row: Array in [[24.0, 19.2, ""], [19.2, 24.0, ""], [24.0, 19.1, pc_need],
			[19.1, 24.0, "Kevin needs 19.2 GB of card memory to train, but Rig has 19.1 GB."]]:
		equal(_state(_memories(row[0], row[1])).training_problem(1, "Kevin", 1.0, 2.0), row[2],
				"%s GB on the cards, and PC memory for %s GB" % [row[0], row[1]])
	equal(_state(_memories(6.0, 16.0)).training_problem(1, "Kevin", 1.0, 2.0),
			"Kevin needs 19.2 GB of card memory and %.1f GB of PC memory to train, but Rig has 6.0 GB and %.1f GB." % [
				19.2 * PC, 16.0 * PC], "both")


func test_a_server_needs_the_memory_in_the_pc() -> void:
	for row: Array in [[4.0, ""], [3.9, "Kevin needs %.1f GB of PC memory to serve, but Rig has %.1f GB." % [4.0 * PC, 3.9 * PC]]]:
		var s: GameState = _state(_memories(24.0, row[0]))
		_release(s, 2.0)
		equal(s.serve_problem(1), row[1], "%s GB" % row[0])
		equal(s.serve(1), row[1], "the command")


## An old game had no such rule, so its save can have a server and a run that break it.
func test_an_old_save_with_too_little_memory_goes_on() -> void:
	var s: GameState = _state(_memories(24.0, 2.0))
	_add(s, _memories(24.0, 2.0))
	_release(s, 2.0)
	s.machines[0].job = Machine.Job.SERVE
	_run(s, s.machines[1], 1.0, 2.0)
	var loaded: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	check(loaded != null, "the save loads")
	if loaded == null:
		return
	check(loaded.capacity() > 0.0, "the server goes on")
	_end_the_run(loaded)
	equal(loaded.machines[0].job, Machine.Job.SERVE, "still at work")
	equal(loaded.stop(1), "", "stop")
	check(loaded.serve_problem(1).contains("PC memory"), "the rule counts from the next start")


## A run at work that no command allowed.
func _run(s: GameState, machine: Machine, params_b: float, tokens_b: float) -> void:
	var run: TrainingRun = TrainingRun.new()
	run.model = AiModel.new()
	run.model.id = s._take_id()
	run.model.name = "Old"
	run.model.params_b = params_b
	run.model.tokens_b = tokens_b
	run.machine_ids = [machine.id]
	run.total_hours = 5.0
	s.runs.append(run)
	machine.job = Machine.Job.TRAIN


func _end_the_run(s: GameState) -> void:
	var count: int = s.models.size()
	for hour: int in 10:
		s.step_hour()
	equal([s.runs.size(), s.models.size()], [0, count + 1], "the run gave its model")


func test_a_customer_does_not_ask_for_pc_memory() -> void:
	var s: GameState = _state(_memories(24.0, 8.0))
	s.repair = RepairJob.new()
	s.repair.min_vram_gb = 24.0
	equal(RepairRules._wish_problem(s, s.machines[0].build), "", "the cards are enough")


func test_the_first_values_fit_in_the_pc_memory() -> void:
	var s: GameState = _state({"gpu": {"vram_gb": 24, "tflops": 60}, "memory": {"size_gb": 8.0 * PC}, "cpu": {"cores": 64}})
	var first: Vector2 = TrainForm.first_values(s.machines[0], TrainForm.LATER_HOURS)
	near(first.x, 0.41, 0.0001, "8 / 19.2, rounded down")
	equal(s.training_problem(1, "Kevin", first.x, first.y), "", "the first values are possible")


func test_the_models_app_says_which_memory_is_too_small() -> void:
	var s: GameState = _state(_memories(24.0, 2.0))
	_release(s, 2.0)
	var app: ModelsApp = ModelsApp.new()
	app.bind(s)
	check(app.step_label.text.contains("%.1f GB of PC memory" % (4.0 * PC)), app.step_label.text)
	app.free()


## 60 GB are for the system, and each billion tokens needs 20 GB.
func test_the_drives_limit_the_tokens() -> void:
	for row: Array in [[60.0, 0.0], [50.0, 0.0], [250.0, 9.5], [500.0, 22.0], [1000.0, 47.0]]:
		var m: Machine = _state({"storage": {"size_gb": row[0]}}).machines[0]
		near(m.most_tokens_b(), row[1], 1e-9, "%s GB" % row[0])
	var both: Machine = _state({"storage": [{"size_gb": 250}, {"size_gb": 250}]}).machines[0]
	near(both.most_tokens_b(), 22.0, 1e-9, "two drives")


func test_a_run_needs_a_drive_for_its_tokens() -> void:
	var s: GameState = _state({"storage": {"size_gb": 250}})
	equal(s.training_problem(1, "Kevin", 0.1, 9.4), "", "just under")
	equal(s.training_problem(1, "Kevin", 0.1, 9.5), "", "at the limit")
	equal(s.start_training(1, "Kevin", 0.1, 10.0),
			"10.0 billion tokens need 260 GB of drives, but Rig has 250 GB. They hold 9.5 billion tokens.", "just over")
	equal(s.runs.size(), 0, "no run")


func test_an_old_save_with_a_small_drive_ends_its_run() -> void:
	var s: GameState = _state({"storage": {"size_gb": 100}})
	_run(s, s.machines[0], 0.1, 30.0)
	var loaded: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	check(loaded != null, "the save loads")
	if loaded != null:
		_end_the_run(loaded)


func test_the_first_values_fit_on_the_drive() -> void:
	var s: GameState = _state({"storage": {"size_gb": 100}, "gpu": {"tflops": 20}})
	var first: Vector2 = TrainForm.first_values(s.machines[0], TrainForm.LATER_HOURS)
	equal(first.y, 2.0, "the tokens that 40 GB hold")
	equal(s.training_problem(1, "Kevin", first.x, first.y), "", "the first values are possible")


## The help of one value in the shop.
func _help(type: String, key: String, value: float) -> String:
	for fact: PartFacts.Fact in PartFacts.all(TestParts.make(type, {key: value})):
		if fact.key == key:
			return fact.help
	return ""


func test_the_shop_says_what_the_parts_do() -> void:
	var cores: String = _help("cpu", "cores", 6)
	check(cores.contains("6 cores feed cards with %s TFLOPS" % UiKit.number(6.0 * ModelMath.TFLOPS_FOR_CORE)), cores)
	check(not cores.contains("at the same time"), "the old line is gone")
	var kit: String = _help("memory", "size_gb", 16)
	check(kit.contains("16 GB feed %s GB of card memory" % UiKit.number(16.0 / PC)), kit)
	var card: String = _help("gpu", "vram_gb", 24)
	check(card.contains("The PC needs %s GB of memory to use all of it" % UiKit.number(24.0 * PC)), card)
	var drive: String = _help("storage", "size_gb", 500)
	check(drive.contains("500 GB hold the system and 22 billion tokens"), drive)


## The sheet above the workbench for a PC with these parts.
func _sheet(changes: Dictionary, without: Array[String] = []) -> BuildSheet:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		if not without.has(type):
			build.place(TestParts.make(type, changes.get(type, {})))
	var sheet: BuildSheet = BuildSheet.new()
	sheet._show_skills(build)
	return sheet


func test_the_sheet_shows_the_limit_of_the_processor() -> void:
	var sheet: BuildSheet = _sheet(_speeds(4, 9.0))
	equal(sheet.text_of("speed"), "5 of 9", "the speed for work and the speed of the cards")
	check(sheet.tip_of("speed").contains("4 cores x 1.25 = 5 TFLOPS"), sheet.tip_of("speed"))
	check(sheet.tip_of("speed").contains("The processor is the limit. These cards need 8 cores."), "the fix")
	sheet.free()
	sheet = _sheet(_speeds(8, 9.0))
	equal(sheet.text_of("speed"), "9", "no limit")
	check(sheet.tip_of("speed").contains("The cards are the limit. More cores give nothing."), sheet.tip_of("speed"))
	sheet.free()


func test_the_sheet_shows_the_limit_of_the_memory() -> void:
	var sheet: BuildSheet = _sheet(_memories(24.0, 16.0))
	equal(sheet.text_of("memory"), "16 of 24", "the memory for models")
	equal(sheet.text_of("model"), "0.83", "16 / 19.2, rounded down")
	check(sheet.tip_of("memory").contains("%s GB of PC memory feed 16 GB of card memory." % UiKit.number(16.0 * PC)), sheet.tip_of("memory"))
	check(sheet.tip_of("memory").contains("The PC memory is the limit. These cards need %s GB of it." % UiKit.number(24.0 * PC)), sheet.tip_of("memory"))
	sheet.free()
	sheet = _sheet(_memories(6.0, 16.0))
	equal(sheet.text_of("memory"), "6", "no limit")
	check(sheet.tip_of("memory").contains("The cards are the limit. More PC memory gives nothing."), sheet.tip_of("memory"))
	sheet.free()


func test_the_sheet_shows_the_tokens_that_the_drives_hold() -> void:
	var sheet: BuildSheet = _sheet({"storage": {"size_gb": 250}})
	equal(sheet.text_of("tokens"), "9.5", "the largest text")
	check(sheet.tip_of("tokens").contains("250 GB - 60 GB for the system"), sheet.tip_of("tokens"))
	sheet.free()


## A part that is not in place yet is no limit.
func test_the_sheet_of_a_pc_that_is_not_complete() -> void:
	var sheet: BuildSheet = _sheet(_speeds(4, 9.0), ["cpu", "memory", "storage"])
	equal(sheet.text_of("speed"), "9", "the cards")
	check(sheet.tip_of("speed").contains("No processor yet. These cards need 8 cores."), sheet.tip_of("speed"))
	equal(sheet.text_of("memory"), "6", "the cards")
	check(sheet.tip_of("memory").contains("No PC memory yet. These cards need %s GB of it." % UiKit.number(6.0 * PC)), sheet.tip_of("memory"))
	equal(sheet.text_of("tokens"), "no drive", "no drive")
	sheet.free()


## The form for a run on the first PC of this garage.
func _form(changes: Dictionary) -> TrainForm:
	var form: TrainForm = TrainForm.new()
	form.show_machine(_state(changes), 1)
	return form


func test_the_form_names_the_processor_that_slows_the_run() -> void:
	var form: TrainForm = _form(_speeds(4, 7.0))
	check(form.slow_label.visible, "the note shows")
	equal(form.slow_label.text, "The processor slows this run. Its 4 cores feed 5 TFLOPS, but the cards have 7. "
			+ "6 cores feed them all.", "the part, and the fix")
	check(not form.start_button.disabled, "the run can start")
	form.free()
	form = _form(_speeds(4, 5.0))
	check(not form.slow_label.visible, "no note at the limit")
	form.free()


func test_the_form_names_the_part_that_stops_the_run() -> void:
	var form: TrainForm = _form({"gpu": {"vram_gb": 24}, "memory": {"size_gb": 8.0 * PC}, "storage": {"size_gb": 100}})
	check(not form.start_button.disabled, "the first guess fits: " + form.reason_label.text)
	check(form.memory_label.tooltip_text.contains("has 24 GB of card memory.\nIts %s GB of PC memory feed 8 GB of card memory." % UiKit.number(8.0 * PC)),
			form.memory_label.tooltip_text)
	# A form that is not in a scene does not hear its sliders.
	form.size_slider.value = 0.5
	form.refresh()
	check(form.reason_label.text.contains("needs %.1f GB of PC memory" % (9.6 * PC)), form.reason_label.text)
	form.size_slider.value = 0.1
	form.tokens_slider.value = 10.0
	form.refresh()
	check(form.reason_label.text.contains("need 260 GB of drives"), form.reason_label.text)
	form.free()


## The paper at the rack tells why a rental pays less than the cards could earn.
func test_the_rental_help_names_the_processor() -> void:
	for row: Array in [[4, true], [8, false]]:
		var s: GameState = _state(_speeds(row[0], 9.0))
		var help: String = JobPaper.rent_help(s, s.machines[0])
		equal(help.contains("The processor feeds 5 of the 9 TFLOPS of the cards."), row[1], help)
