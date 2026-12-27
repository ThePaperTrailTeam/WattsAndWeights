extends TestCase
## Tests of the rack: the labels, the places, the keys, the papers, and the notes.

const SCENE: String = "res://ui/main.tscn"
const NOTES: String = "res://data/text/rack.json"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]}}'
const ORDER: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu",
]

static var SAVES: String = "user://test_rack_%d" % OS.get_process_id()


func _open() -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in ORDER:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	return main


func _close(main: Main) -> void:
	main.free()
	remove_folder(SAVES)


func _rack(main: Main) -> RackScene:
	return main.scenes["rack"] as RackScene


func _add_machine(main: Main, changes: Dictionary = {}) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in ORDER:
		if type == "gpu" and changes.get("no_card", false):
			continue
		var values: Dictionary = {}
		if type == "gpu":
			values = changes
		elif type == "psu":
			values = {"capacity_w": 9000}
		build.place(TestParts.make(type, values))
	var machine: Machine = Machine.new()
	machine.id = main.state._take_id()
	machine.name = "Rig %d" % (main.state.machines.size() + 1)
	machine.build = build
	main.state.machines.append(machine)
	main.state.changed.emit()
	main.advance(0.0)
	return machine


func _add_model(main: Main, name: String, params_b: float = 0.1) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = main.state._take_id()
	model.name = name
	model.params_b = params_b
	model.tokens_b = 2.0
	model.quality = 10.0
	main.state.models.append(model)
	return model


func _train(main: Main, machine: Machine, name: String = "Kevin") -> TrainingRun:
	equal(main.state.start_training(machine.id, name, 0.1, 2.0), "", "the run starts")
	main.advance(0.0)
	return main.state.find_run(machine.id)


func _key(main: Main, code: Key) -> bool:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return main.handle_key(event, false)


# ---------------------------------------------------------------- the labels

func test_label_shows_the_values_of_its_machine() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	var label: RackLabel = RackLabel.of(main.state, machine)
	equal(label.name, "Rig 1", "the name")
	equal(label.job, "No job", "the job")
	equal(label.share, -1.0, "no progress")
	var run: TrainingRun = _train(main, machine)
	run.done_hours = run.total_hours * 0.43
	label = RackLabel.of(main.state, machine)
	equal(label.job, "Training Kevin", "the job with the model")
	near(label.share, 0.43, 0.001, "the progress")
	equal(label.watts, "%d" % roundi(machine.watts()), "the watts")
	equal(label.heat, "%d °C" % roundi(machine.temperature(main.state.temperature())), "the heat")
	main.state.stop(machine.id)
	main.state.release(_add_model(main, "Parrot").id)
	main.state.serve(machine.id)
	equal(RackLabel.of(main.state, machine).job, "Serving Parrot", "the model on sale")
	machine.job = Machine.Job.IDLE
	machine.is_on = false
	label = RackLabel.of(main.state, machine)
	equal([label.job, label.heat, label.watts], ["Off", "--", "0"], "a machine that is off")
	_close(main)


func test_only_a_hot_machine_is_red_and_says_how_slow_it_is() -> void:
	var main: Main = _open()
	var cool: Machine = _add_machine(main)
	var hot: Machine = _add_machine(main, {"watts": 500})
	hot.job = Machine.Job.SERVE
	var label: RackLabel = RackLabel.of(main.state, hot)
	check(label.is_hot, "the hot machine")
	var speed: float = RoomPower.speed_factor(hot.temperature(main.state.temperature()))
	check(speed < 1.0, "the test machine is hot")
	equal(label.slower, "-%d %%" % ceili((1.0 - speed) * 100.0), "by how much it is slower")
	check(not RackLabel.of(main.state, cool).is_hot, "the cool machine")
	_close(main)


func test_the_label_below_the_pointer_tells_each_value() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.show_scene("rack")
	var rack: RackScene = _rack(main)
	equal(rack.label_text().size(), 0, "no label with no pointer")
	rack.places[0].mouse_entered.emit()
	equal(rack.label_text()[0], "Rig 1", "the name")
	var line: String = rack.label_text()[1]
	for part: String in ["No job", "%d W" % roundi(machine.watts()), "°C"]:
		check(line.contains(part), "'%s' has '%s'" % [line, part])
	equal(main.state.rent_out(machine.id), "", "the rental starts")
	check(rack.label_text()[1].begins_with("Rented out"), rack.label_text()[1])
	rack.places[0].mouse_exited.emit()
	rack.places[1].mouse_entered.emit()
	equal(rack.label_text()[0], "Free place", "a place with no PC")
	check(rack.label_text()[1].contains("workshop"), "what the player can do")
	_close(main)


