extends TestCase
## The server plans of the hall.

func test_a_plan_needs_a_hall() -> void:
	var s: GameState = _state()
	s.open_office()
	equal(s.save_plan(_build(s), "Bertha"), "You do not have a hall.", "no hall")
	s.open_hall()
	equal(s.save_plan(_build(s), "  Bertha "), "", "with a hall")
	equal([s.plan_book.plans.size(), s.plan_book.plans[0].name], [1, "Bertha"], "the plan")


func test_a_change_of_the_server_does_not_change_the_plan() -> void:
	var s: GameState = _hall(1)
	var machine: Machine = _add(s)
	s.save_plan(machine.build, "Bertha")
	var before: Array[String] = s.plan_book.plans[0].part_ids.duplicate()
	machine.build.remove("gpu", 0)
	machine.build.place(s.catalog.find("gpu_big"))
	equal(s.plan_book.plans[0].part_ids, before, "the plan is the same")


func test_a_plan_says_why_it_cannot_be_saved() -> void:
	var s: GameState = _hall(1)
	check(not s.save_plan(PcBuild.new(), "Bertha").is_empty(), "no parts")
	check(s.save_plan(_build(s, "case"), "Bertha").contains("server case"), "a PC of the garage")
	check(s.save_plan(_build(s), "   ").contains("name"), "no name")
	equal(s.save_plan(_build(s), "Bertha"), "", "a plan")
	check(s.save_plan(_build(s), "Second").contains("Bertha has the same parts"), "the same parts")
	check(s.save_plan(_build(s, "case_rack", "gpu_big"), "bertha").contains("already"), "the same name")
	equal(s.plan_book.plans.size(), 1, "a refused command changes nothing")


func test_the_book_holds_eight_plans() -> void:
	var s: GameState = _hall(1)
	for i: int in PlanBook.MAX_PLANS + 1:
		s.catalog.add(TestParts.make("gpu", {"id": "gpu_%d" % i}))
	for i: int in PlanBook.MAX_PLANS:
		equal(s.save_plan(_build(s, "case_rack", "gpu_%d" % i), "Plan %d" % i), "", "plan %d" % i)
	var more: PcBuild = _build(s, "case_rack", "gpu_%d" % PlanBook.MAX_PLANS)
	check(s.save_plan(more, "More").contains("8 plans"), "full")
	equal(s.delete_plan(s.plan_book.plans[0].id), "", "a delete")
	equal(s.save_plan(more, "More"), "", "one place is free")


func test_a_plan_gets_a_new_name() -> void:
	var s: GameState = _hall(1)
	var id: int = _plan(s)
	s.save_plan(_build(s, "case_rack", "gpu_big"), "Other")
	equal(s.rename_plan(id, "A name that is much too long"), "", "a long name")
	equal(s.plan_book.find(id).name, "A name that is m", "it is cut")
	equal(s.rename_plan(id, "a NAME that is m"), "", "its own name is not a problem")
	check(s.rename_plan(id, "other").contains("already"), "the name of a different plan")
	check(not s.rename_plan(id, "").is_empty(), "no name")
	check(not s.rename_plan(999, "X").is_empty() and not s.delete_plan(999).is_empty(), "no such plan")


func test_a_save_keeps_the_plans() -> void:
	var s: GameState = _hall(1)
	_plan(s)
	var again: GameState = _read(s, s.to_dict())
	equal(JSON.stringify(again.to_dict()["plans"]) if again else "", JSON.stringify(s.to_dict()["plans"]), "the plans")


func test_a_damaged_plan_does_not_damage_the_save() -> void:
	var s: GameState = _hall(1)
	_plan(s)
	for change: Dictionary in [{"name": 4}, {"name": " "}, {"parts": "gpu"}, {"parts": ["gone"]}, {"parts": []},
			{"id": -1}, {"id": 1000000}, {"ordered": 0.5}]:
		var saved: Dictionary = s.to_dict()
		saved["plans"][0].merge(change, true)
		var again: GameState = _read(s, saved)
		check(again != null and again.plan_book.plans.is_empty(), "the plan goes: %s" % change)
		check(again != null and again.load_notice.contains("server plans"), "a notice: %s" % change)
	for value: Variant in [null, 7, "text", [3]]:
		var saved: Dictionary = s.to_dict()
		saved["plans"] = value
		check(_read(s, saved) != null, "a list with the wrong type: %s" % [value])


# ---------------------------------------------------------------- helpers

func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	parts.add(TestParts.make("gpu", {"id": "gpu_big", "watts": 150}))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.hour = 40 * 24 + 10
	return s


## A company with a hall that has this many racks.
func _hall(racks: int) -> GameState:
	var s: GameState = _state()
	s.open_office()
	s.open_hall()
	for i: int in racks - 1:
		s.find_site(Site.HALL).racks.append(Site.Rack.new())
	return s


func _build(s: GameState, case_id: String = "case_rack", card_id: String = "gpu") -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(s.catalog.find({"case": case_id, "gpu": card_id}.get(type, type)))
	return build


func _plan(s: GameState) -> int:
	equal(s.save_plan(_build(s), "Bertha"), "", "a plan")
	return s.plan_book.plans[-1].id


func _give_parts(s: GameState) -> void:
	for part: Part in _build(s).all_parts():
		s.inventory.append(part.id)


func _add(s: GameState) -> Machine:
	_give_parts(s)
	equal(s.assemble(_build(s), "PC", Site.HALL), "", "a server")
	return s.machines[-1]


## The state as a file gives it: JSON has only floats.
func _read(s: GameState, saved: Dictionary) -> GameState:
	return GameState.from_dict(JSON.parse_string(JSON.stringify(saved)), s.catalog, s.item_catalog, s.internet.plans)
