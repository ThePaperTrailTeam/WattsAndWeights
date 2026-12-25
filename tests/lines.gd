class_name TestLines
extends RefCounted
## Internet lines for tests. A test that asks nothing about the internet uses `unlimited`.


## One line that costs nothing, never fails, and carries each user of a test.
static func unlimited() -> LineCatalog:
	return LineCatalog.from_text(JSON.stringify([
		line("free", {"mbit": 1e6}), second({"mbit": 1e6})]))


## Three plans for 10, 20, and 50 users, and a second line for 15.
static func three() -> LineCatalog:
	return LineCatalog.from_text(JSON.stringify([
		line("small", {"mbit": 1.0, "fee": 72.0, "outage_days": 10, "outage_low": 3, "outage_high": 3}),
		line("middle", {"mbit": 2.0, "fee": 144.0, "install": 50.0}),
		line("large", {"mbit": 5.0, "fee": 360.0, "install": 100.0}),
		second({"mbit": 1.5, "fee": 36.0, "install": 30.0}),
	]))


## Keys in `changes` replace a value of the line.
static func line(id: String, changes: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {
		"id": id, "provider": "Test " + id, "name": id.capitalize(), "mbit": 1.0, "fee": 0.0,
		"install": 0.0, "outage_days": 0, "outage_low": 0, "outage_high": 0,
	}
	return d.merged(changes, true)


static func second(changes: Dictionary = {}) -> Dictionary:
	return line("second", {"is_second": true}).merged(changes, true)