# ---------------------------------------------------------------- the places

func test_machines_stand_in_their_order() -> void:
	var main: Main = _open()
	var ids: Array[int] = []
	for time: int in 3:
		ids.append(_add_machine(main).id)
	main.show_scene("rack")
	var rack: RackScene = _rack(main)
	equal(rack.places.size(), 8, "eight places")
	for index: int in 8:
		equal(rack.places[index].machine_id, ids[index] if index < 3 else 0, "place %d" % index)
	_close(main)


func test_empty_place_leads_to_the_workshop() -> void:
	var main: Main = _open()
	_add_machine(main)
	main.show_scene("rack")
	_rack(main).places[4].pressed.emit()
	equal(main.scene_name, "workshop", "a click on a free place")
	_close(main)


# ---------------------------------------------------------------- the keys

func test_click_on_a_machine_opens_its_keys() -> void:
	var main: Main = _open()
	var first: Machine = _add_machine(main)
	var second: Machine = _add_machine(main)
	main.show_scene("rack")
	var rack: RackScene = _rack(main)
	check(not rack.keys.visible, "closed at the start")
	rack.places[1].pressed.emit()
	check(rack.keys.visible, "the keys are open")
	equal(rack.selected_id(), second.id, "the machine")
	check(rack.is_at(str(second.id)) and not rack.is_at(str(first.id)), "the path")
	rack.keys.close_button.pressed.emit()
	check(not rack.keys.visible, "a button goes back")
	main.go("rack/%d" % first.id)
	check(rack.keys.visible and rack.selected_id() == first.id, "a path opens them")
	main.press_escape()
	check(not rack.keys.visible and not main.menu.is_open(), "Esc closes them")
	main.press_escape()
	equal(main.scene_name, "garage", "then Esc goes back to the garage")
	_close(main)


func test_a_key_that_does_not_work_says_why() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.go("rack/%d" % machine.id)
	var keys: JobPaper = _rack(main).keys
	check(not keys.train_key.disabled and keys.train_key.reason.is_empty(), "training is possible")
	check(keys.serve_key.disabled, "no model is on sale")
	equal(keys.serve_key.reason, "release a model first", "the tape")
	equal(keys.serve_key.tooltip_text, main.state.serve_problem(machine.id), "the full reason")
	main.state.release(_add_model(main, "Big", 5.0).id)
	main.advance(0.0)
	equal(keys.serve_key.reason, "needs card memory", "a model that is too large")
	main.state.breaker_on = false
	main.state.changed.emit()
	main.advance(0.0)
	equal(keys.train_key.reason, "no power", "the breaker")
	main.state.breaker_on = true
	_train(main, machine)
	for key: PaperButton in [keys.workshop_key, keys.sell_key]:
		check(key.disabled, "%s waits for the end of the job" % key.caption)
		equal(key.reason, "stop the job first", key.caption)
		check(not key.tooltip_text.is_empty(), "the full reason")
	var bare: Machine = _add_machine(main, {"no_card": true})
	main.go("rack/%d" % bare.id)
	equal(keys.train_key.reason, "no graphics card", "a PC with no card")
	_close(main)


func test_a_key_blows_out_the_dust() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.go("rack/%d" % machine.id)
	var keys: JobPaper = _rack(main).keys
	check(not keys.dust_key.visible, "a clean garage")
	main.state.dust().amounts[Site.GARAGE] = Alerts.DUSTY
	main.state.changed.emit()
	main.advance(0.0)
	check(keys.dust_key.visible and keys.dust_key.tooltip_text.contains("60 percent"), keys.dust_key.tooltip_text)
	var dusty: Callable = func() -> bool:
		return Alerts.list(main.state).any(func(a: Alerts.Alert) -> bool: return a.kind == "dust")
	check(dusty.call(), "the alert")
	keys.dust_key.pressed.emit()
	main.advance(0.0)
	check(not keys.dust_key.visible and not dusty.call(), "no dust")
	equal(main.state.crew().by_hand.get(Crew.DUST), 1, "a technician can learn it")
	_close(main)


