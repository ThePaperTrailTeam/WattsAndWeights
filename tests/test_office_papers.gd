extends TestCase
## Tests of the papers beside a PC of the office: the form of a training, the run, and the jobs.


func _state(count: int, gbit: int = 1) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 1)
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]:
		var more: Dictionary = {
			"gpu": {"vram_gb": 24, "tflops": 10.0, "efficiency": 1.0, "watts": 300}, "cpu": {"cores": 16},
			"memory": {"size_gb": 64}, "storage": {"size_gb": 4000}, "psu": {"capacity_w": 1500}}
		s.catalog.add(TestParts.make(type, more.get(type, {})))
	s.catalog.add(TestParts.rack_case())
	s.cash = 1000.0
	s.open_office()
	s.find_site(Site.OFFICE).racks.append(Site.Rack.new())
	s.find_site(Site.OFFICE).switch_gb = gbit
	for index: int in count:
		_add(s, "Rack PC %d" % (index + 1), Site.OFFICE)
	return s


func _add(s: GameState, name: String, site_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, name), "", "a PC")


func _form(s: GameState, index: int = 0) -> TrainForm:
	var form: TrainForm = TrainForm.new()
	form.show_machine(s, s.machines[index].id)
	return form


func _paper(s: GameState, index: int) -> JobPaper:
	var paper: JobPaper = JobPaper.new()
	paper.bind(s)
	paper.show_machine(s.machines[index].id)
	return paper


func test_a_pc_alone_has_no_choice_of_pcs() -> void:
	var s: GameState = _state(1)
	_add(s, "Garage PC", Site.GARAGE)
	for index: int in 2:
		var form: TrainForm = _form(s, index)
		check(not form.team_slider.visible, "no slider for PC %d" % index)
		check(not form.network_label.visible, "no word about the network")
		form.free()


func test_the_form_says_what_more_pcs_are_worth() -> void:
	for want: Array in [[1, "2 PCs work like 0.8", true, true], [10, "2 PCs work like 1.7", true, false],
			[100, "2 PCs work like 2.0", false, false]]:
		var s: GameState = _state(3, want[0])
		var form: TrainForm = _form(s)
		check(form.team_slider.visible, "the slider")
		equal([form.team_label.text, form.team_slider.max_value], ["1 PC", 3.0], "the first value")
		var alone: float = _hours(form, s)
		form.team_slider.value = 2.0
		form.refresh()
		equal(form.team_label.text, want[1], "%d Gbit/s" % want[0])
		equal(form.network_label.visible, want[2], "the note: " + form.network_label.text)
		equal(form.network_label.text.contains("alone is faster"), want[3], "one PC is better")
		check((_hours(form, s) > alone) == want[3], "the time agrees")
		form.free()


func _hours(form: TrainForm, s: GameState) -> float:
	var ids: Array[int] = [s.machines[0].id]
	ids.append_array(form.others())
	return ModelMath.train_hours(form.size_slider.value, form.tokens_slider.value, s.team_tflops(ids))


func test_the_form_starts_a_run_on_the_chosen_pcs() -> void:
	var s: GameState = _state(3, 100)
	var form: TrainForm = _form(s)
	form.team_slider.value = 3.0
	form.refresh()
	form.start_button.pressed.emit()
	equal(s.runs.size(), 1, "a run: " + form.reason_label.text)
	equal(s.runs[0].machine_ids.size(), 3, "on three PCs")
	form.free()


func test_the_form_warns_about_the_rack() -> void:
	var s: GameState = _state(6)
	for machine: Machine in s.machines:
		machine.load_watts = 1300.0
	var form: TrainForm = _form(s)
	check(not form.warning_label.visible, "one PC is no problem: " + form.warning_label.text)
	form.team_slider.value = 6.0
	form.refresh()
	check(form.warning_label.text.contains("Rack 1"), form.warning_label.text)
	form.free()


