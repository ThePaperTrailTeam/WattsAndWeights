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


# ---------------------------------------------------------------- the notes

func test_the_file_of_the_notes() -> void:
	var notes: RackNotes = RackNotes.from_text(FileAccess.get_file_as_string(NOTES))
	equal(notes.errors.size(), 0, "\n".join(notes.errors))
	for kind: String in RackNotes.KINDS:
		check(notes.count(kind) >= 6, "%s has six texts or more" % kind)
	var bad: RackNotes = RackNotes.from_text('{"off":["ok",""],"idle":"no","hot":["%s"]}' % "word ".repeat(30))
	check(bad.errors.size() >= 3, "an empty text, a wrong type, and a text that is too long")
	equal(RackNotes.from_text("no json").text("off", 3), "", "a damaged file gives no note")
