extends TestCase
## The words of a language for the final texts of the game.


func _language(words: Dictionary) -> Language:
	var made: Language = Language.new()
	made.locale = "sq"
	for key: String in words:
		made.add(key, words[key])
	return made


func test_a_text_with_no_places() -> void:
	var one: Language = _language({"Shop": "Dyqani"})
	equal(one.words_of("Shop"), "Dyqani", "a word")
	equal(one.words_of("Shops"), "Shops", "a text with no words stays English")
	equal(one.words_of("$1,200.50"), "$1,200.50", "a number")


func test_the_places_go_into_the_words_in_their_new_order() -> void:
	var one: Language = _language({
		"%s users pay for %s now": "{2} ka {1} përdorues", "%d %% of the cards": "{1} % e kartave",
		"Rack %d uses %s of %.1f kW.": "Rafti {1} harxhon {2} nga {3} kW.", "{name} is ready.": "{1} është gati."})
	equal(one.words_of("1,050 users pay for Bertha now"), "Bertha ka 1,050 përdorues", "the order")
	equal(one.words_of("70 % of the cards"), "70 % e kartave", "a percent sign")
	equal(one.words_of("Rack 2 uses 5,150 of 7.4 kW."), "Rafti 2 harxhon 5,150 nga 7.4 kW.", "numbers")
	equal(one.words_of("Rack two uses 5,150 of 7.4 kW."), "Rack two uses 5,150 of 7.4 kW.", "a number place takes no word")
	equal(one.words_of("{2} is ready."), "{2} është gati.", "a name with a place in it")


func test_a_value_gets_its_own_words() -> void:
	var one: Language = _language({"Go to %s": "Shko te {1}", "the hall": "salla"})
	equal(one.words_of("Go to the hall"), "Shko te salla", "the value")
	equal(one.words_of("Go to Bertha"), "Shko te Bertha", "a name")


func test_the_closest_key_wins() -> void:
	var one: Language = _language({"The %s": "A {1}", "The %s is off.": "{1} nuk punon.", "The breaker is off.": "Siguresa ra."})
	equal(one.words_of("The fan is off."), "fan nuk punon.", "more letters of its own")
	equal(one.words_of("The breaker is off."), "Siguresa ra.", "the full text")


func test_lines_and_sentences() -> void:
	var one: Language = _language({"It is hot.": "Është nxehtë.", "Open a window.": "Hap një dritare.", "It costs $%s.": "Kushton ${1}."})
	equal(one.words_of("It is hot. Open a window."), "Është nxehtë. Hap një dritare.", "sentences")
	equal(one.words_of("It is hot.\n\nIt costs $4.50. Go away."), "Është nxehtë.\n\nKushton $4.50. Go away.", "lines, a price, and a rest")


func test_the_engine_uses_the_words() -> void:
	var one: Language = _language({"Shop": "Dyqani", "%s users": "{1} përdorues"})
	var before: String = TranslationServer.get_locale()
	TranslationServer.add_translation(one)
	TranslationServer.set_locale("sq")
	equal(str(TranslationServer.translate("12 users")), "12 përdorues", "a text of a control")
	TranslationServer.remove_translation(one)
	TranslationServer.set_locale(before)
	equal(str(TranslationServer.translate("Shop")), "Shop", "English again")


func test_each_file_is_correct() -> void:
	for code: String in Language.codes():
		if code == Language.ENGLISH:
			continue
		var data: Dictionary = JSON.parse_string(DataFiles.text(Language.FOLDER.path_join(code + ".json")))
		check(not str(data.get("title", "")).is_empty(), "%s has a title" % code)
		for key: String in data["words"]:
			var places: int = Language._place.search_all(key).filter(
					func(one: RegExMatch) -> bool: return one.get_string() != "%%").size()
			for index: int in range(1, 10):
				if data["words"][key].contains("{%d}" % index) != (index <= places):
					check(false, "%s: place %d of \"%s\"" % [code, index, key])
	equal(Language.title_of("en"), "English", "English")
	equal(Language.read("nothing"), null, "no file")