func test_a_larger_model_fits_in_the_office() -> void:
	var s: GameState = _state(1)
	_add(s, "Garage PC", Site.GARAGE)
	var form: TrainForm = _form(s, 1)
	equal(form.size_slider.max_value, TrainForm.SIZE_MAX, "the garage")
	form.show_machine(s, s.machines[0].id)
	equal(form.size_slider.max_value, TrainForm.OFFICE_SIZE_MAX, "the office")
	form.free()


func test_the_paper_of_a_run_tells_of_all_pcs() -> void:
	var s: GameState = _state(2, 10)
	equal(s.start_training(s.machines[0].id, "Team", 0.3, 20.0, [s.machines[1].id]), "", "start")
	var paper: RunPaper = RunPaper.new()
	paper.show_run(s, s.machines[1], s.runs[0])
	check(paper.detail_label.text.begins_with("2 PCs train it"), paper.detail_label.text)
	equal(paper.left_label.text, UiKit.game_time(s.runs[0].total_hours / s.run_speed(s.runs[0])), "the time")
	for machine: Machine in s.machines:
		machine.is_on = false
	paper.show_run(s, s.machines[1], s.runs[0])
	equal(paper.left_label.text, "It waits for power", "no power")
	paper.free()


func test_a_free_pc_can_help_and_leave_from_its_paper() -> void:
	var s: GameState = _state(2, 10)
	var paper: JobPaper = _paper(s, 1)
	check(not paper.join_key.visible, "no run to help")
	equal(s.start_training(s.machines[0].id, "Team", 0.3, 20.0), "", "start")
	paper.refresh()
	check(paper.join_key.visible, "the key")
	equal([paper.join_key.caption, paper.join_key.detail], ["Help to train Team", "75 % faster"], "its words")
	paper.join_key.pressed.emit()
	equal(s.runs[0].machine_ids.size(), 2, "it helps")
	paper.refresh()
	equal(paper.stop_key.caption, "Leave the training", "the way out")
	paper.stop_key.pressed.emit()
	check(not paper.ask.is_asking(), "nothing is lost, so there is no question")
	equal(s.runs[0].machine_ids, [s.machines[0].id] as Array[int], "the other one goes on")
	paper.show_machine(s.machines[0].id)
	paper.stop_key.pressed.emit()
	check(paper.ask.is_asking(), "the last one asks")
	paper.free()


func test_a_run_says_what_it_waits_for() -> void:
	var s: GameState = _state(1)
	equal(s.start_training(s.machines[0].id, "Team", 0.3, 10.0), "", "a run")
	s.machines[0].dead_part = "gpu"
	s.machines[0].is_on = false
	var paper: RunPaper = RunPaper.new()
	paper.show_run(s, s.machines[0], s.runs[0])
	check(paper.left_label.text.contains("part"), paper.left_label.text)
	s.machines[0].dead_part = ""
	s.find_site(Site.OFFICE).cut_until = 24 * 9
	paper.show_run(s, s.machines[0], s.runs[0])
	check(paper.left_label.text.contains("power"), paper.left_label.text)
	paper.free()


func test_the_paper_shows_the_power_of_the_rack() -> void:
	var s: GameState = _state(1)
	s.breaker_on = false
	var paper: JobPaper = _paper(s, 0)
	check(paper.power_label.text.begins_with("Rack 1 uses "), paper.power_label.text)
	equal(paper.train_key.reason, "", "the garage has no power, but the office has")
	s.find_site(Site.OFFICE).rack(1).breaker_on = false
	s.machines[0].is_on = false
	paper.refresh()
	equal(paper.power_label.text, "The breaker of rack 1 is off.", "the rack")
	equal([paper.train_key.reason, paper.rent_key.reason], ["no power", "no power"], "no job")
	s.find_site(Site.OFFICE).breaker_on = false
	paper.refresh()
	equal(paper.power_label.text, "The main breaker of the office is off.", "the room")
	paper.free()
