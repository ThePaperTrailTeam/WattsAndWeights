extends TestCase


func test_reads_a_part() -> void:
	var c: Catalog = Catalog.from_text('[{"id":"g","type":"cooler","name":"G","maker":"M","launch":"2020-01-01","price":100,"watts":12.5,"source":"https://example.com","specs":{"sockets":["AM4"],"height_mm":155}}]')
	equal(c.errors.size(), 0, "no errors")
	var part: Part = c.find("g")
	equal(part.id, "g", "id")
	equal(part.type, "cooler", "type")
	equal(part.name, "G", "name")
	equal(part.maker, "M", "maker")
	equal(part.launch, "2020-01-01", "launch")
	equal(part.source, "https://example.com", "source")
	equal(part.price, 100.0, "price")
	equal(part.watts, 12.5, "watts")
	equal(part.num("height_mm"), 155.0, "height")
	equal(part.specs["sockets"], ["AM4"], "sockets")


func test_reads_each_type() -> void:
	for type: String in _specs():
		var c: Catalog = _read([_part("p", type)])
		equal(c.errors, PackedStringArray(), type)
		equal(c.of_type(type).size(), 1, type)


func test_a_part_is_on_sale_from_its_launch_date() -> void:
	var part: Part = Part.from_dict(_part("g", "gpu"))
	check(not part.is_on_sale("2020-01-30"), "the day before")
	check(part.is_on_sale("2020-01-31"), "the day of the launch")
	check(part.is_on_sale("2021-01-01"), "later")


func test_a_spec_that_is_absent_is_zero_or_empty() -> void:
	var part: Part = Part.from_dict(_part("g", "gpu"))
	equal(part.num("no_such_key"), 0.0, "number")
	equal(part.text("no_such_key"), "", "text")


func test_text_reads_a_word() -> void:
	equal(Part.from_dict(_part("c", "cpu")).text("socket"), "AM4", "socket")


func test_a_part_keeps_its_own_specs() -> void:
	var d: Dictionary = _part("g", "gpu")
	var part: Part = Part.from_dict(d)
	d["specs"]["vram_gb"] = 99
	equal(part.num("vram_gb"), 6.0, "the source changed later")


func test_find_gives_null_for_an_unknown_id() -> void:
	equal(_read([_part("g", "gpu")]).find("x"), null, "unknown id")


func test_of_type_keeps_the_order() -> void:
	var c: Catalog = _read([_part("b", "gpu"), _part("c", "cpu"), _part("a", "gpu")])
	var ids: Array[String] = []
	for part: Part in c.of_type("gpu"):
		ids.append(part.id)
	equal(ids, ["b", "a"] as Array[String], "graphics cards")
	equal(c.of_type("psu").size(), 0, "no power supply")


func test_reports_bad_json() -> void:
	equal(Catalog.from_text("[{]").errors.size(), 1, "broken JSON")
	equal(Catalog.from_text("").errors.size(), 1, "empty text")
	equal(Catalog.from_text("{}").errors.size(), 1, "not a list")
	equal(Catalog.from_text("[3]").errors.size(), 1, "not a part")


func test_reports_each_missing_field() -> void:
	for key: String in _part("g", "gpu"):
		var d: Dictionary = _part("g", "gpu")
		d.erase(key)
		_refused(d, "no " + key)


func test_reports_each_missing_spec() -> void:
	for type: String in _specs():
		for key: String in _specs()[type]:
			var d: Dictionary = _part("p", type)
			d["specs"].erase(key)
			_refused(d, "%s with no %s" % [type, key])


func test_reports_each_field_of_the_wrong_kind() -> void:
	for key: String in _part("g", "gpu"):
		var d: Dictionary = _part("g", "gpu")
		d[key] = [1]
		_refused(d, key + " is a list")


func test_reports_each_spec_of_the_wrong_kind() -> void:
	for type: String in _specs():
		for key: String in _specs()[type]:
			var d: Dictionary = _part("p", type)
			d["specs"][key] = {}
			_refused(d, "%s with a bad %s" % [type, key])


func test_reports_bad_values() -> void:
	var bad: Array[Array] = [
		["id", ""], ["name", ""], ["type", "toaster"], ["price", -1], ["watts", -1],
		["launch", "April 2017"], ["launch", "2020-13-01"], ["source", "example.com"],
	]
	for pair: Array in bad:
		var d: Dictionary = _part("g", "gpu")
		d[pair[0]] = pair[1]
		_refused(d, "%s = %s" % pair)


func test_reports_bad_spec_values() -> void:
	var bad: Array[Array] = [
		["gpu", "vram_gb", 0], ["gpu", "tflops", -4], ["gpu", "efficiency", 1.5],
		["gpu", "fans", -1], ["cpu", "socket", ""], ["cooler", "sockets", []],
		["case", "forms", [3]],
	]
	for row: Array in bad:
		var d: Dictionary = _part("p", row[0])
		d["specs"][row[1]] = row[2]
		_refused(d, "%s %s = %s" % row)


