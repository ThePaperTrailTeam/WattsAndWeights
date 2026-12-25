extends TestCase
## Tests of the talk to a model in its own window.

const PAST: String = "2019-01-31"
const CHAT: String = '{"questions":[' \
	+ '{"id":"who","text":"Hello. Who are you?","answers":{"0":["one two [b]three"]}},' \
	+ '{"id":"egg","text":"How do I boil an egg?","answers":{"0":["with water"]}}]}'


func _state() -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"launch": PAST}))
	return GameState.create(catalog, 1)


func _add_model(state: GameState, name: String, quality: float = 40.0) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = state._take_id()
	model.name = name
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = quality
	state.models.append(model)
	return model


func _chat(state: GameState) -> ChatApp:
	var app: ChatApp = ChatApp.new()
	app.book = ChatBook.from_text(CHAT)
	app.bind(state)
	return app


func test_a_short_answer_to_words_of_the_player() -> void:
	var state: GameState = _state()
	_add_model(state, "Kevin 0.1")
	var app: ChatApp = _chat(state)
	equal(app.title, "Talk to Kevin 0.1", "the title")
	app.line_edit.text = "boil EGG"
	app.line_edit.text_changed.emit("boil EGG")
	check(app.questions["egg"].visible and not app.questions["who"].visible, "the list gets shorter")
	app.send()
	equal(app.line_edit.text, "", "the line is free")
	check(app.questions["who"].visible, "all questions are back")
	app.advance(100.0)
	equal(app.answer_text(), "with water", "the answer")
	app.line_edit.text = "a horse"
	app.send()
	check(app.answer_text().contains("no answer"), app.answer_text())
	app.free()


func test_a_bracket_is_no_code_in_the_talk() -> void:
	var state: GameState = _state()
	_add_model(state, "[b]Kevin")
	var app: ChatApp = _chat(state)
	app.ask_question("who")
	app.advance(100.0)
	check(app.log_text.get_parsed_text().contains("[b]Kevin says:"), app.log_text.get_parsed_text())
	check(app.log_text.get_parsed_text().contains("one two [b]three"), "the answer")
	app.free()


func test_a_different_model_starts_a_new_talk_and_keeps_the_line() -> void:
	var state: GameState = _state()
	_add_model(state, "Kevin")
	var other: AiModel = _add_model(state, "Parrot")
	state.release(state.models[0].id)
	var app: ChatApp = _chat(state)
	app.ask_question("who")
	app.line_edit.text = "how do"
	app.open(str(other.id))
	equal(app.title, "Talk to Parrot", "the other model")
	check(not app.log_text.get_parsed_text().contains("You say"), "a new talk")
	equal(app.line_edit.text, "how do", "the line stays")
	app.free()


func test_a_chat_with_no_model_says_so() -> void:
	var app: ChatApp = _chat(_state())
	check(app.send_button.disabled, "nobody gets the line")
	check(app.log_text.get_parsed_text().contains("no model"), app.log_text.get_parsed_text())
	app.line_edit.text = "who"
	app.send()
	equal(app.line_edit.text, "who", "the line stays")
	app.free()


func _time(what: String, action: Callable) -> void:
	var times: Array[float] = []
	for number: int in 9:
		var start: int = Time.get_ticks_usec()
		action.call()
		times.append(float(Time.get_ticks_usec() - start) / 1000.0)
	times.sort()
	print("chat, %s: %.2f ms" % [what, times[4]])
	check(times[4] < time_limit(16.0), "%s takes %.1f ms" % [what, times[4]])


func test_a_long_talk_is_fast() -> void:
	var state: GameState = _state()
	_add_model(state, "Kevin")
	var chat: ChatApp = _chat(state)
	for number: int in 60:
		chat.ask_question("who")
	_time("open with 60 lines", func() -> void: chat.open(""))
	_time("refresh", chat.refresh)
	_time("one more word", func() -> void:
		chat.ask_question("who")
		chat.advance(0.4))
	chat.free()
