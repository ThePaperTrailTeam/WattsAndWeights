extends TestCase
## The broken PCs of the customers.

const PAST: String = "2019-01-01"
## The ids that the texts use.
const IDS: Array[String] = [
	"dead_memory", "dead_drive", "dead_cooler", "dead_supply", "dead_card", "dead_processor",
	"dead_board", "small_supply", "missing_memory", "more_speed", "more_card_memory",
	"office_to_games",
]


func test_the_file_of_the_game_is_good() -> void:
	var book: RepairBook = RepairBook.standard()
	equal(book.errors, PackedStringArray(), "no error")
	equal(book.all().map(func(job: RepairJob) -> String: return job.id), IDS, "the ids")
	var parts: Catalog = Catalog.load_dir("res://data/parts")
	for job: RepairJob in book.all():
		check(job.build(parts) != null, "%s: the parts are in the shop and fit" % job.id)
		var s: GameState = _with_repair(job, parts)
		check(s.repair_finish_problem(job.build(parts)) != "", "%s: it is broken" % job.id)


## No repair can lose money for a player who buys the cheapest correct part.
func test_each_repair_has_a_fix_that_pays() -> void:
	var parts: Catalog = Catalog.load_dir("res://data/parts")
	for job: RepairJob in RepairBook.standard().all():
		var price: float = _cheapest_fix(job, parts)
		check(is_finite(price), "%s: no fix" % job.id)
		var profit: float = job.pay - price
		check(profit >= 25.0 and profit <= 90.0, "%s: the fix costs %.0f, and the pay is %.0f" % [
			job.id, price, job.pay])


func test_a_bad_repair_does_not_enter() -> void:
	var good: Dictionary = _data("a")
	equal(RepairBook.from_text(JSON.stringify([good])).errors, PackedStringArray(), "the good one")
	for change: Array in [
			["id", ""], ["id", 7], ["parts", []], ["parts", [7]], ["parts", null], ["dead", ["x"]],
			["dead", ["memory", "memory"]], ["dead", "memory"], ["open", []], ["open", ["hat"]],
			["min_tflops", -1], ["min_vram_gb", "6"], ["pay", null], ["pay", -5]]:
		var bad: Dictionary = good.duplicate()
		bad[change[0]] = change[1]
		var book: RepairBook = RepairBook.from_text(JSON.stringify([bad]))
		equal([book.errors.size(), book.all().size()], [1, 0], "%s = %s" % change)
	equal(RepairBook.from_text(JSON.stringify([good, good])).errors.size(), 1, "the same id")
	for text: String in ["", "{}", "[7]"]:
		equal(RepairBook.from_text(text).errors.size(), 1, "the text " + text)


func test_the_same_seed_gives_the_same_offers() -> void:
	var texts: String = FileAccess.get_file_as_string(RepairBook.FILE)
	var first: Array[String] = _offers(RepairBook.from_text(texts), 7, 10)
	equal(_offers(RepairBook.from_text(texts), 7, 10), first, "ten offers")
	check(_offers(RepairBook.from_text(texts), 8, 10) != first, "a different seed")
	var book: RepairBook = RepairBook.from_text(texts)
	book.offer(8, 200)
	equal(_offers(book, 7, 10), first, "after a question for a later day")


func test_no_repair_comes_again_before_all_others() -> void:
	var book: RepairBook = _book(["a", "b", "c", "d"])
	for seed_value: int in 30:
		var ids: Array[String] = _offers(book, seed_value, 12)
		for start: int in [0, 4, 8]:
			var turn: Array[String] = ids.slice(start, start + 4)
			turn.sort()
			equal(turn, ["a", "b", "c", "d"] as Array[String], "one round")
		for index: int in range(1, ids.size()):
			check(ids[index] != ids[index - 1], "two times in a row with the seed %d" % seed_value)


func test_an_offer_starts_on_day_5_and_stays_5_days() -> void:
	var s: GameState = _state()
	equal(s.repair_offer(), null, "day 0")
	_to_day(s, 5)
	var first: RepairJob = s.repair_offer()
	check(first != null, "day 5")
	equal(s.repair_days_left(), 5, "days left")
	_to_day(s, 9)
	equal(s.repair_offer(), first, "day 9")
	equal(s.repair_days_left(), 1, "days left")
	_to_day(s, 10)
	check(s.repair_offer() != first, "the next one")


