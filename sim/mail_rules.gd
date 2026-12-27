class_name MailRules
extends RefCounted
## The mails that come on a day of the calendar, and the mails that an event gives.

## The mail about new graphics cards names no more than this.
const MAX_CARD_NAMES: int = 3
## The texts of the power bills tell one story in this many parts. After it, one of the last
## parts comes again.
const BILL_PARTS: int = 9
const LAST_BILL_PARTS: int = 3


## The power company writes on the first day of each month. The hours of the last month are
## already paid. The ledger of an older save can start in the middle of a month, and then the
## bill has only the days that the ledger knows.
static func _send_bill(state: GameState) -> void:
	if not GameState._iso_date(state.hour).ends_with("-01"):
		return
	var yesterday: PackedStringArray = GameState._iso_date(state.hour - 1).split("-")
	var today: int = state.hour / 24
	var amount: float = 0.0
	for day: int in range(today - yesterday[2].to_int(), today):
		amount -= state.ledger.day_total(day, "electricity")
	var part: int = state._bills
	if part >= BILL_PARTS:
		part = state.mailbox.random(BILL_PARTS - LAST_BILL_PARTS, BILL_PARTS - 1)
	state._bills += 1
	state.mailbox.add("power_bill", {
		"month": GameState.MONTHS[yesterday[1].to_int() - 1],
		"kwh": roundi(amount / state.electricity(1000.0) / (PowerPrice.of_season(state.hour - 1) if state.has_office() else 1.0)), "amount": roundi(amount),
	}, state.hour, part)


## Sends the newest mail of the story that is due. An older one that did not come is lost.
static func _send_story(state: GameState) -> void:
	var due: int = 0
	while due < GameState.STORY_DAYS.size() and state.hour / 24 + 1 >= GameState.STORY_DAYS[due]:
		due += 1
	if due > state._story:
		state._story = due
		state.mailbox.add("story_%02d" % due, {}, state.hour)


## One mail for all graphics cards that go on sale today, with the lowest price of them.
static func _send_new_cards(state: GameState) -> void:
	var names: PackedStringArray = PackedStringArray()
	var price: float = INF
	for part: Part in (state.catalog.for_hall("gpu") if state.has_hall() else state.catalog.of_type("gpu")):
		if part.launch == state.iso_date():
			names.append(part.name)
			price = minf(price, part.price)
	if names.is_empty():
		return
	var rest: int = names.size() - MAX_CARD_NAMES
	var text: String = ", ".join(names.slice(0, MAX_CARD_NAMES))
	if rest > 0:
		text += ", and %d more" % rest
	state.mailbox.add("new_card", {"names": text, "price": roundi(price)}, state.hour)


## Some events also give a mail.
static func _mail_event(state: GameState, event: Dictionary) -> void:
	match event["type"]:
		"first_dollar":
			state.mailbox.add("first_dollar", {"name": event["name"]}, state.hour)
		"cash_negative":
			state.mailbox.add("cash_low", {"cash": event["cash"]}, state.hour)
		"breaker_tripped":
			state.mailbox.add("breaker", {"watts": event["watts"], "limit": event["limit"]}, state.hour)
		"line_out", "line_second":
			state.mailbox.add("line_out", {
				"provider": event["provider"], "hours": event["hours"], "until": event["until"],
			}, state.hour)
		"power_cut":
			# The street of the office and Harbor Road have their own letters.
			state.mailbox.add("power_cut" if event["site"] == Site.OFFICE else "hall_cut",
					{"hours": event["hours"], "until": event["until"]}, state.hour)
		"hall_load":
			state.mailbox.add("hall_load", {"percent": event["percent"], "kw": event["kw"]}, state.hour)
		"water_leak":
			state.mailbox.add("water_leak", {"hours": event["hours"], "until": event["until"], "cost": event["cost"]}, state.hour)
		"driver_letter":
			state.mailbox.add("driver_letter", {"cards": event["cards"], "cost": event["cost"]}, state.hour)
		"generator_test":
			state.mailbox.add("generator_test", {"cost": event["cost"]}, state.hour)
		"goal_done":
			state.mailbox.add("goal_" + event["goal"], {}, state.hour)
	for area: GameArea in state.areas:
		area.mail(state, event)
