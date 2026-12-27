extends TestCase
## The market: what the other companies do to the player, and what the player does with them.


func test_the_same_seed_gives_the_same_companies() -> void:
	var a: GameState = _state()
	var b: GameState = _state()
	_days(a, 150)
	_days(b, 150)
	equal(a.rivals().to_dict(), b.rivals().to_dict(), "equal")
	equal(a.rivals().list.size(), RivalCatalog.standard().all().size(), "all companies")
	check(a.rivals().usual > 0.0, "a market")


func test_the_save_keeps_all() -> void:
	var s: GameState = _state()
	_days(s, 60)
	s.cash = 9000.0
	equal(s.rivals().buy_report(s, "lantern"), "", "a report")
	equal(s.rivals().start_partnership(s, "garage_2"), "", "a partner")
	equal(s.rivals().set_free_plan(s, true), "", "a free plan")
	_letter(s)
	var loaded: GameState = _load(s, s.to_dict())
	equal(loaded.rivals().to_dict(), s.rivals().to_dict(), "the same")
	_days(s, 40)
	_days(loaded, 40)
	equal(loaded.to_dict(), s.to_dict(), "and the same game after that")


func test_an_old_or_damaged_save_gets_companies() -> void:
	var s: GameState = _state()
	_days(s, 100)
	for data: Variant in [null, 7, {}, {"companies": 3}, s.rivals().to_dict().merged({"partner": "nobody"}, true)]:
		var d: Dictionary = s.to_dict()
		d["rivals"] = data
		var loaded: GameState = _load(s, d)
		check(loaded != null and loaded.rivals().usual > 34.0, "the companies are as old as the game: %s" % str(data).left(40))
		equal(loaded.rivals().partner_id, "", "no partner")


func test_a_report_costs_money_and_ends() -> void:
	var s: GameState = _state()
	s.cash = 50.0
	check(not s.rivals().buy_report(s, "everdawn").is_empty(), "too little cash")
	s.cash = 1000.0
	equal(s.rivals().buy_report(s, "everdawn"), "", "bought")
	near(s.cash, 1000.0 - Rivals.LEAST_REPORT, 0.001, "the price")
	check(not s.rivals().buy_report(s, "everdawn").is_empty(), "not two times")
	_days(s, Rivals.REPORT_DAYS)
	check(not s.rivals().has_report(s, "everdawn"), "old numbers are worth nothing")


func test_an_open_model_gives_fame_and_teaches_the_others() -> void:
	var s: GameState = _state()
	s.models.append(_model(s, 60.0))
	var id: int = s.models[-1].id
	check(not s.rivals().open_model(s, s.live_model_id).is_empty(), "not the model on sale")
	equal(s.rivals().open_model(s, id), "", "open")
	check(s.standing().fame > Standing.START_FAME and s.standing().trust > Standing.START_TRUST, "fame and trust")
	for rival: Rival in s.rivals().list:
		check(rival.quality >= 60.0 * Rivals.LEARNED, "%s learned" % rival.company.name)
	check(not s.rivals().open_model(s, id).is_empty(), "one time")
	s.models.append(_model(s, 5.0))
	var before: float = s.standing().fame
	s.rivals().open_model(s, s.models[-1].id)
	check(s.standing().fame - before < 1.0, "a bad model interests nobody")


func test_the_free_plan_takes_room_and_gives_fame() -> void:
	var s: GameState = _state()
	var room: float = s.rivals().effect("serve_users")
	s.rivals().set_free_plan(s, true)
	near(s.rivals().effect("serve_users"), room * Rivals.FREE_ROOM, 1e-9, "the room")
	_days(s, 100)
	check(s.standing().fame > 25.0 and s.effect("user_growth") > 1.0, "people know the company: %s" % s.standing().fame)
	s.rivals().set_free_plan(s, false)
	equal(s.rivals().effect("serve_users"), 1.0, "all of the room again")