func test_keys_follow_the_job() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.state.release(_add_model(main, "Kevin").id)
	main.go("rack/%d" % machine.id)
	var keys: JobPaper = _rack(main).keys
	check(keys.train_key.visible and keys.serve_key.visible and not keys.stop_key.visible, "no job")
	keys.serve_key.pressed.emit()
	main.advance(0.0)
	equal(machine.job, Machine.Job.SERVE, "the machine serves")
	check(keys.models_key.tooltip_text.contains("can serve"), "how many users it can serve")
	check(keys.stop_key.visible and not keys.train_key.visible, "it can stop")
	keys.stop_key.pressed.emit()
	main.advance(0.0)
	equal(machine.job, Machine.Job.IDLE, "a stop of serving needs no question")
	_close(main)


func test_a_rental_shows_its_real_profit() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.go("rack/%d" % machine.id)
	var keys: JobPaper = _rack(main).keys
	check(not keys.rent_key.disabled, "a PC with a card and no job can rent it out")
	var want: float = JobPaper.rent_a_day(main.state, machine)
	equal(keys.rent_key.detail, "%s a day" % UiKit.money(want), "the dollars on the paper")
	keys.rent_key.pressed.emit()
	main.advance(0.0)
	equal(machine.job, Machine.Job.RENT, "the rental runs")
	equal(keys.detail_label.text, "Rented out", "the paper says it")
	equal(keys.stop_key.caption, "Stop the rental", "and how to stop it")
	check(not keys.models_key.visible, "a rental has no model")
	var cash: float = main.state.cash
	for hour: int in 24:
		main.state.step_hour()
	near(main.state.cash - cash + 24.0 * main.state.internet.fee_per_hour(), want, 0.02,
			"one day brings this money, with no internet fee")
	keys.stop_key.pressed.emit()
	equal(machine.job, Machine.Job.IDLE, "the rental ends")
	var bare: Machine = _add_machine(main, {"no_card": true})
	main.go("rack/%d" % bare.id)
	equal(keys.rent_key.reason, "no graphics card", "why it is not possible")
	_close(main)


func test_the_paper_shows_the_power_of_the_garage() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.go("rack/%d" % machine.id)
	var text: String = _rack(main).keys.power_label.text
	check(text.contains("%s of 3,680 W" % UiKit.count(roundi(main.state.power_watts()))), text)
	_close(main)


func test_with_no_power_the_paper_is_dark_and_easy_to_read() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.state.release(_add_model(main, "Kevin").id)
	main.state.serve(machine.id)
	main.go("rack/%d" % machine.id)
	main.state.breaker_on = false
	main.state.changed.emit()
	main.advance(0.0)
	var keys: JobPaper = _rack(main).keys
	equal(keys.detail_label.text, "No power", "the state")
	equal(keys.modulate, PaperTheme.DARK_ROOM, "less light")
	for color: Color in [PaperTheme.INK, PaperTheme.FAINT, PaperTheme.BAD, PaperTheme.FOCUS]:
		for light: Color in [Color.WHITE, PaperTheme.DARK_ROOM]:
			var ratio: float = Tone.contrast(color * light, PaperTheme.SHEET * light)
			check(ratio >= 4.5, "%s has a contrast of %.1f" % [color.to_html(), ratio])
	_close(main)


func test_s_goes_one_step_back() -> void:
	var main: Main = _open()
	main.go("rack/%d" % _add_machine(main).id)
	_rack(main).keys.train_key.pressed.emit()
	_key(main, KEY_S)
	check(_rack(main).keys.visible, "from the form to the paper with the work")
	_key(main, KEY_S)
	check(not _rack(main).keys.visible and main.scene_name == "rack", "then to the full rack")
	_key(main, KEY_S)
	equal(main.scene_name, "garage", "and then to the garage")
	_close(main)


func test_to_the_workshop_brings_the_whole_pc() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.go("rack/%d" % machine.id)
	_rack(main).keys.workshop_key.pressed.emit()
	equal(main.scene_name, "workshop", "the player is in the workshop")
	var desk: BuildDesk = (main.scenes["workshop"] as WorkshopScene).desk
	equal(desk.machine_id, machine.id, "the PC is on the bench")
	equal(desk.build.all_parts().size(), 8, "with all of its parts")
	equal(main.state.machines.size(), 1, "it is still in the rack")
	_close(main)


# ---------------------------------------------------------------- the papers

