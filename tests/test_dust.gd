extends TestCase
## Tests of the dust: how it grows, what it does, and who removes it.


func test_the_dust_does_nothing_in_the_first_month() -> void:
	var s: GameState = _state()
	_days(s, 28)
	check(s.dust().of(Site.GARAGE) > 0.1, "there is some dust")
	near(s.dust().warming(Site.GARAGE), 0.0, 1e-9, "it does no harm")
	check(not s.dust().clean_problem(s, Site.GARAGE).is_empty(), "there is nothing to clean")


func test_the_dust_makes_the_garage_warmer() -> void:
	var s: GameState = _state()
	var clean: float = s.temperature_at(500.0)
	s.dust().amounts[Site.GARAGE] = 1.0
	near(s.temperature_at(500.0), clean + Dust.WARMING, 1e-9, "the full amount")
	s.dust().amounts[Site.GARAGE] = Dust.HARMLESS
	near(s.temperature_at(500.0), clean, 1e-9, "a small amount")


func test_a_place_with_no_pc_gets_no_dust() -> void:
	var s: GameState = _state()
	s.machines.clear()
	_days(s, 10)
	near(s.dust().of(Site.GARAGE), 0.0, 1e-9, "no fans")


func test_the_dust_stops_at_the_full_amount() -> void:
	var s: GameState = _state()
	s.dust().amounts[Site.GARAGE] = 0.999
	_days(s, 5)
	near(s.dust().of(Site.GARAGE), 1.0, 1e-9, "the most")


func test_one_can_removes_the_dust() -> void:
	var s: GameState = _state()
	s.dust().amounts[Site.GARAGE] = 0.5
	s.cash = 1.0
	check(s.dust().clean(s, Site.GARAGE).contains("Compressed air"), "no money")
	near(s.dust().of(Site.GARAGE), 0.5, 1e-9, "the dust stays")
	s.cash = 100.0
	equal(s.dust().clean(s, Site.GARAGE), "", "the player cleans")
	near(s.cash, 100.0 - Dust.COST[Site.GARAGE], 1e-9, "the price")
	near(s.dust().of(Site.GARAGE), 0.0, 1e-9, "no dust")
	check(not s.dust().clean(s, Site.OFFICE).is_empty(), "there is no office")


func test_parts_die_more_often_in_dust() -> void:
	var s: GameState = _state()
	s.sites.append(Site.office())
	var office: Site = s.find_site(Site.OFFICE)
	near(FaultRules.rate_of(s, office), 1.0, 1e-9, "the usual rate")
	s.dust().amounts[Site.OFFICE] = 1.0
	near(FaultRules.rate_of(s, office), 1.0 + Dust.FAULTS, 1e-9, "the full amount")
	var counts: Array[int] = []
	for amount: float in [0.0, 1.0]:
		counts.append(_faults(amount))
	check(counts[1] > counts[0] * 1.5 and counts[1] < counts[0] * 2.6, "faults: %s" % [counts])


func test_the_technician_cleans() -> void:
	var s: GameState = _state()
	s.sites.append(Site.office())
	equal(s.hire(Staff.TECHNICIAN), "", "a technician")
	s.crew().by_hand[Crew.DUST] = Crew.BY_HAND[Crew.DUST]
	s.dust().amounts[Site.GARAGE] = Dust.TO_CLEAN - 0.1
	equal(s.crew().set_help(s, Crew.DUST, true), "", "the player asks")
	_days(s, 1)
	check(s.dust().of(Site.GARAGE) > 0.2, "it is not much yet")
	s.dust().amounts[Site.GARAGE] = Dust.TO_CLEAN
	_days(s, 1)
	check(s.dust().of(Site.GARAGE) < 0.05, "the technician cleaned")


func test_a_save_keeps_the_dust() -> void:
	var s: GameState = _state()
	s.dust().amounts[Site.GARAGE] = 0.37
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	near(again.dust().of(Site.GARAGE), 0.37, 0.0, "the same amount")


## The faults of 40 PCs in an office in 200 days, with a fixed amount of dust. A dead PC works again at once.
func _faults(amount: float) -> int:
	var s: GameState = _state()
	s.sites.append(Site.office())
	s.rng.seed = 5
	for index: int in 39:
		_add_pc(s)
	for machine: Machine in s.machines:
		machine.site_id = Site.OFFICE
	s.dust().amounts[Site.OFFICE] = amount
	var count: int = 0
	for hour: int in 200 * 24:
		s.hour = hour
		s._events.clear()
		FaultRules._step_faults(s)
		for machine: Machine in s.machines:
			if machine.dead_part != "":
				count += 1
				machine.dead_part = ""
			machine.is_on = true
		for site: Site in s.sites:
			site.breaker_on = true
	return count


func _state() -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"capacity_w": 900} if type == "psu" else {}))
	var s: GameState = GameState.create(catalog, 7)
	s.cash = 100000.0
	_add_pc(s)
	return s


func _add_pc(s: GameState) -> void:
	var machine: Machine = Machine.new()
	machine.id = s._take_id()
	machine.name = "PC %d" % machine.id
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(s.catalog.find(type))
	machine.build = build
	s.machines.append(machine)


func _days(s: GameState, count: int) -> void:
	for hour: int in count * 24:
		s.step_hour()
