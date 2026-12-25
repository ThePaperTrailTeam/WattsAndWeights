extends TestCase

const TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]


func test_valid_build_starts() -> void:
	var b: PcBuild = _full()
	check(b.can_start(), "starts")
	equal(b.issues().size(), 0, "no issue")


func test_wrong_socket() -> void:
	_both_orders(TestParts.make("cpu", {"socket": "LGA1700"}), TestParts.make("motherboard"),
			"socket_mismatch")


func test_wrong_memory() -> void:
	_both_orders(TestParts.make("memory", {"ddr": 5}), TestParts.make("motherboard"),
			"memory_mismatch")


func test_ddr_is_compared_as_a_number() -> void:
	var b: PcBuild = PcBuild.new()
	b.place(TestParts.make("motherboard", {"ddr": 4.0}))
	equal(b.place(TestParts.make("memory", {"ddr": 4})), null, "4 is 4.0")


func test_long_card() -> void:
	_both_orders(TestParts.make("gpu", {"length_mm": 400}), TestParts.make("case"),
			"card_too_long")


func test_tall_cooler() -> void:
	_both_orders(TestParts.make("cooler", {"height_mm": 180}), TestParts.make("case"),
			"cooler_too_tall")


func test_board_does_not_fit() -> void:
	_both_orders(TestParts.make("motherboard", {"form": "E-ATX"}), TestParts.make("case"),
			"board_does_not_fit")


func test_cooler_mismatch() -> void:
	_both_orders(TestParts.make("cooler", {"sockets": ["LGA1700"]}), TestParts.make("cpu"),
			"cooler_mismatch")


func test_no_free_slot_for_a_third_card() -> void:
	var b: PcBuild = PcBuild.new()
	b.place(TestParts.make("motherboard"))
	equal(b.place(TestParts.make("gpu", {"id": "g1"})), null, "first card")
	equal(b.place(TestParts.make("gpu", {"id": "g2"})), null, "second card")
	var issue: BuildIssue = b.place(TestParts.make("gpu", {"id": "g3"}))
	equal(issue.code if issue else "", "no_free_slot", "third card")
	equal(b.parts_in("gpu").size(), 2, "the third card is not there")


func test_the_reason_of_a_board_with_one_card_slot() -> void:
	var b: PcBuild = PcBuild.new()
	b.place(TestParts.make("motherboard", {"name": "Small board", "pcie_slots": 1}))
	b.place(TestParts.make("gpu", {"id": "g1"}))
	var issue: BuildIssue = b.place(TestParts.make("gpu", {"id": "g2"}))
	equal(issue.message if issue else "", "Small board has 1 PCIe slot, but the build has 2 cards.", "the reason")


func test_no_free_slot_when_the_board_comes_last() -> void:
	var b: PcBuild = PcBuild.new()
	for id: String in ["g1", "g2", "g3"]:
		equal(b.place(TestParts.make("gpu", {"id": id})), null, "card " + id)
	var issue: BuildIssue = b.place(TestParts.make("motherboard"))
	equal(issue.code if issue else "", "no_free_slot", "board with two slots")
	equal(b.parts_in("motherboard").size(), 0, "no board")


func test_no_free_slot_for_memory() -> void:
	var b: PcBuild = PcBuild.new()
	b.place(TestParts.make("motherboard", {"memory_slots": 4}))
	equal(b.place(TestParts.make("memory", {"id": "m1"})), null, "first kit")
	equal(b.place(TestParts.make("memory", {"id": "m2"})), null, "second kit")
	var issue: BuildIssue = b.place(TestParts.make("memory", {"id": "m3"}))
	equal(issue.code if issue else "", "no_free_slot", "third kit")
	equal(b.parts_in("memory").size(), 2, "two kits")


func test_a_failed_place_changes_nothing() -> void:
	var b: PcBuild = _full()
	var before: Array[Part] = b.all_parts()
	var price: float = b.price()
	check(b.place(TestParts.make("cpu", {"socket": "LGA1700", "id": "other"})) != null,
			"refused")
	equal(b.all_parts(), before, "same parts")
	equal(b.price(), price, "same price")


func test_the_issue_names_both_parts_and_both_values() -> void:
	var b: PcBuild = PcBuild.new()
	b.place(TestParts.make("motherboard", {"name": "Board X", "socket": "AM4"}))
	var issue: BuildIssue = b.place(TestParts.make("cpu", {"name": "Chip Y", "socket": "AM5"}))
	equal(issue.slot, "cpu", "slot")
	check(issue.blocks, "blocks")
	for word: String in ["Board X", "Chip Y", "AM4", "AM5"]:
		check(issue.message.contains(word), "message has " + word + ": " + issue.message)


func test_a_new_part_replaces_a_single_slot() -> void:
	var b: PcBuild = _full()
	equal(b.place(TestParts.make("cpu", {"id": "new"})), null, "replace")
	equal(b.parts_in("cpu").size(), 1, "one cpu")
	equal(b.parts_in("cpu")[0].id, "new", "new cpu")