func test_a_partner_gives_one_thing_for_some_months() -> void:
	var s: GameState = _state()
	s.cash = 5000.0
	s.standing().trust = 90.0
	check(not s.rivals().start_partnership(s, "everdawn").is_empty(), "not famous enough")
	equal(s.rivals().start_partnership(s, "openfield"), "", "signed")
	near(s.effect("train_speed"), RivalCatalog.standard().find("openfield").gift, 1e-9, "the gift")
	check(not s.rivals().start_partnership(s, "garage_2").is_empty(), "one at a time")
	_days(s, Rivals.PARTNER_DAYS + 1)
	equal([s.rivals().partner_id, s.effect("train_speed")], ["", 1.0], "the end")


func test_a_letter_costs_money_or_goes_to_a_judge() -> void:
	var s: GameState = _state()
	s.cash = 5000.0
	_letter(s)
	equal(s.rivals().pay_letter(s), "", "paid")
	near(s.cash, 4500.0, 0.001, "the price")
	equal(s.rivals().letter_from, "", "no letter")
	check(not s.rivals().pay_letter(s).is_empty(), "nothing to pay")
	var results: Dictionary[String, bool] = {}
	s.happened.connect(func(event: Dictionary) -> void: results[event["type"]] = true)
	for time: int in 12:
		_letter(s)
		_days(s, Rivals.LETTER_DAYS + 1)
		equal(s.rivals().letter_from, "", "the judge decides after a week")
	check(results.has("rival_won") and results.has("rival_lost"), "both can happen: %s" % str(results.keys()))


func test_a_letter_comes_with_a_mail_and_an_alert() -> void:
	var s: GameState = _state()
	_model(s, 50.0)
	s.release(s.models[-1].id)
	s.hour = 200 * 24
	s.rivals()._act(s, 0.9)
	var event: Dictionary = s._events[-1]
	equal([event["type"], event["cost"], event["until"]],
			["rival_letter", roundi(Rivals.LEAST_LETTER), GameState.date_of(s.hour + Rivals.LETTER_DAYS * 24)], "the event")
	MailRules._mail_event(s, event)
	equal(s.mailbox.mails()[-1]["key"], "rival_letter", "the mail")
	equal(Alerts.list(s).filter(func(one: Alerts.Alert) -> bool: return one.kind == "letter").size(), 1, "the alert")
	_days(s, Rivals.LETTER_DAYS + 1)
	equal(Alerts.list(s).filter(func(one: Alerts.Alert) -> bool: return one.kind == "letter").size(), 0, "no alert after the judge")


func test_the_others_leave_a_new_garage_alone() -> void:
	var s: GameState = _state()
	var seen: Array[String] = []
	s.happened.connect(func(event: Dictionary) -> void: seen.append(event["type"]))
	_days(s, Rivals.QUIET_DAYS - 1)
	for type: String in ["rival_war", "rival_copy", "rival_letter"]:
		check(not seen.has(type), type)
	_days(s, 500)
	check(["rival_war", "rival_copy", "rival_letter"].any(func(type: String) -> bool: return seen.has(type)), "but not for ever")


func _letter(s: GameState) -> void:
	s.rivals().letter_from = "omnivast"
	s.rivals().letter_cost = 500.0
	s.rivals().letter_until = s.hour + Rivals.LETTER_DAYS * 24


func _load(s: GameState, d: Dictionary) -> GameState:
	var store: SaveStore = SaveStore.new("")
	d = store._decode(JSON.parse_string(JSON.stringify(store._encode(d), "", false, true)))
	return GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)


func _days(s: GameState, count: int) -> void:
	for hour: int in count * 24:
		s.step_hour()


func _state() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7, ItemCatalog.new(), TestLines.unlimited())
	s.models.append(_model(s, 48.0))
	equal(s.release(s.models[0].id), "", "on sale")
	return s


func _model(s: GameState, quality: float) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Model %d" % model.id
	model.params_b = 0.3
	model.tokens_b = 6.0
	model.quality = quality
	return model