func test_no_offer_before_the_first_own_pc() -> void:
	var s: GameState = _state(false)
	_to_day(s, 5)
	equal([s.repair_offer(), s.repair_days_left()], [null, 0], "no PC")
	check(s.take_repair() != "", "nothing to take")
	check(s.refuse_repair() != "", "nothing to refuse")


func test_a_refused_offer_does_not_come_back() -> void:
	var s: GameState = _state()
	_to_day(s, 6)
	equal(s.refuse_repair(), "", "refuse")
	equal([s.repair_offer(), s.repair], [null, null], "gone")
	_to_day(s, 10)
	check(s.repair_offer() != null, "the next one")


func test_only_one_repair_at_a_time() -> void:
	var s: GameState = _state()
	_to_day(s, 5)
	var job: RepairJob = s.repair_offer()
	equal(s.take_repair(), "", "take")
	equal([s.repair, s.repair_offer()], [job, null], "taken")
	_to_day(s, 10)
	check(s.repair_offer() != null, "the next offer shows")
	check(s.take_repair() != "", "the workbench is full")
	equal(s.repair, job, "the first repair stays, with no limit of time")
	equal(s.give_back_repair(), "", "give back")
	equal([s.repair, s.repairs_done], [null, 0], "no repair")
	equal(s.take_repair(), "", "take the next one")


func test_a_complete_repair() -> void:
	var s: GameState = _state()
	var job: RepairJob = _take(s, _data("a"))
	var pc: PcBuild = job.build(s.catalog)
	check(s.repair_finish_problem(pc).contains("bench"), s.repair_finish_problem(pc))
	pc.remove("memory", 0)
	check(s.repair_finish_problem(pc).contains("no memory"), s.repair_finish_problem(pc))
	pc.place(s.catalog.find("memory"))
	check(s.repair_finish_problem(pc).contains("do not own"), s.repair_finish_problem(pc))
	s.inventory.append_array(["memory", "gpu"] as Array[String])
	equal(s.repair_finish_problem(pc), "", "good")
	var cash: float = s.cash
	equal(s.finish_repair(pc), "", "finish")
	equal(s.inventory, ["gpu"] as Array[String], "only the new part goes to the customer")
	equal([s.cash, s.repairs_done, s.repair], [cash + 100.0, 1, null], "the pay")
	equal(s.ledger.day_total(s.hour / 24, "repairs"), 100.0, "the ledger")
	equal(s.machines.size(), 1, "the PC of the customer is not on the shelf")
	check(s.finish_repair(pc) != "", "a second time")
	equal(s.cash, cash + 100.0, "one pay")


func test_a_refused_finish_changes_nothing() -> void:
	var s: GameState = _state()
	var job: RepairJob = _take(s, _data("a"))
	var before: Dictionary = s.to_dict()
	check(s.finish_repair(job.build(s.catalog)) != "", "still broken")
	check(s.finish_repair(PcBuild.new()) != "", "an empty PC")
	equal(s.to_dict(), before, "nothing changed")


## The player has the same card, so only the rule of the customer can stop this.
func test_a_good_part_of_the_customer_must_stay() -> void:
	var s: GameState = _state()
	var job: RepairJob = _take(s, _data("a"))
	s.inventory.append_array(["memory", "weak"] as Array[String])
	var pc: PcBuild = _fixed(s, job)
	pc.remove("gpu", 0)
	check(s.repair_finish_problem(pc).contains("Test gpu"), s.repair_finish_problem(pc))
	pc.place(s.catalog.find("weak"))
	check(s.repair_finish_problem(pc).contains("Test gpu"), s.repair_finish_problem(pc))
	pc.place(s.catalog.find("gpu"))
	check(s.repair_finish_problem(pc).contains("Weak"), s.repair_finish_problem(pc))
	pc.remove("gpu", 0)
	equal(s.repair_finish_problem(pc), "", "the old card is back")


