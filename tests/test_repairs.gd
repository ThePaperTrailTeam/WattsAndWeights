extends TestCase
## The broken PCs of the customers.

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


## A new part of the same type is not dead.
func test_the_bench_finds_the_dead_part() -> void:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	var job: RepairJob = _book(["a"]).find("a")
	var pc: PcBuild = job.build(parts)
	var issues: Array[BuildIssue] = BenchTest.run(pc, 20.0, 0.0, 0.0, job.dead_ids())
	equal([issues.size(), issues[0].code, issues[0].slot], [1, "dead_part", "memory"], "the part")
	check(issues[0].message.contains("Test memory"), issues[0].message)
	check(RepairJob.is_dead(pc.remove("memory", 0)), "the mark")
	pc.place(parts.find("memory"))
	equal(BenchTest.run(pc, 20.0, 0.0, 0.0, job.dead_ids()).size(), 0, "a new part works")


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


func _offers(book: RepairBook, seed_value: int, count: int) -> Array[String]:
	var ids: Array[String] = []
	for index: int in count:
		ids.append(book.offer(seed_value, 5 + index * 5).id)
	return ids


func _book(ids: Array[String]) -> RepairBook:
	return RepairBook.from_text(JSON.stringify(ids.map(_data)))


func _data(id: String) -> Dictionary:
	return {
		"id": id, "parts": PcBuild.SLOTS.duplicate(), "dead": ["memory"], "open": ["memory"],
		"min_tflops": 1.3, "min_vram_gb": 6, "pay": 100,
	}
