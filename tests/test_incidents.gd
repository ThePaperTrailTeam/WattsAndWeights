extends TestCase
## Tests of the reports about the large failures.


func test_each_failure_gives_a_chain_of_causes() -> void:
	var s: GameState = _state()
	s.open_office()
	var pc: Machine = s.machines[0]
	var of_pc: Dictionary = {"machine": pc.name, "machine_id": pc.id, "part": "A card", "has_spare": false, "hours": 900}
	for event: Dictionary in [
			{"type": "breaker_tripped", "watts": 2000, "limit": 1800},
			{"type": "office_tripped", "site": Site.OFFICE, "rack": 1, "watts": 3000, "limit": 2500},
			{"type": "office_tripped", "site": Site.OFFICE, "rack": 0, "watts": 9000, "limit": 8000},
			{"type": "supply_overload", "machine": pc.name, "watts": 700, "capacity": 600},
			of_pc.merged({"type": "pc_fault"}), {"type": "power_cut", "site": Site.OFFICE, "hours": 2, "until": "04:00"},
			{"type": "line_out", "provider": "Line", "hours": 3, "until": "04:00"},
			{"type": "data_case", "name": "Model", "source": "A forum", "cost": 300}]:
		s.incidents().reports.clear()
		s.incidents().mail(s, event)
		equal(s.incidents().reports.size(), 1, event["type"])
		var lines: PackedStringArray = s.incidents().reports[0].lines
		check(lines.size() >= 3 and lines.size() <= 5, "%s has %d lines" % [event["type"], lines.size()])
		check(lines[-1].begins_with("What helps"), "the last line of " + event["type"])
		check(not "".join(lines).contains("%"+"d"), "all values")


func test_the_report_of_a_part_names_the_dust() -> void:
	var s: GameState = _state()
	var event: Dictionary = {
		"type": "pc_fault", "machine": "PC 1", "machine_id": s.machines[0].id, "part": "A card", "has_spare": true, "hours": 0}
	s.incidents().mail(s, event)
	equal(s.incidents().reports.size(), 0, "a normal fault with a spare part is no large failure")
	s.dust().amounts[Site.GARAGE] = 0.9
	s.incidents().mail(s, event)
	check("".join(s.incidents().reports[0].lines).contains("90 percent"), "the dust")
	s.incidents().mail(s, event)
	equal(s.incidents().reports.size(), 1, "one report for the same failure")
	s.hour += Incidents.AGAIN
	s.incidents().mail(s, event)
	equal(s.incidents().reports.size(), 2, "later, a new one")


func test_a_trip_in_the_game_gives_a_report() -> void:
	var s: GameState = _state()
	equal(s.rent_out(s.machines[0].id), "", "a job")
	s.machines[0].load_watts = 5000.0
	s.machines[0].supply_watts = 6000.0
	s.step_hour()
	check(not s.breaker_on, "the breaker")
	equal(s.incidents().reports.size(), 1, "one report")
	check(s.incidents().reports[0].lines[1].contains("PC 1"), s.incidents().reports[0].lines[1])


func test_the_save_has_the_reports() -> void:
	var s: GameState = _state()
	for i: int in Incidents.MOST + 5:
		s.incidents().mail(s, {"type": "supply_overload", "machine": "PC %d" % i, "watts": 700, "capacity": 600})
	equal(s.incidents().reports.size(), Incidents.MOST, "the old ones go away")
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict(), "", true, true))
	var again: GameState = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
	equal(again.incidents().to_dict(), s.incidents().to_dict(), "all values")
	for bad: Variant in [null, 3, [{"hour": 1}], [{"hour": 0, "title": "T", "lines": [1]}], [{"hour": 99999, "title": "T", "lines": []}]]:
		again.incidents().read({"reports": bad}, again)
		equal(again.incidents().reports.size(), 0, str(bad))


func _state() -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type))
	var s: GameState = GameState.create(catalog, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 100000.0
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids():
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "PC 1"), "", "a PC")
	return s