func test_a_card_can_have_no_fan() -> void:
	var d: Dictionary = _part("g", "gpu")
	d["specs"]["fans"] = 0
	equal(_read([d]).errors, PackedStringArray(), "no fan")


func test_reports_a_second_part_with_the_same_id() -> void:
	var second: Dictionary = _part("g", "gpu")
	second["name"] = "Second"
	var c: Catalog = _read([_part("g", "gpu"), second])
	equal(c.errors.size(), 1, "one error")
	equal(c.of_type("gpu").size(), 1, "one part")
	equal(c.find("g").name, "Name", "the first part stays")


func test_a_bad_part_does_not_stop_the_next_one() -> void:
	var c: Catalog = _read([_part("a", "toaster"), _part("b", "gpu")])
	equal(c.errors.size(), 1, "one error")
	check(c.find("b") != null, "the good part is there")


func test_add_checks_the_part() -> void:
	var c: Catalog = Catalog.new()
	c.add(Part.from_dict(_part("g", "gpu")))
	equal(c.errors.size(), 0, "good part")
	c.add(Part.from_dict({"id": "x", "type": "gpu"}))
	equal(c.errors.size(), 1, "bad part")
	equal(c.find("x"), null, "the bad part is not there")


func test_load_dir_reads_all_json_files() -> void:
	var folder: DirAccess = DirAccess.create_temp("catalog")
	var path: String = folder.get_current_dir()
	_write(path.path_join("a.json"), JSON.stringify([_part("a", "gpu")]))
	_write(path.path_join("b.json"), JSON.stringify([_part("b", "cpu"), _part("a", "gpu")]))
	_write(path.path_join("notes.txt"), "not a part")
	var c: Catalog = Catalog.load_dir(path)
	check(c.find("a") != null and c.find("b") != null, "parts of the two files")
	equal(c.errors.size(), 1, "the same id in two files")
	check(c.errors.size() == 1 and c.errors[0].contains("b.json"), "the error names the file")


func test_load_dir_reports_a_folder_with_no_data() -> void:
	equal(Catalog.load_dir("res://no_such_folder").errors.size(), 1, "absent folder")
	var folder: DirAccess = DirAccess.create_temp("catalog")
	equal(Catalog.load_dir(folder.get_current_dir()).errors.size(), 1, "empty folder")


## This test does not look at one value, because the author changes the values.
func test_shipped_data_is_valid() -> void:
	var c: Catalog = Catalog.load_dir("res://data/parts")
	equal(c.errors, PackedStringArray(), "errors")
	for type: String in _specs():
		check(not c.of_type(type).is_empty(), "no part of type " + type)


func _refused(d: Dictionary, message: String) -> void:
	var c: Catalog = _read([d])
	equal(c.errors.size(), 1, message)
	equal(c.find("g"), null, message + ": the part is not there")


func _read(parts: Array[Dictionary]) -> Catalog:
	return Catalog.from_text(JSON.stringify(parts))


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _part(id: String, type: String) -> Dictionary:
	return {
		"id": id, "type": type, "name": "Name", "maker": "Maker", "launch": "2020-01-31",
		"price": 100, "watts": 120, "source": "https://example.com",
		"specs": _specs().get(type, {}),
	}


## A new dictionary for each call, so a test can change it.
func _specs() -> Dictionary:
	return {
		"gpu": {
			"vram_gb": 6, "tflops": 4.4, "bandwidth_gbs": 192, "length_mm": 250,
			"slots": 2, "efficiency": 0.3, "fans": 1,
		},
		"cpu": {"socket": "AM4", "cores": 6},
		"cooler": {"sockets": ["AM4"], "height_mm": 155},
		"memory": {"ddr": 4, "size_gb": 16, "sticks": 2},
		"storage": {"size_gb": 500},
		"psu": {"capacity_w": 450},
		"motherboard": {
			"socket": "AM4", "ddr": 4, "form": "ATX", "pcie_slots": 2, "memory_slots": 4,
		},
		"case": {"forms": ["ATX", "mATX"], "gpu_max_mm": 350, "cooler_max_mm": 165},
	}


func test_a_part_can_be_for_the_first_pc() -> void:
	var part: Part = TestParts.make("cpu")
	equal(part.is_starter, false, "not without the field")
	var d: Dictionary = {
		"id": "a", "type": "storage", "name": "A", "maker": "B", "launch": "2020-01-01",
		"source": "https://example.com", "price": 1, "watts": 1, "specs": {"size_gb": 1},
		"starter": true,
	}
	var catalog: Catalog = Catalog.from_text(JSON.stringify([d]))
	equal(catalog.errors.size(), 0, ", ".join(catalog.errors))
	equal(catalog.find("a").is_starter, true, "with the field")
	equal(catalog.find("a").copy("b").is_starter, true, "a copy")
	d["starter"] = "yes"
	equal(Catalog.from_text(JSON.stringify([d])).errors.size(), 1, "only true or false")
