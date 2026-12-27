extends TestCase
## The parts of a server: which parts are for the data center only, and the rules of a server
## case. Each test builds its parts.


func _catalog(parts: Array[Part]) -> Catalog:
	var catalog: Catalog = Catalog.new()
	for part: Part in parts:
		catalog.add(part)
	return catalog


func _ids(parts: Array[Part]) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in parts:
		ids.append(part.id)
	return ids


## A part with the mark of a server part in its data.
func _marked(type: String, id: String) -> Part:
	var part: Part = TestParts.make(type, {"id": id})
	part.is_marked_server = true
	return part


func test_a_server_case_goes_in_a_rack_and_a_rack_case_is_no_server_case() -> void:
	var box: Part = TestParts.server_case()
	equal(_catalog([box]).errors, PackedStringArray(), "the case is correct")
	check(box.is_rack() and box.is_server(), "a server case has the shape of a rack case")
	check(not TestParts.rack_case().is_server(), "a rack case is for the office")
	check(not TestParts.make("case").is_server(), "a tower is for the garage")


func test_a_server_case_gives_its_places_for_supplies() -> void:
	for value: Variant in [0, -1, "two", null]:
		equal(_catalog([TestParts.server_case({"supply_places": value})]).errors.size(), 1, "%s places" % value)
	equal(_catalog([TestParts.server_case({"rack_units": 0})]).errors.size(), 1, "it has the specs of a rack case too")


func test_a_part_with_the_mark_or_a_card_with_no_fan_is_a_server_part() -> void:
	check(_marked("cpu", "a").is_server(), "a processor with the mark")
	check(_marked("cpu", "a").copy("b").is_server(), "and its copy")
	check(not TestParts.make("cpu").is_server(), "a processor with no mark")
	check(TestParts.make("gpu", {"fans": 0}).is_server(), "a card with no fan")
	check(not TestParts.make("gpu", {"fans": 1}).is_server(), "a card with a fan")


func test_the_catalog_reads_the_mark_of_a_server_part() -> void:
	var d: Dictionary = {
		"id": "a", "type": "storage", "name": "A", "maker": "B", "launch": "2020-01-01",
		"source": "https://example.com", "price": 1, "watts": 1, "specs": {"size_gb": 1},
		"server": true,
	}
	check(Catalog.from_text(JSON.stringify([d])).find("a").is_server(), "with the field")
	d["server"] = "yes"
	equal(Catalog.from_text(JSON.stringify([d])).errors.size(), 1, "only true or false")


func test_only_the_data_center_gets_the_server_parts() -> void:
	var catalog: Catalog = _catalog([
		TestParts.make("case"), TestParts.rack_case(), TestParts.server_case(),
		TestParts.make("gpu"), TestParts.make("gpu", {"id": "bare", "fans": 0}),
		TestParts.make("cpu"), _marked("cpu", "epyc")])
	equal(_ids(catalog.of_type("case")), ["case"] as Array[String], "the garage")
	equal(_ids(catalog.of_type("case", true)), ["case", "case_rack"] as Array[String], "the office")
	equal(_ids(catalog.of_type("gpu", true)), ["gpu"] as Array[String], "the cards of the office")
	equal(_ids(catalog.of_type("cpu")), ["cpu"] as Array[String], "the processors of the garage")
	equal(_ids(catalog.for_hall("case")), ["case", "case_rack", "case_server"] as Array[String], "the data center")
	equal(_ids(catalog.for_hall("gpu")), ["gpu", "bare"] as Array[String], "its cards")
	equal(_ids(catalog.for_hall("cpu")), ["cpu", "epyc"] as Array[String], "its processors")
	check(catalog.find("epyc") != null, "a saved server finds its parts")


func test_a_card_with_no_fan_needs_the_air_of_a_server_case() -> void:
	var bare: Part = TestParts.make("gpu", {"name": "Bare card", "fans": 0})
	for box: Part in [TestParts.make("case"), TestParts.rack_case()]:
		var card_last: PcBuild = PcBuild.new()
		card_last.place(box)
		var issue: BuildIssue = card_last.place(bare)
		equal(issue.code if issue else "", "card_needs_air", "the card after %s" % box.id)
		equal(issue.message if issue else "", "Bare card has no fan. It needs a server case, which blows air through the card. Test case is not a server case.", "the text")
		equal(card_last.parts_in("gpu").size(), 0, "the card is not in")
		var card_first: PcBuild = PcBuild.new()
		card_first.place(bare)
		issue = card_first.place(box)
		equal(issue.code if issue else "", "card_needs_air", "%s after the card" % box.id)
	var server: PcBuild = PcBuild.new()
	equal(server.place(TestParts.server_case()), null, "the server case")
	equal(server.place(bare), null, "takes the card")
	equal(server.place(TestParts.make("gpu")), null, "and a card with a fan")
