extends TestCase
## Tests of the rack: the labels, the places, the keys, the papers, and the notes.

const SCENE: String = "res://ui/main.tscn"
const NOTES: String = "res://data/text/rack.json"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]}}'
const ORDER: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu",
]

static var SAVES: String = "user://test_rack_%d" % OS.get_process_id()


## Writes down where a text stands, and draws nothing.
class Recorder:
	extends Ink
	var places: Dictionary[String, Vector2] = {}

	func _init() -> void:
		super(null)

	func text(_font: Font, at: Vector2, value: String, _size: int, _color: Color) -> void:
		calls += 1
		places[value] = at


func _open() -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in ORDER:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES
	main.start()
	main.advance(0.0)
	return main


func _close(main: Main) -> void:
	main.free()
	if DirAccess.dir_exists_absolute(SAVES):
		for file: String in DirAccess.get_files_at(SAVES):
			DirAccess.remove_absolute(SAVES.path_join(file))
		DirAccess.remove_absolute(SAVES)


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
	equal(label.heat, "%d" % roundi(machine.temperature(main.state.temperature())), "the heat")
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


func test_each_label_has_its_values_at_the_same_place() -> void:
	var main: Main = _open()
	var first: Machine = _add_machine(main)
	_train(main, first)
	var second: Machine = _add_machine(main)
	second.name = "A much longer name"
	var want: Dictionary[String, Vector2] = {}
	for machine: Machine in [first, second]:
		var ink: Recorder = Recorder.new()
		RackPlace.draw_label(ink, RackLabel.of(main.state, machine), 0, false)
		var got: Dictionary[String, Vector2] = {
			"heat": ink.places["°C"], "watts": ink.places["W"],
			"job": ink.places[RackLabel.of(main.state, machine).job.to_upper()],
		}
		if not want.is_empty():
			equal(got, want, "the places")
		want = got
	_close(main)


# ---------------------------------------------------------------- the places

func test_box_of_keys_covers_no_label() -> void:
	for room: Vector2 in [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1720.0, 720.0)]:
		for index: int in GameState.MAX_MACHINES:
			var box: Rect2 = RackScene.key_rect(index, room)
			check(Rect2(0.0, GameScene.TOP, room.x, room.y - GameScene.TOP).encloses(box),
					"the box of place %d fits in %s: %s" % [index, room, box])
			check(not box.intersects(RackScene.machine_rect(index, room)),
					"the box of place %d is next to its machine" % index)
			for other: int in GameState.MAX_MACHINES:
				check(not box.intersects(RackScene.label_rect(other, room)),
						"the box of place %d covers the label of place %d" % [index, other])


func test_cards_of_the_events_do_not_cover_the_keys() -> void:
	var main: Main = _open()
	for time: int in 8:
		_add_machine(main)
	main.show_scene("rack")
	var rack: RackScene = _rack(main)
	rack.size = Vector2(1280.0, 720.0)
	for index: int in 4:
		main.go("rack/%d" % main.state.machines[index].id)
		var area: Rect2 = rack.card_place()
		check(not area.intersects(RackScene.key_rect(index, rack.size)), "place %d" % index)
		check(area.size.x >= EventToast.WIDTH, "a card fits next to place %d" % index)
	_close(main)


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


func test_empty_rack_tells_what_to_do() -> void:
	var main: Main = _open()
	main.show_scene("rack")
	check(_rack(main).empty_sign.visible, "the sign")
	check(main.guide.visible and main.guide.button.visible, "the first step has a button")
	_add_machine(main)
	check(not _rack(main).empty_sign.visible, "the sign goes away with the first machine")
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
	rack.places[1].pressed.emit()
	check(not rack.keys.visible, "a second click closes them")
	main.go("rack/%d" % first.id)
	check(rack.keys.visible and rack.selected_id() == first.id, "a path opens them")
	main.press_escape()
	check(not rack.keys.visible and not main.menu.visible, "Esc closes them")
	main.press_escape()
	check(main.menu.visible, "then Esc opens the menu")
	_close(main)


func test_a_key_that_does_not_work_says_why() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.go("rack/%d" % machine.id)
	var keys: KeyBox = _rack(main).keys
	check(not keys.train_key.disabled and keys.train_key.tape.is_empty(), "training is possible")
	check(keys.serve_key.disabled, "no model is on sale")
	equal(keys.serve_key.tape, "release a model first", "the tape")
	equal(keys.serve_key.tooltip_text, main.state.serve_problem(machine.id), "the full reason")
	main.state.release(_add_model(main, "Big", 5.0).id)
	main.advance(0.0)
	equal(keys.serve_key.tape, "not enough memory", "a model that is too large")
	main.state.breaker_on = false
	main.state.changed.emit()
	main.advance(0.0)
	equal(keys.train_key.tape, "no power", "the breaker")
	main.state.breaker_on = true
	_train(main, machine)
	for key: KeyCap in [keys.workshop_key, keys.sell_key]:
		check(key.disabled, "%s waits for the end of the job" % key.caption)
		equal(key.tape, "stop the job first", key.caption)
		check(not key.tooltip_text.is_empty(), "the full reason")
	var bare: Machine = _add_machine(main, {"no_card": true})
	main.go("rack/%d" % bare.id)
	equal(keys.train_key.tape, "no graphics card", "a PC with no card")
	_close(main)


func test_keys_follow_the_job() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.state.release(_add_model(main, "Kevin").id)
	main.go("rack/%d" % machine.id)
	var keys: KeyBox = _rack(main).keys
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


func test_to_the_workshop_asks_and_takes_the_machine_apart() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main)
	main.go("rack/%d" % machine.id)
	var keys: KeyBox = _rack(main).keys
	keys.workshop_key.pressed.emit()
	check(keys.ask.is_asking() and _rack(main).is_busy(), "a question")
	equal(main.state.machines.size(), 1, "nothing happens before the answer")
	keys.ask.yes_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.machines.size(), 0, "the machine is in pieces")
	equal(main.state.inventory.size(), 8, "all parts are there")
	equal(main.scene_name, "workshop", "the player is in the workshop")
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


func test_paper_does_not_cover_its_machine() -> void:
	var room: Vector2 = Vector2(1280.0, 720.0)
	for index: int in GameState.MAX_MACHINES:
		var paper: Rect2 = RackScene.paper_rect(index, room)
		check(not paper.intersects(RackScene.machine_rect(index, room)), "place %d" % index)
		check(not paper.intersects(RackScene.label_rect(index, room)), "the label of %d" % index)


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