func test_train_opens_a_form_and_the_run_opens_a_chart() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.go("rack/%d" % machine.id)
	var rack: RackScene = _rack(main)
	rack.keys.train_key.pressed.emit()
	check(rack.form_paper.visible and not rack.keys.visible, "the form is open")
	rack.form.name_field.text = "My model"
	main.show_scene("computer")
	main.show_scene("rack")
	check(rack.form_paper.visible, "the form is still open")
	equal(rack.form.name_field.text, "My model", "the text of the player stays")
	rack.form.start_button.pressed.emit()
	main.advance(0.0)
	check(rack.run_paper.visible and not rack.form_paper.visible, "the chart shows the run")
	var run: TrainingRun = main.state.find_run(machine.id)
	run.done_hours = run.total_hours * 0.5
	main.state.changed.emit()
	main.advance(0.0)
	near(rack.run_paper.chart.progress, 0.5, 0.001, "the pen follows the run")
	check(rack.run_paper.done_label.text.contains("50"), rack.run_paper.done_label.text)
	main.press_escape()
	check(rack.keys.visible and not rack.run_paper.visible, "Esc goes back to the keys")
	rack.keys.run_key.pressed.emit()
	check(rack.run_paper.visible, "a key opens the chart again")
	run.done_hours = run.total_hours - 0.01
	main.state.step_hour()
	main.advance(0.0)
	check(not rack.run_paper.visible and rack.keys.visible, "the chart closes with the run")
	_close(main)


# ---------------------------------------------------------------- the keyboard

func test_arrows_move_between_the_places() -> void:
	var main: Main = _open()
	for time: int in 5:
		_add_machine(main)
	main.show_scene("rack")
	var rack: RackScene = _rack(main)
	equal(rack.selected, 0, "the first place")
	_key(main, KEY_RIGHT)
	equal(rack.selected, 1, "right")
	_key(main, KEY_DOWN)
	equal(rack.selected, 5, "down")
	_key(main, KEY_DOWN)
	equal(rack.selected, 5, "there is no third shelf")
	_key(main, KEY_LEFT)
	_key(main, KEY_LEFT)
	equal(rack.selected, 4, "left stops at the side")
	_key(main, KEY_ENTER)
	check(rack.keys.visible, "Return opens the keys")
	_key(main, KEY_UP)
	equal(rack.selected, 4, "up and down belong to the keys now")
	main.press_escape()
	check(not rack.keys.visible, "Esc closes them")
	_key(main, KEY_RIGHT)
	_key(main, KEY_ENTER)
	equal(main.scene_name, "workshop", "Return on a free place")
	_close(main)


func test_arrows_do_nothing_below_a_paper_or_a_question() -> void:
	var main: Main = _open()
	_add_machine(main)
	_add_machine(main)
	main.go("rack/%d" % main.state.machines[0].id)
	var rack: RackScene = _rack(main)
	rack.keys.sell_key.pressed.emit()
	_key(main, KEY_RIGHT)
	equal(rack.selected, 0, "a question is open")
	rack.keys.ask.no_button.pressed.emit()
	rack.keys.train_key.pressed.emit()
	_key(main, KEY_RIGHT)
	equal(rack.selected, 0, "the arrows move the sliders of the form")
	_close(main)


# ---------------------------------------------------------------- the notes

func test_the_file_of_the_notes() -> void:
	var notes: RackNotes = RackNotes.from_text(FileAccess.get_file_as_string(NOTES))
	equal(notes.errors.size(), 0, "\n".join(notes.errors))
	for kind: String in RackNotes.KINDS:
		check(notes.count(kind) >= 6, "%s has six texts or more" % kind)
	var bad: RackNotes = RackNotes.from_text('{"off":["ok",""],"idle":"no","hot":["%s"]}' % "word ".repeat(30))
	check(bad.errors.size() >= 3, "an empty text, a wrong type, and a text that is too long")
	equal(RackNotes.from_text("no json").text("off", 3), "", "a damaged file gives no note")


func test_notes_are_for_off_idle_and_hot_machines() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.show_scene("rack")
	var rack: RackScene = _rack(main)
	equal(rack.note_kind(machine), "", "a new machine")
	main.state.hour += RackScene.IDLE_DAYS * 24
	equal(rack.note_kind(machine), "idle", "idle for many days")
	main.save_now()
	var saved: Variant = JSON.parse_string(JSON.stringify(main.state.text_memory))
	main.state.text_memory = saved
	rack.bind(main.state)
	equal(rack.note_kind(machine), "idle", "a save keeps the days")
	machine.is_on = false
	equal(rack.note_kind(machine), "off", "off")
	main.state.breaker_on = false
	equal(rack.note_kind(machine), "", "a trip is not the fault of one machine")
	main.state.breaker_on = true
	machine.is_on = true
	_train(main, machine)
	equal(rack.note_kind(machine), "", "at work")
	main.state.stop(machine.id)
	equal(rack.note_kind(machine), "", "the days start again")
	_close(main)