func test_a_worse_card_is_not_a_fix() -> void:
	var s: GameState = _state()
	var d: Dictionary = _data("a")
	d["dead"] = ["gpu"]
	d["open"] = ["gpu"]
	var job: RepairJob = _take(s, d)
	s.inventory.append_array(["weak", "small", "gpu"] as Array[String])
	var pc: PcBuild = job.build(s.catalog)
	pc.remove("gpu", 0)
	check(s.repair_finish_problem(pc).contains("card"), s.repair_finish_problem(pc))
	pc.place(s.catalog.find("weak"))
	check(s.repair_finish_problem(pc).contains("Weak"), s.repair_finish_problem(pc))
	check(s.repair_finish_problem(pc).contains("TFLOPS"), s.repair_finish_problem(pc))
	pc.remove("gpu", 0)
	pc.place(s.catalog.find("small"))
	check(s.repair_finish_problem(pc).contains("Small"), s.repair_finish_problem(pc))
	check(s.repair_finish_problem(pc).contains("GB"), s.repair_finish_problem(pc))
	pc.remove("gpu", 0)
	pc.place(s.catalog.find("gpu"))
	equal(s.repair_finish_problem(pc), "", "a new card of the same type")


func test_a_weak_supply_is_not_a_fix_but_heat_is_no_problem() -> void:
	var s: GameState = _state()
	var d: Dictionary = _data("a")
	d["parts"][-1] = "tiny"
	d["dead"] = []
	d["open"] = ["psu"]
	var job: RepairJob = _take(s, d)
	var pc: PcBuild = job.build(s.catalog)
	check(s.repair_finish_problem(pc).contains("power supply"), s.repair_finish_problem(pc))
	s.inventory.append("psu")
	pc.place(s.catalog.find("psu"))
	equal(s.repair_finish_problem(pc), "", "a stronger supply")
	d["parts"][6] = "hot"
	s.repair = RepairJob.from_dict(d)
	pc = s.repair.build(s.catalog)
	s.inventory.append("big")
	pc.place(s.catalog.find("big"))
	equal(BenchTest.run(pc, 20.0)[0].code, "too_hot", "the PC is hot")
	equal(s.repair_finish_problem(pc), "", "the customer has an open window")


func test_a_part_on_its_way_is_not_here() -> void:
	var s: GameState = _state()
	var job: RepairJob = _take(s, _data("a"))
	s.buy("memory")
	check(s.repair_finish_problem(_fixed(s, job)).contains("on its way"), "in delivery")


func test_the_bench_finds_the_dead_part() -> void:
	var s: GameState = _state()
	var job: RepairJob = _take(s, _data("a"))
	var issues: Array[BuildIssue] = BenchTest.run(job.build(s.catalog), 20.0, 0.0, 0.0, job.dead_ids())
	equal(issues.size(), 1, "one issue")
	equal([issues[0].code, issues[0].slot], ["dead_part", "memory"], "the part")
	check(issues[0].message.contains("Test memory"), issues[0].message)
	equal(BenchTest.run(_fixed(s, job), 20.0, 0.0, 0.0, job.dead_ids()).size(), 0,
			"a new part of the same type works")
	check(RepairJob.is_dead(job.build(s.catalog).parts_in("memory")[0]), "the mark")


func test_the_pc_of_the_customer_uses_nothing() -> void:
	var s: GameState = _state()
	var watts: float = s.power_watts()
	_take(s, _data("a"))
	equal([s.power_watts(), s.machines.size(), s.inventory.size()], [watts, 1, 0], "nothing")


func test_a_repair_is_in_the_save_data() -> void:
	var s: GameState = _state()
	_to_day(s, 5)
	equal(s.take_repair(), "", "take")
	s.repairs_done = 3
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	check(again != null, "it loads")
	again.repair_book = s.repair_book
	equal(again.to_dict(), s.to_dict(), "all values")
	equal([again.repair.id, again.repair_offer()], [s.repair.id, null], "the same repair")
	equal(again.repair.to_dict(), s.repair.to_dict(), "with its parts")


## An offer with a part that the shop does not have cannot be done.
func test_an_offer_needs_parts_that_exist() -> void:
	var s: GameState = _state()
	s.repair_book = RepairBook.standard()
	_to_day(s, 5)
	equal(s.repair_offer(), null, "the test shop has no part of the game")


