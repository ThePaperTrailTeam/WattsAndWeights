extends TestCase
## Checks that the credits name each author of an asset, each font, and the engine.
## It reads the lists of the assets, because the credits must follow them.

const CREDITS: String = "res://data/text/credits.json"
const ASSETS: String = "res://assets/3d/ASSETS.md"
const FONT_FOLDERS: Array[String] = ["res://ui/art/fonts", "res://ui/theme/fonts"]
## The first Unicode character that is a symbol or an emoji, and not a letter.
const SYMBOLS_FROM: int = 0x2190
const EM_DASH: int = 0x2014


func test_the_file_has_sections_with_a_title_and_lines() -> void:
	var sections: Array = _sections()
	check(sections.size() >= 6, "at least six sections, got %d" % sections.size())
	for section: Variant in sections:
		check(section is Dictionary, "a section is an object")
		if not section is Dictionary:
			continue
		var title: Variant = section.get("title")
		check(title is String and title != "", "a section has a title")
		var lines: Variant = section.get("lines")
		check(lines is Array and not (lines as Array).is_empty(), "%s has lines" % title)
		if lines is Array:
			for line: Variant in lines:
				check(line is String and line != "", "%s has a bad line" % title)


func test_each_line_is_plain() -> void:
	for line: String in _lines():
		for index: int in line.length():
			var code: int = line.unicode_at(index)
			check(code != EM_DASH and code < SYMBOLS_FROM,
					"line has an em-dash or a symbol: " + line)


## The page breaks a long line itself. A paragraph of a license is one line.
func test_no_line_ends_in_the_middle_of_a_sentence() -> void:
	for section: Variant in _sections():
		var lines: Array = section["lines"]
		for index: int in range(1, lines.size()):
			var last: String = lines[index - 1]
			var is_end: bool = last.right(1) in [".", ":"] or not last.contains(" ") or last.contains(": ")
			check(is_end, "the line stops too early: " + last)


func test_each_author_of_an_asset_is_named() -> void:
	var authors: Array[String] = _asset_authors()
	check(authors.size() >= 20, "the list has the authors, got %d" % authors.size())
	var text: String = "\n".join(_lines())
	for author: String in authors:
		check(text.contains(author), "the credits do not name " + author)


func test_the_assets_license_is_named() -> void:
	var text: String = "\n".join(_lines())
	check(text.contains("Poly Haven"), "Poly Haven")
	check(text.contains("CC0"), "CC0")


func test_each_font_is_named_with_its_license() -> void:
	var families: Array[String] = _font_families()
	check(families.size() >= 4, "the folders have the fonts, got %d" % families.size())
	var text: String = "\n".join(_lines())
	for family: String in families:
		check(text.contains(family), "the credits do not name the font " + family)
	check(text.contains("SIL Open Font License"), "the license of the fonts")


func test_the_engine_and_its_license_text_are_there() -> void:
	var text: String = "\n".join(_lines())
	check(text.contains("Godot Engine"), "Godot Engine")
	check(text.contains("Juan Linietsky, Ariel Manzur"), "the first authors of Godot")
	check(text.contains("Permission is hereby granted, free of charge"), "the MIT text")
	check(text.contains("THE SOFTWARE IS PROVIDED \"AS IS\""), "the end of the MIT text")


func test_the_makers_of_the_game_are_named() -> void:
	var text: String = "\n".join(_lines())
	check(text.contains("Paper Trail Development"), "Paper Trail Development")
	check(text.contains("Stiven Gjekaj"), "Stiven Gjekaj")
	check(text.contains("GPL-3.0"), "the license of the game")
	check(text.contains("github.com/ThePaperTrailTeam/WattsAndWeights"), "the source")


func test_the_notice_about_the_makers_of_parts_is_there() -> void:
	var text: String = "\n".join(_lines()).to_lower()
	check(text.contains("sponsor") and text.contains("approve"), "no sponsor, no approval")


func test_the_sounds_are_named() -> void:
	var text: String = "\n".join(_lines())
	check(text.contains("tools/audio"), "the source of the sounds")


func _sections() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CREDITS))
	check(parsed is Array, "the file is a list")
	return parsed if parsed is Array else []


func _lines() -> Array[String]:
	var found: Array[String] = []
	for section: Variant in _sections():
		if section is Dictionary and section.get("lines") is Array:
			for line: Variant in section["lines"]:
				if line is String:
					found.append(line)
	return found


## The author column of each table row that names a Poly Haven page.
func _asset_authors() -> Array[String]:
	var found: Array[String] = []
	for row: String in FileAccess.get_file_as_string(ASSETS).split("\n"):
		if not row.contains("polyhaven.com/a/"):
			continue
		var cells: PackedStringArray = row.split("|")
		if cells.size() < 5:
			continue
		for author: String in cells[3].split(","):
			var name: String = author.strip_edges()
			if name != "" and not found.has(name):
				found.append(name)
	return found


## The family in the name of each OFL text: OFL-Inter.txt gives Inter.
func _font_families() -> Array[String]:
	var found: Array[String] = []
	for folder: String in FONT_FOLDERS:
		for file: String in DirAccess.get_files_at(folder):
			if file.begins_with("OFL-") and file.ends_with(".txt"):
				var family: String = file.trim_prefix("OFL-").trim_suffix(".txt")
				# CourierPrime is written Courier Prime.
				found.append("Courier Prime" if family == "CourierPrime" else family)
	return found
