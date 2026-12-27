extends TestCase
## Tests of the loader for the questions and the answers of the models.

const TEXT: String = '{"questions":[{"id":"who","text":"Who are you?","answers":{"0":["a","b","c"],"20":["d"],"80":["e","f"]}},{"id":"sum","text":"1 + 1?","answers":{"0":["3"]}}]}'


func _rng() -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	return rng


func test_reads_the_questions_in_order() -> void:
	var book: ChatBook = ChatBook.from_text(TEXT)
	equal(book.errors.size(), 0, "no errors")
	equal(book.ids(), ["who", "sum"] as Array[String], "the ids")
	equal(book.question("who"), "Who are you?", "the text")
	equal(book.question("absent"), "", "an unknown question")


func test_answer_follows_the_quality() -> void:
	var book: ChatBook = ChatBook.from_text(TEXT)
	equal(book.answer("who", 20.0, _rng()), "d", "the range starts at 20")
	equal(book.answer("who", 39.9, _rng()), "d", "the range ends below 40")
	equal(book.answer("who", 55.0, _rng()), "d", "a range that is absent uses the range below")
	check(book.answer("who", 100.0, _rng()) in ["e", "f"], "the best models")
	check(book.answer("who", -5.0, _rng()) in ["a", "b", "c"], "the worst models")
	equal(book.answer("absent", 50.0, _rng()), "", "an unknown question")


func test_each_answer_comes_before_one_repeats() -> void:
	var book: ChatBook = ChatBook.from_text(TEXT)
	var rng: RandomNumberGenerator = _rng()
	var last: String = ""
	for round: int in 20:
		var seen: Dictionary[String, bool] = {}
		for step: int in 3:
			var answer: String = book.answer("who", 5.0, rng)
			check(not seen.has(answer), "%s repeats in round %d" % [answer, round])
			check(answer != last, "%s comes two times" % answer)
			seen[answer] = true
			last = answer


func test_memory_survives_a_save() -> void:
	var book: ChatBook = ChatBook.from_text(TEXT)
	var rng: RandomNumberGenerator = _rng()
	var first: String = book.answer("who", 5.0, rng)
	var second: String = book.answer("who", 5.0, rng)
	var next: ChatBook = ChatBook.from_text(TEXT)
	next.restore(JSON.parse_string(JSON.stringify(book.to_dict())))
	check(not next.answer("who", 5.0, rng) in [first, second], "the third answer")
	next.restore({"who/0": "bad", "who": 3, "sum/0": ["no such answer"]})
	equal(next.answer("sum", 5.0, rng), "3", "bad data does no damage")


func test_bad_files_give_errors() -> void:
	for text: String in [
			"", "[]", '{"questions":3}', '{"questions":[{"id":"a"}]}',
			'{"questions":[{"id":"a","text":"b","answers":{}}]}',
			'{"questions":[{"id":"a","text":"b","answers":{"x":["c"]}}]}',
			'{"questions":[{"id":"a","text":"b","answers":{"0":[]}}]}']:
		check(ChatBook.from_text(text).errors.size() > 0, "an error for %s" % text)


func test_the_score_of_the_question_decides() -> void:
	var book: ChatBook = _shipped()
	var model: AiModel = AiModel.new()
	model.scores = {"knowledge": 90.0, "reasoning": 5.0, "code": 90.0, "safety": 90.0, "speed": 90.0}
	model.quality = 60.0
	check(not book.answer_of("capital", model, _rng()).contains("F."), "it knows the capital")
	check(book.answer_of("sum", model, _rng()) in book._answers["sum"][0], "it cannot count")


func test_a_personality_adds_its_own_words() -> void:
	var book: ChatBook = _shipped()
	for mood: String in ModelCard.MOODS:
		equal(book.moods().has(mood), mood != "plain", mood)
	var model: AiModel = AiModel.new()
	model.quality = 50.0
	model.card.mood = "grumpy"
	var text: String = book.answer_of("who", model, _rng())
	var words: Array = book._moods["grumpy"]["before"] + book._moods["grumpy"]["after"]
	check(words.any(func(one: String) -> bool: return text.contains(one)), text)


func test_a_model_that_does_not_write_makes_something_else() -> void:
	var book: ChatBook = _shipped()
	equal(book.types(), ["image", "voice", "video"] as Array[String], "the types")
	var model: AiModel = AiModel.new()
	model.quality = 50.0
	model.recipe.type = "voice"
	check(book.answer_of("who", model, _rng()).begins_with("("), "a sound")


func _shipped() -> ChatBook:
	return ChatBook.from_text(FileAccess.get_file_as_string("res://data/text/chat.json"))


func test_shipped_chat_is_valid() -> void:
	var book: ChatBook = ChatBook.from_text(
			FileAccess.get_file_as_string("res://data/text/chat.json"))
	equal(book.errors.size(), 0, "no errors: %s" % ", ".join(book.errors))
	check(not book.ids().is_empty(), "there are questions")
