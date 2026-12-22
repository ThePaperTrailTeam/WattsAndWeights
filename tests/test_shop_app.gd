extends TestCase
## Tests of the programs for the parts of the player.

const PAST: String = "2019-01-31"

var _answers: Array[Callable] = []
var _questions: Array[String] = []
var _draft: PcBuild
var _on_bench: Dictionary[String, int] = {}


func _state(more: Array[Part] = []) -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"launch": PAST}))
	for part: Part in more:
		catalog.add(part)
	equal(catalog.errors.size(), 0, ", ".join(catalog.errors))
	return GameState.create(catalog, 1)


func _part(type: String, id: String, changes: Dictionary = {}) -> Part:
	var values: Dictionary = {"id": id, "name": id, "launch": PAST}
	values.merge(changes, true)
	return TestParts.make(type, values)


func _join(app: OsApp) -> void:
	_draft = PcBuild.new()
	_on_bench.clear()
	_answers.clear()
	_questions.clear()
	app.set("on_bench", func(id: String) -> int: return _on_bench.get(id, 0))
	app.set("draft", func() -> PcBuild: return PartPicks.copy_of(_draft))
	app.set("draft_name", func() -> String: return "Rig 2")
	app.asked.connect(func(_head: String, text: String, _buttons: PackedStringArray,
			answer: Callable) -> void:
		_questions.append(text)
		_answers.append(answer))


# ---------------------------------------------------------------- the inventory

func _inventory(state: GameState) -> InventoryApp:
	var app: InventoryApp = InventoryApp.new()
	_join(app)
	app.list.size = Vector2(560.0, 300.0)
	app.bind(state)
	return app


func test_the_inventory_has_each_part_and_its_state() -> void:
	var state: GameState = _state()
	for type: String in PcBuild.SLOTS:
		state.inventory.append(type)
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(state.catalog.find(type))
	equal(state.assemble(build, "Kevin's PC"), "", "a PC")
	state.inventory.append_array(["gpu", "gpu", "cpu"])
	state.buy("psu")
	var app: InventoryApp = _inventory(state)
	_on_bench["cpu"] = 1
	app.refresh()
	var places: Dictionary[String, int] = {}
	for line: InventoryApp.Line in app.shown():
		places[line.place] = places.get(line.place, 0) + line.count
	equal(places, {"Free": 2, "On the blueprint": 1, "On the way": 1, "In Kevin's PC": 8}
			as Dictionary[String, int], "the states")
	check(app.sum_label.text.contains("12 parts") and app.sum_label.text.contains("$1,200"),
			app.sum_label.text)
	app.free()


func test_a_sale_needs_an_answer() -> void:
	var state: GameState = _state()
	state.inventory.append_array(["gpu", "gpu"])
	var app: InventoryApp = _inventory(state)
	app.select("free/gpu")
	app.act()
	check(_questions[0].contains("$60.00"), _questions[0])
	_answers[0].call(1)
	equal(state.inventory.size(), 2, "no sale")
	app.act()
	_on_bench["gpu"] = 2
	_answers[1].call(0)
	equal(state.inventory.size(), 2, "a part that went to the blueprint stays")
	_on_bench.clear()
	app.act()
	_answers[2].call(0)
	equal(state.inventory.size(), 1, "one is sold")
	equal(state.cash, 1060.0, "the money")
	app.free()


func test_a_part_in_a_pc_leads_to_the_workshop() -> void:
	var state: GameState = _state()
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		state.inventory.append(type)
		build.place(state.catalog.find(type))
	state.assemble(build, "Rig 1")
	var id: int = state.machines[0].id
	var app: InventoryApp = _inventory(state)
	var paths: Array[String] = []
	app.go_wanted.connect(func(path: String) -> void: paths.append(path))
	app.select("%d/gpu" % id)
	app.action_button.pressed.emit()
	equal(paths, ["workshop/%d" % id] as Array[String], "the way")
	state.start_training(id, "Kevin", 0.1, 1.0)
	app.refresh()
	check(app.action_button.disabled, "a PC at work stays closed")
	check(app.note_label.text.contains("Stop"), app.note_label.text)
	app.free()