func test_a_replacing_part_is_checked() -> void:
	var b: PcBuild = _full()
	check(b.place(TestParts.make("cpu", {"socket": "AM5", "id": "x"})) != null, "refused")
	equal(b.parts_in("cpu")[0].id, "cpu", "the old cpu stays")


func test_missing_part() -> void:
	var b: PcBuild = _full()
	var removed: Part = b.remove("memory", 0)
	equal(removed.type, "memory", "removed part")
	check(not b.can_start(), "does not start")
	var codes: Array[String] = _codes(b)
	equal(codes, ["missing_memory"] as Array[String], "codes")
	check(b.issues()[0].blocks, "blocks")
	equal(b.issues()[0].slot, "memory", "slot")


func test_each_required_slot_is_needed() -> void:
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "psu"]:
		var b: PcBuild = _full()
		b.remove(type, 0)
		check(not b.can_start(), type + " is needed")
		check(_codes(b).has("missing_" + type), "missing_" + type)


func test_a_card_is_not_needed() -> void:
	var b: PcBuild = _full()
	b.remove("gpu", 0)
	check(b.can_start(), "starts with no card")


func test_remove_with_a_bad_index_gives_null() -> void:
	var b: PcBuild = _full()
	equal(b.remove("gpu", 5), null, "too high")
	equal(b.remove("gpu", -1), null, "negative")
	equal(b.remove("toaster", 0), null, "unknown slot")
	equal(b.parts_in("gpu").size(), 1, "card stays")


func test_remove_one_of_many() -> void:
	var b: PcBuild = _full()
	b.place(TestParts.make("storage", {"id": "s2"}))
	equal(b.remove("storage", 0).id, "storage", "first")
	equal(b.parts_in("storage")[0].id, "s2", "second stays")


func test_weak_supply() -> void:
	var b: PcBuild = _full()
	b.place(TestParts.make("psu", {"capacity_w": 100, "id": "weak"}))
	check(b.load_watts() > 100.0, "load is over capacity")
	check(b.can_start(), "still starts")
	equal(b.issues().size(), 1, "one issue")
	var issue: BuildIssue = b.issues()[0]
	equal(issue.code, "supply_too_small", "code")
	check(not issue.blocks, "does not block")
	equal(issue.slot, "psu", "slot")


func test_a_supply_that_is_enough_gives_no_issue() -> void:
	var b: PcBuild = _full()
	var load_w: float = b.load_watts()
	b.place(TestParts.make("psu", {"capacity_w": load_w, "id": "exact"}))
	equal(b.issues().size(), 0, "load equals capacity")


func test_load_watts_adds_fifty() -> void:
	var b: PcBuild = PcBuild.new()
	equal(b.load_watts(), 50.0, "empty build")
	b.place(TestParts.make("cpu", {"watts": 65}))
	b.place(TestParts.make("gpu", {"watts": 120}))
	equal(b.load_watts(), 235.0, "65 + 120 + 50")


func test_price_is_the_sum() -> void:
	var b: PcBuild = PcBuild.new()
	equal(b.price(), 0.0, "empty")
	b.place(TestParts.make("cpu", {"price": 150.5}))
	b.place(TestParts.make("gpu", {"price": 300}))
	equal(b.price(), 450.5, "sum")


func test_all_parts_has_each_part() -> void:
	var b: PcBuild = _full()
	b.place(TestParts.make("gpu", {"id": "g2"}))
	equal(b.all_parts().size(), 9, "nine parts")


func test_parts_in_gives_a_copy() -> void:
	var b: PcBuild = _full()
	var list: Array[Part] = b.parts_in("gpu")
	list.clear()
	equal(b.parts_in("gpu").size(), 1, "the build keeps its card")


func test_an_unknown_type_is_refused() -> void:
	var b: PcBuild = PcBuild.new()
	var issue: BuildIssue = b.place(TestParts.make("toaster"))
	equal(issue.code if issue else "", "unknown_slot", "code")
	equal(b.all_parts().size(), 0, "nothing added")


## The second part must be refused, in each order.
func _both_orders(a: Part, b: Part, code: String) -> void:
	for first: Part in [a, b]:
		var second: Part = b if first == a else a
		var build: PcBuild = PcBuild.new()
		equal(build.place(first), null, "%s first: %s" % [code, first.type])
		var issue: BuildIssue = build.place(second)
		check(issue != null, "%s: %s second is refused" % [code, second.type])
		if issue:
			equal(issue.code, code, "code when %s comes second" % second.type)
			equal(issue.slot, second.type, "slot when %s comes second" % second.type)
			check(issue.blocks, "blocks")
		equal(build.all_parts().size(), 1, "the refused part is not in the build")


func _full() -> PcBuild:
	var b: PcBuild = PcBuild.new()
	for type: String in TYPES:
		equal(b.place(TestParts.make(type)), null, "place " + type)
	return b


func _codes(b: PcBuild) -> Array[String]:
	var codes: Array[String] = []
	for issue: BuildIssue in b.issues():
		codes.append(issue.code)
	return codes
