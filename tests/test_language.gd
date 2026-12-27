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


func test_a_place_never_holds_the_start_of_the_next_sentence() -> void:
	var one: Language = _language({"Your %s": "{1} yt", "%s pays now. ": "{1} paguan tani. ", "It has %d days.": "Ka {1} ditë.",
			"Come back. Bring more.": "Kthehu me më shumë."})
	equal(one.words_of("Your PC is hot. It has 4 days."), "PC is hot yt. Ka 4 ditë.", "the next sentence has its own words")
	equal(one.words_of("Dr. Vale pays now."), "Dr. Vale paguan tani.", "a title is no sentence")
	equal(one.words_of("It has 4 days. Come back. Bring more."), "Ka 4 ditë. Kthehu me më shumë.", "one key for two sentences")
	one = _language({"The API is closed. %s": "API është mbyllur. {1}", "No PC serves. Give one this job.": "Asnjë PC nuk shërben."})
	equal(one.words_of("The API is closed. No PC serves. Give one this job."), "API është mbyllur. Asnjë PC nuk shërben.",
			"a place after a full sentence holds more than one")
	equal(one.words_of("[i]No PC serves. Give one this job.[/i]"), "[i]Asnjë PC nuk shërben.[/i]", "the marks for sloped text")


func test_a_list_with_commas() -> void:
	var one: Language = _language({"Mixed precision": "Saktësi e përzier", "%s points": "{1} pikë", "%s of %s": "{1} nga {2}",
			"Rent of the rooms": "Qiraja e dhomave", "%s a day": "{1} në ditë", "technician": "teknik"})
	equal(one.words_of("Rent of the rooms, $5 a day"), "Qiraja e dhomave, $5 në ditë", "each piece")
	equal(one.words_of("Bram Kettle, technician"), "Bram Kettle, teknik", "a name stays")
	equal(one.words_of("Bram Kettle, 4 of 5"), "Bram Kettle, 4 nga 5", "a short text beside a name")
	equal(one.words_of("If you think about it for long, technician"), "If you think about it for long, technician", "half a sentence")


func test_the_same_text_in_an_other_form() -> void:
	var one: Language = _language({"technician": "teknik", "Cases": "Kasa", "Controls": "Tastet", "Street": "Rruga",
			"The mood is %d of 100": "Humori është {1} nga 100", "Power is on": "Ka rrymë"})
	equal(one.words_of("Technician"), "Teknik", "a large first letter")
	equal(one.words_of("cases"), "kasa", "a small first letter")
	equal(one.words_of("CONTROLS"), "TASTET", "capital letters")
	equal(one.words_of("The mood is 70 of 100."), "Humori është 70 nga 100.", "a full stop")
	equal(one.words_of("Street: Power is on"), "Rruga: Ka rrymë", "a name and its value")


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
			var places: Array[String] = []
			for place: RegExMatch in Language._place.search_all(key):
				if place.get_string() != "%%":
					places.append(place.get_string())
			for index: int in range(1, 13):
				var is_used: bool = data["words"][key].contains("{%d}" % index)
				# A name can be in a text two times, and then the first place is enough.
				var is_again: bool = index <= places.size() and places[index - 1].begins_with("{") \
						and places.find(places[index - 1]) < index - 1
				if is_used and index > places.size() or not is_used and index <= places.size() and not is_again:
					check(false, "%s: place %d of \"%s\"" % [code, index, key])
	equal(Language.title_of("en"), "English", "English")
	equal(Language.read("nothing"), null, "no file")


func test_the_headlines_and_the_records_have_words() -> void:
	for code: String in Language.codes():
		if code == Language.ENGLISH:
			continue
		var words: Dictionary = JSON.parse_string(DataFiles.text(Language.FOLDER.path_join(code + ".json")))["words"]
		for file: String in ["endings", "records", "goals"]:
			var entries: Dictionary = JSON.parse_string(DataFiles.text("res://data/text/%s.json" % file))
			for id: String in entries:
				for part: String in entries[id]:
					if entries[id][part] is String:
						check(words.has(entries[id][part]), "%s, %s: %s of %s" % [code, file, part, id])


func test_a_number_place_is_better_than_a_place_for_words() -> void:
	var one: Language = _language({"%s of %s": "{1} nga {2}", "%s %+d %%": "{1} {2} %", "prices of drives": "çmimet e disqeve",
			"%s: %s until %s.": "{1}: {2} deri më {3}."})
	equal(one.words_of("prices of drives +25 %"), "çmimet e disqeve +25 %", "the number")
	equal(one.words_of("Flood: prices of drives +25 % until 14 May."), "Flood: çmimet e disqeve +25 % deri më 14 May.", "in a sentence")