## The lowest price of new parts that makes this PC complete. It tries each mix of the old and
## of up to two new parts in each open slot.
func _cheapest_fix(job: RepairJob, parts: Catalog) -> float:
	var s: GameState = _with_repair(job, parts)
	for part_id: String in ["cpu", "motherboard", "cooler", "memory", "storage", "gpu", "psu", "case"]:
		for part: Part in parts.of_type(part_id):
			s.inventory.append_array([part.id, part.id] as Array[String])
	var mixes: Array[Array] = [[]]
	for slot: String in job.open:
		var more: Array[Array] = []
		for mix: Array in mixes:
			for choice: Array in _choices(job.build(parts).parts_in(slot), parts.of_type(slot), slot):
				more.append(mix + choice)
		mixes = more
	var best: float = INF
	for mix: Array in mixes:
		var pc: PcBuild = job.build(parts)
		for slot: String in job.open:
			while pc.remove(slot, 0) != null:
				pass
		var price: float = 0.0
		var fits: bool = true
		for pair: Array in mix:
			price += pair[1]
			fits = fits and pc.place(pair[0]) == null
		if fits and price < best and s.repair_finish_problem(pc).is_empty():
			best = price
	return best


## Each choice is a list of pairs: the part, and what the player pays for it.
func _choices(old: Array[Part], fresh: Array[Part], slot: String) -> Array[Array]:
	var pairs: Array[Array] = []
	for part: Part in old:
		pairs.append([part, 0.0])
	for part: Part in fresh:
		pairs.append([part, part.price])
		if PcBuild.MANY.has(slot):
			pairs.append([part, part.price])
	var found: Array[Array] = [[]]
	for a: int in pairs.size():
		found.append([pairs[a]])
		if PcBuild.MANY.has(slot):
			for b: int in range(a + 1, pairs.size()):
				found.append([pairs[a], pairs[b]])
	return found


func _offers(book: RepairBook, seed_value: int, count: int) -> Array[String]:
	var ids: Array[String] = []
	for index: int in count:
		ids.append(book.offer(seed_value, 5 + index * 5).id)
	return ids


func _to_day(s: GameState, day: int) -> void:
	while s.hour < day * 24:
		s.step_hour()


func _take(s: GameState, d: Dictionary) -> RepairJob:
	s.repair_book = RepairBook.from_text(JSON.stringify([d]))
	_to_day(s, 5)
	equal(s.take_repair(), "", "take the repair")
	return s.repair


## The PC of `_data` with new memory.
func _fixed(s: GameState, job: RepairJob) -> PcBuild:
	var pc: PcBuild = job.build(s.catalog)
	pc.remove("memory", 0)
	pc.place(s.catalog.find("memory"))
	return pc


func _with_repair(job: RepairJob, parts: Catalog) -> GameState:
	var s: GameState = GameState.create(parts, 1)
	s.repair = job
	return s


func _book(ids: Array[String]) -> RepairBook:
	return RepairBook.from_text(JSON.stringify(ids.map(_data)))


## A PC with dead memory.
func _data(id: String) -> Dictionary:
	return {
		"id": id, "parts": PcBuild.SLOTS.duplicate(), "dead": ["memory"], "open": ["memory"],
		"min_tflops": 1.3, "min_vram_gb": 6, "pay": 100,
	}


func _state(with_pc: bool = true) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type, {"launch": PAST}))
	parts.add(TestParts.make("gpu", {"id": "weak", "name": "Weak", "launch": PAST, "tflops": 1}))
	parts.add(TestParts.make("gpu", {"id": "small", "name": "Small", "launch": PAST, "vram_gb": 2}))
	parts.add(TestParts.make("gpu", {"id": "hot", "launch": PAST, "watts": 700}))
	parts.add(TestParts.make("psu", {"id": "tiny", "launch": PAST, "capacity_w": 200}))
	parts.add(TestParts.make("psu", {"id": "big", "launch": PAST, "capacity_w": 5000}))
	var s: GameState = GameState.create(parts, 1)
	s.repair_book = _book(["a", "b", "c", "d"])
	if with_pc:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			s.inventory.append(type)
			build.place(parts.find(type))
		equal(s.assemble(build, "Rig"), "", "assemble")
	return s
