extends TestCase
## Each screen shows the same value as the simulation, also for a player who owns items with
## buffs. The items here are only for the test, and each value has its full 10 percent.

const SCENE: String = "res://ui/main.tscn"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]}}'
const ORDER: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu",
]

static var SAVES: String = "user://test_buffs_%d" % OS.get_process_id()


func _open(card: Dictionary = {}) -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in ORDER:
		var values: Dictionary = {"launch": "2019-01-31"}
		if type == "gpu":
			values.merge(card)
		elif type == "psu":
			values["capacity_w"] = 9000
		catalog.add(TestParts.make(type, values))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES
	main.start()
	_own_all(main.state)
	return main


func _own_all(state: GameState) -> void:
	var list: Array[Dictionary] = []
	for value: String in Buffs.VALUES:
		var sign: float = -1.0 if value in ["room_heat", "idle_watts"] else 1.0
		for number: int in 4:
			var id: String = "%s_%d" % [value, number]
			list.append({"id": id, "kind": "desk", "name": id, "price": 1, "value": value,
					"amount": 0.03 * sign})
	state.item_catalog = ItemCatalog.from_text(JSON.stringify(list))
	equal(state.item_catalog.errors.size(), 0, ", ".join(state.item_catalog.errors))
	for item: Dictionary in list:
		equal(state.buy_item(item["id"]), "", "the player buys %s" % item["id"])
	for value: String in Buffs.VALUES:
		near(absf(state.buff(value)), 0.10, 0.0001, value)


func _close(main: Main) -> void:
	main.free()
	if DirAccess.dir_exists_absolute(SAVES):
		for file: String in DirAccess.get_files_at(SAVES):
			DirAccess.remove_absolute(SAVES.path_join(file))
		DirAccess.remove_absolute(SAVES)


func _assemble(main: Main) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in ORDER:
		main.state.inventory.append(type)
		build.place(main.catalog.find(type))
	equal(main.state.assemble(build, "Rig"), "", "the PC goes to the rack")
	main.advance(0.0)
	return main.state.machines[-1]


func _has(text: String, part: String, what: String) -> void:
	check(text.contains(part), "%s: '%s' has no '%s'" % [what, text, part])


func test_the_price_of_a_sale_is_the_money_that_comes() -> void:
	var main: Main = _open()
	var machine: Machine = _assemble(main)
	main.go("rack/%d" % machine.id)
	var keys: KeyBox = (main.scenes["rack"] as RackScene).keys
	keys.sell_key.pressed.emit()
	var question: String = keys.ask._label.text
	var before: float = main.state.cash
	main.state.sell_machine(machine.id)
	var got: String = UiKit.money(main.state.cash - before)
	_has(keys.sell_key.caption, got, "the key of the rack")
	_has(keys.sell_key.tooltip_text, got, "its tooltip")
	_has(question, got, "the question")
	main.state.inventory.append("gpu")
	main.go("computer/shop")
	(main.scenes["computer"] as ComputerScene).shop.refresh()
	var card: ShopCard = (main.scenes["computer"] as ComputerScene).shop.card("gpu")
	before = main.state.cash
	var text: String = card.sell_button.text + card.sell_button.tooltip_text
	main.state.sell_part("gpu")
	_has(text, UiKit.money(main.state.cash - before), "the shop")
	_close(main)


func test_the_time_of_a_training_is_the_time_that_it_takes() -> void:
	# The first card stays cool. The second one is hot, but less hot with the buff.
	for watts: int in [120, 500]:
		var main: Main = _open({"watts": watts})
		var machine: Machine = _assemble(main)
		main.go("rack/%d" % machine.id)
		var rack: RackScene = main.scenes["rack"]
		rack.keys.train_key.pressed.emit()
		var form: TrainForm = rack.form
		var size: float = form.size_slider.value
		var tokens: float = form.tokens_slider.value
		var work: float = ModelMath.train_hours(size, tokens, machine.speed_tflops)
		var room_c: float = main.state.temperature_at(machine.load_watts)
		var hours: float = work / main.state.training_speed(machine.busy_temperature(room_c))
		equal(form.time_label.text, UiKit.game_time(hours), "the form, %d W" % watts)
		equal(main.state.start_training(machine.id, "Kevin", size, tokens), "", "the run starts")
		main.advance(0.0)
		var left: String = rack.run_paper.left_label.text
		_has(left, UiKit.game_time(hours), "the paper, %d W" % watts)
		var count: int = 0
		while main.state.models.is_empty() and count < 100000:
			main.state.step_hour()
			count += 1
		near(float(count), hours, 1.01, "the simulation needs the same time")
		_close(main)


func test_the_watts_and_the_heat_are_the_ones_of_the_simulation() -> void:
	var main: Main = _open({"watts": 400})
	var machine: Machine = _assemble(main)
	main.go("rack/%d" % machine.id)
	var tip: String = (main.scenes["rack"] as RackScene).places[0].tooltip_text
	_has(tip, "%d W with no job" % roundi(machine.watts()), "the place in the rack")
	var bar: String = main.status_bar.value_tip("power")
	var each: String = bar.get_slice(" W x ", 1).get_slice(" ", 0)
	near(RoomPower.ROOM_C + main.state.power_watts() * each.to_float(), main.state.temperature(),
			0.01, "the formula of the bar")
	_close(main)


func test_the_bench_has_the_heat_of_the_rack() -> void:
	var main: Main = _open({"watts": 450})
	_assemble(main)
	main.state.start_training(main.state.machines[0].id, "Kevin", 0.1, 50.0)
	for type: String in ORDER:
		main.state.inventory.append(type)
	main.show_scene("workshop")
	var scene: WorkshopScene = main.scenes["workshop"]
	for type: String in ORDER:
		scene.take(type)
		equal(scene.drop_on(type), "", "%s fits" % type)
	scene.bench.start()
	scene.bench.advance(3.0)
	var room_c: float = main.state.temperature_at(
			main.state.power_watts() + scene.desk.build.load_watts())
	var machine: Machine = Machine.new()
	machine.build = scene.desk.build
	var celsius: float = machine.busy_temperature(room_c)
	check(celsius > RoomPower.HOT_C, "the PC is hot in this test: %.1f" % celsius)
	_has(scene.bench.note, "%d °C at work" % ceili(celsius), "the bench")
	_close(main)
