extends TestCase
## The internet lines that the garage can have.


func test_a_catalog_of_lines() -> void:
	var c: LineCatalog = TestLines.three()
	equal(c.errors, PackedStringArray(), "no error")
	equal(c.all().map(func(p: LinePlan) -> String: return p.id), ["small", "middle", "large"], "the plans")
	equal(c.second().id, "second", "the second line is not a plan")
	near(c.first().users(), 10.0, 1e-9, "each user needs 0.1 Mbit/s")
	equal(c.find("cable"), null, "an unknown plan")
	equal(c.smallest_for(10.0).id, "small", "just enough")
	equal(c.smallest_for(10.5).id, "middle", "one user more")
	equal(c.smallest_for(900.0).id, "large", "no plan is enough")


func test_a_bad_line_does_not_enter() -> void:
	for change: Dictionary in [
		{"id": ""}, {"provider": 3}, {"name": ""}, {"mbit": 0.0}, {"fee": -1.0}, {"install": "x"},
		{"outage_days": -1}, {"outage_days": 5, "outage_low": 0, "outage_high": 3},
		{"outage_days": 5, "outage_low": 4, "outage_high": 3},
		{"outage_days": 5, "outage_low": 4, "outage_high": 24},
	]:
		var c: LineCatalog = LineCatalog.from_text(JSON.stringify([
			TestLines.line("a"), TestLines.line("b", change), TestLines.second()]))
		equal([c.all().size(), c.errors.size()], [1, 1], "%s" % change)
	var twice: LineCatalog = LineCatalog.from_text(JSON.stringify([
		TestLines.line("a"), TestLines.line("a"), TestLines.second()]))
	equal([twice.all().size(), twice.errors.size()], [1, 1], "the same id")
	for text: String in ["[", "{}", "[3]", "[]"]:
		check(not LineCatalog.from_text(text).errors.is_empty(), "%s has an error" % text)


func test_the_lines_of_the_game() -> void:
	var c: LineCatalog = LineCatalog.standard()
	equal(c.errors, PackedStringArray(), "the file has no error")
	equal(c.all().size(), 4, "the basic line and three better ones")
	for index: int in range(1, c.all().size()):
		check(c.all()[index].users() > c.all()[index - 1].users(), "a better line carries more users")
		check(c.all()[index].fee > c.all()[index - 1].fee, "and costs more")
