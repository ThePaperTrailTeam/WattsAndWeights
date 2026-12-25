extends TestCase
## The garage equipment: fans, a vent, an air conditioner, and a second circuit.

const IDS: Array[String] = [
	"garage_fan", "garage_vent", "garage_rackfans", "garage_ac", "garage_circuit", "garage_switch",
]


func test_the_file_of_the_game_has_the_equipment() -> void:
	var ids: Array[String] = []
	for item: StoreItem in ItemCatalog.standard().all():
		if item.kind == "garage":
			ids.append(item.id)
	equal(ids, IDS, "the ids")


func test_reads_equipment() -> void:
	var item: StoreItem = _shop().find("garage_ac")
	equal([item.room_cut, item.machine_cut, item.watts, item.limit_w], [0.5, 0.0, 900.0, 0.0],
			"all fields")


func test_bad_equipment_does_not_enter() -> void:
	var good: Dictionary = _data("a", 0.1, 0.0, 50.0, 0.0)
	equal(ItemCatalog.from_text(JSON.stringify([good])).errors.size(), 0, "the good item")
	for change: Array in [
			["room_cut", 1.0], ["room_cut", -0.1], ["room_cut", "x"], ["machine_cut", 1.0],
			["watts", -1], ["watts", null], ["limit_w", -1], ["limit_w", "x"], ["room_cut", 0.0],
			["value", "room_heat"], ["kind", "desk"], ["ports", -1], ["ports", 1.5], ["ports", "x"]]:
		var bad: Dictionary = good.duplicate()
		bad[change[0]] = change[1]
		var shop: ItemCatalog = ItemCatalog.from_text(JSON.stringify([bad]))
		equal([shop.errors.size(), shop.all().size()], [1, 0], "%s = %s" % change)


## A switch has ports and no other effect.
func test_the_ports_of_the_equipment_add_up() -> void:
	var item: StoreItem = _shop().find("garage_switch")
	equal([item.ports, item.watts], [8, 0.0], "the fields")
	equal(Equipment.of([item, item, _shop().find("garage_fan")] as Array[StoreItem]).ports, 16, "two switches")


func test_no_equipment_changes_nothing() -> void:
	var s: GameState = _garage(1, 1000.0)
	equal([s.power_limit(), s.equipment_watts(), s.machine_cut(), s.heat_change()],
			[RoomPower.LIMIT_W, 0.0, 0.0, 0.0], "the values")
	near(s.temperature(), 28.0, 1e-9, "the room")


func test_the_cuts_multiply() -> void:
	var s: GameState = _garage(1, 1000.0)
	_own(s, ["garage_fan", "garage_vent"])
	near(s.heat_change(), -0.325, 1e-9, "the fan and the vent")
	near(s.temperature(), 20.0 + 8.0 * 0.675, 1e-9, "the room")
	near(s.power_watts(), 1140.0, 1e-9, "the watts of all")
	near(s.temperature_at(2140.0), 20.0 + 16.0 * 0.675, 1e-9, "the room with 1,000 W more")


func test_a_desk_plant_and_a_fan_multiply() -> void:
	var s: GameState = _garage(1, 1000.0)
	_own(s, ["plant", "garage_fan"])
	near(s.heat_change(), 0.98 * 0.9 - 1.0, 1e-9, "both")


func test_rack_fans_cool_each_pc() -> void:
	var s: GameState = _garage(1, 1000.0)
	near(s.machines[0].temperature(20.0), 20.0 + 28.0 + 55.0, 1e-9, "before")
	_own(s, ["garage_rackfans"])
	equal(s.machine_cut(), 0.35, "the cut")
	near(s.machines[0].temperature(20.0), 20.0 + 28.0 + 55.0 * 0.65, 1e-9, "after")
	_add(s, 618.0)
	near(s.machines[1].busy_temperature(20.0), 20.0 + 28.0 + 33.99 * 0.65, 1e-9, "a new PC")
	for machine: Machine in s.machines:
		machine.job = Machine.Job.IDLE
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	near(again.machines[1].busy_temperature(20.0), 20.0 + 28.0 + 33.99 * 0.65, 1e-9, "a load")


## Eight PCs with two strong cards each are the full garage.
func test_all_equipment_makes_a_full_garage_fast() -> void:
	var s: GameState = _garage(8, 618.0)
	near(_speed(s), 0.5, 1e-9, "the speed with no equipment")
	_own(s, IDS)
	check(_speed(s) >= 0.85, "the speed with all equipment is %.3f" % _speed(s))
	s.step_hour()
	check(s.breaker_on, "two circuits hold all of it")


func test_the_air_conditioner_trips_the_breaker() -> void:
	var s: GameState = _garage(5, 600.0)
	s.step_hour()
	check(s.breaker_on, "3,000 W")
	_own(s, ["garage_ac"])
	var events: Array[Dictionary] = []
	s.happened.connect(func(event: Dictionary) -> void: events.append(event))
	s.step_hour()
	check(not s.breaker_on, "3,900 W")
	equal([events[0]["type"], events[0]["watts"], events[0]["limit"]],
			["breaker_tripped", 3900, 3680], "the event")
	equal([s.power_watts(), s.equipment_watts()], [0.0, 0.0], "nothing draws power")
	_own(s, ["garage_circuit"])
	equal(s.power_limit(), 7360.0, "two circuits")
	equal(s.reset_breaker(), "", "reset")
	s.step_hour()
	check(s.breaker_on, "the second circuit holds it")


func test_equipment_costs_electricity() -> void:
	var s: GameState = _garage(1, 1000.0)
	_own(s, ["garage_ac"])
	near(s.cost_per_hour, Market.electricity(1900.0), 1e-9, "the cost of one hour")


## The store shows this before the player pays.
func test_the_preview_of_a_purchase() -> void:
	var s: GameState = _garage(5, 600.0)
	var before: Dictionary = s.to_dict()
	near(s.equipment_preview("")["hottest_c"], 20.0 + 24.0 + 28.0 + 33.0, 1e-9, "now")
	var ac: Dictionary = s.equipment_preview("garage_ac")
	near(ac["hottest_c"], 20.0 + 12.0 + 28.0 + 33.0, 1e-9, "cooler")
	equal([ac["watts"], ac["limit_w"]], [3900.0, 3680.0], "it trips the breaker")
	equal(s.equipment_preview("garage_circuit")["limit_w"], 7360.0, "the second circuit")
	equal(s.to_dict(), before, "the preview changes nothing")
	near(s.temperature(), 44.0, 1e-9, "the room")
	near(s.machines[0].temperature(20.0), 81.0, 1e-9, "the PC")


func test_the_bench_knows_the_rack_fans() -> void:
	var s: GameState = _garage(1, 1000.0)
	var build: PcBuild = s.machines[0].build
	equal(BenchTest.run(build, 20.0).size(), 1, "too hot")
	equal(BenchTest.run(build, 20.0, -0.9, 0.5).size(), 0, "good with much equipment")


func _speed(s: GameState) -> float:
	return RoomPower.speed_factor(s.machines[0].temperature(s.temperature()))


func _own(s: GameState, ids: Array[String]) -> void:
	s.cash = 1e6
	for id: String in ids:
		equal(s.buy_item(id), "", "buy %s" % id)


func _garage(count: int, watts: float) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type, {"launch": "2019-01-01", "watts": 0, "capacity_w": 5000}))
	var s: GameState = GameState.create(parts, 1, _shop())
	for i: int in count:
		_add(s, watts)
	return s


## A PC that needs this many watts at work, and that works.
func _add(s: GameState, watts: float) -> void:
	var card: String = "gpu_%d" % roundi(watts)
	if s.catalog.find(card) == null:
		s.catalog.add(TestParts.make("gpu", {
			"id": card, "launch": "2019-01-01", "watts": watts - PcBuild.BASE_WATTS}))
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		var id: String = card if type == "gpu" else type
		s.inventory.append(id)
		build.place(s.catalog.find(id))
	equal(s.assemble(build, "Rig"), "", "assemble")
	s.machines[-1].job = Machine.Job.SERVE


func _shop() -> ItemCatalog:
	var shop: ItemCatalog = ItemCatalog.from_text(JSON.stringify([
		_data("garage_fan", 0.10, 0.0, 50.0, 0.0), _data("garage_vent", 0.25, 0.0, 90.0, 0.0),
		_data("garage_rackfans", 0.0, 0.35, 60.0, 0.0), _data("garage_ac", 0.5, 0.0, 900.0, 0.0),
		_data("garage_circuit", 0.0, 0.0, 0.0, 3680.0),
		{"id": "garage_switch", "kind": "garage", "name": "Switch", "price": 100, "ports": 8},
		{"id": "plant", "kind": "desk", "name": "Plant", "price": 1, "value": "room_heat",
			"amount": -0.02},
	]))
	equal(shop.errors, PackedStringArray(), "the items of the test")
	return shop


func _data(id: String, room_cut: float, machine_cut: float, watts: float,
		limit_w: float) -> Dictionary:
	return {
		"id": id, "kind": "garage", "name": id, "price": 100, "room_cut": room_cut,
		"machine_cut": machine_cut, "watts": watts, "limit_w": limit_w,
	}
