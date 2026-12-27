class_name GuideLine
extends RefCounted
## The text on the paper note on the monitor: the next step, and the place to which it leads. It
## goes away when the step is complete. After the last step, it is the present goal, until the
## player hides it. `WorldStage` draws the paper, and this class has only the words.

## The index of 10x in `SimClock.SPEEDS`. At this speed a player knows how to wait.
const FAST: int = 4
## The space on the note: the letters of a text, and of the action below it.
const MOST_LETTERS: int = 70
const MOST_ACTION: int = 20
## A longer name of a PC or of a model loses its end on the note.
const NAME_LETTERS: int = 14
## The names of the types in a sentence.
const THINGS: Dictionary[String, String] = {
	"case": "a case", "motherboard": "a motherboard", "cpu": "a processor", "cooler": "a cooler",
	"memory": "memory", "storage": "a drive", "psu": "a power supply", "gpu": "a graphics card",
}

## The name of the step that shows, or an empty text.
var step: String = ""
## The place that the step leads to, as in `GameScene`. It is empty if the step has no place.
var path: String = ""
## Only a goal can go away before it is complete.
var can_hide: bool = false
## The texts of each goal, by its id. `Main` reads them.
var goals: Dictionary = {}

var _text: String = ""
var _action: String = ""


## Shows a message of the game in a few words, in place of the step.
func say(text: String, action: String, new_path: String) -> void:
	can_hide = false
	_show("message", text, action, new_path)


## Takes a step for a new player away. A warning about the power, a delivery, and a goal stay.
func drop_hint() -> void:
	if step not in ["breaker", "power", "paused", "goal", "delivery", "message"]:
		_show("", "", "")


## The text of the note. It is empty if there is nothing to do.
func text() -> String:
	return _text


## The words of the way to the place, or an empty text.
func action() -> String:
	return _action


## A name that is short enough for the note.
static func short(name: String) -> String:
	return name if name.length() <= NAME_LETTERS else name.left(NAME_LETTERS - 1).strip_edges() + "…"


## When the parts on the way arrive. There must be an order.
static func delivery_text(state: GameState, speed_index: int) -> String:
	var count: int = state.orders.size()
	var start: String = "%s at %02d:00" % [
		"1 part arrives" if count == 1 else "%d parts arrive" % count, GameState.DELIVERY_HOUR]
	if speed_index == 0:
		return start + ", but the time is paused. Press %s." % KeyMap.label("speed_pause")
	var hours: float = float(state.next_delivery_hour() - state.hour)
	var seconds: int = ceili(
			hours / SimClock.HOURS_PER_SECOND / SimClock.SPEEDS[speed_index])
	return "%s, in %d %s." % [start, seconds, "second" if seconds == 1 else "seconds"]


## The types of parts that a first PC needs and that the player does not have or expect.
static func missing_types(state: GameState) -> Array[String]:
	var found: Dictionary[String, bool] = {}
	for id: String in state.inventory:
		found[state.catalog.find(id).type] = true
	for order: Dictionary in state.orders:
		found[state.catalog.find(order["part_id"]).type] = true
	var missing: Array[String] = []
	for type: String in PcBuild.SLOTS:
		if not found.has(type):
			missing.append(type)
	return missing


## Finds the next step. A step ends when the player did it, or when it is not useful now.
## `memory` keeps `served` after a PC served a model, `price` after the player set a price,
## `done` after the last step, and `no_goals` after the player hid the goals. `is_back` is true after a reset of the breaker, until time
## runs.
func refresh(state: GameState, speed_index: int, memory: Dictionary,
		is_back: bool) -> void:
	can_hide = false
	_show("", "", "")
	if _show_power(state, speed_index, is_back):
		return
	var missing: Array[String] = missing_types(state)
	var is_first: bool = state.machines.is_empty() and memory.get("done") != true
	if is_first and not missing.is_empty():
		_show_buy(state, missing)
		return
	if not state.orders.is_empty() and (memory.get("done") != true or speed_index == 0):
		if speed_index == 0:
			_show("delivery", delivery_text(state, speed_index), "Continue")
		else:
			_show("delivery", delivery_text(state, speed_index), "Go to the workshop", "workshop")
		return
	if memory.get("done") == true:
		_show_goal(state, memory)
		return
	if is_first:
		_show("build", "All parts are here. Build your first PC.", "Go to the workshop",
				"workshop")
		return
	var first: Machine = _machine_to_train(state)
	var rack: String = "rack/%d" % first.id
	if state.machines.any(_serves):
		memory["served"] = true
	if state.models.is_empty():
		if not state.runs.is_empty():
			if speed_index < FAST:
				_show("wait", "%s is in training. Make the time go faster." % \
						short(state.runs[0].model.name), "Use 10x")
		elif first.has_card():
			_show("train", "Train your first model on %s." % short(first.name), "Go to the rack", rack)
		else:
			_show("train", "%s needs a graphics card to train a model." % short(first.name),
					"Go to the rack", rack)
	elif state.live_model() == null:
		_show("release", "%s is ready. Release it, so that users can pay." % \
				short(state.models[-1].name), "Go to the models", "computer/models")
	elif not state.machines.any(_serves) and (memory.get("served") != true or state.machines.any(
			func(machine: Machine) -> bool: return machine.job == Machine.Job.IDLE)):
		_show("serve", "%s is on sale, but no PC serves it." % \
				short(state.live_model().name), "Go to the models", "computer/models")
	elif memory.get("price") != true and not Market.is_fair(state.price, state.fair_price()):
		_show("price", "Set the price of %s. A good price brings more money." % \
				short(state.live_model().name), "Go to the models", "computer/models")
	elif state.machines.size() < 2:
		var price: float = first.build.price()
		if missing.is_empty():
			_show("second", "The parts of a second PC are here. Build it.", "Go to the workshop", "workshop")
		elif state.cash >= price:
			_show("second", "You can pay for a second PC now. Buy its parts.",
					"Go to the shop", "computer/shop")
		else:
			_show_saving(state, speed_index, price)
	elif state.models.size() < 2 and _is_line_full(state):
		_show("line", "Your internet line is full. A better line brings more users.",
				"Show the lines", "computer/internet")
	elif state.models.size() < 2:
		if state.runs.is_empty():
			var free: Machine = _free_machine(state)
			_show("better", "A better model brings more users. Train it on %s." % short(free.name),
					"Go to the rack", "rack/%d" % free.id)
	elif _best_model(state) != state.live_model():
		_show("release", "%s is better than %s. Release it." % [
			short(_best_model(state).name), short(state.live_model().name)], "Go to the models",
				"computer/models/%d" % _best_model(state).id)
	else:
		memory["done"] = true
		_show_goal(state, memory)


## While the player saves for the second PC, a repair brings money. With no repair, only time does.
func _show_saving(state: GameState, speed_index: int, price: float) -> void:
	if state.repair != null:
		_show("repair", "Finish the repair. It pays %s." % \
				UiKit.money(state.repair.pay), "Go to the workshop",
				JobsApp.WORKSHOP)
		return
	var offer: RepairJob = state.repair_offer()
	if offer != null:
		_show("repair", "A repair pays %s. That helps to buy a second PC." % \
				UiKit.money(offer.pay), "Go to Odd Jobs", "computer/jobs")
		return
	var text: String = "Save %s for a second PC." % UiKit.money(price)
	if speed_index < FAST:
		_show("save", text + " A higher speed shortens the wait.", "Use 10x")
	else:
		_show("save", text, "")


func _show_goal(state: GameState, memory: Dictionary) -> void:
	var goal: String = GoalWords.next(state)
	if goal.is_empty() or memory.get("no_goals") == true:
		return
	_show("goal", "Goal: %s. Now %s." % [(goals.get(goal, {}) as Dictionary).get("name", goal),
		GoalWords.progress(goal, state)], "Show the goals", "computer/goals")
	can_hide = true


## True if a better model brings no users, because the line of now carries no more of them.
static func _is_line_full(state: GameState) -> bool:
	return state.internet.ordered_id.is_empty() and not state.internet.is_out() and state.user_limit() == "line"


static func _serves(machine: Machine) -> bool:
	return machine.job == Machine.Job.SERVE


## A PC with a card and with no job, or the first one with a card.
static func _free_machine(state: GameState) -> Machine:
	for machine: Machine in state.machines:
		if machine.has_card() and machine.job == Machine.Job.IDLE:
			return machine
	return _machine_to_train(state)


## The model with the highest quality. The live one wins if two have the same.
static func _best_model(state: GameState) -> AiModel:
	var best: AiModel = state.live_model()
	for model: AiModel in state.models:
		if best == null or roundi(model.quality) > roundi(best.quality):
			best = model
	return best


## The first PC with a graphics card, or the first PC if none has one.
static func _machine_to_train(state: GameState) -> Machine:
	for machine: Machine in state.machines:
		if machine.has_card():
			return machine
	return state.machines[0]


func _show_buy(state: GameState, missing: Array[String]) -> void:
	var type: String = missing[0]
	for each: String in missing:
		if not state.inventory.is_empty() and not _can_pay(state, each):
			_show("buy", "No money for %s. Sell a part that you do not need." % \
					THINGS[each], "Go to the inventory", "computer/inventory")
			return
	var text: String = "Welcome. Buy one part of each type for your first PC."
	if missing.size() < PcBuild.SLOTS.size():
		text = "Your first PC still needs %s." % THINGS[missing[0]]
		if missing.size() == 2:
			text = "Your first PC still needs %s and %s." % [THINGS[missing[0]], THINGS[missing[1]]]
		elif missing.size() > 2:
			text = "Your first PC still needs %d parts. Next: %s." % [missing.size(), THINGS[missing[0]]]
	_show("buy", text, "Show %s" % PartFacts.PLURALS[type].to_lower(), "computer/shop/" + type)


func _can_pay(state: GameState, type: String) -> bool:
	return state.catalog.of_type(type).any(
			func(part: Part) -> bool: return state.buy_problem(part.id).is_empty())


## The lines about the breaker come at any time, also after the guide is complete.
func _show_power(state: GameState, speed_index: int, is_back: bool) -> bool:
	if not state.breaker_on:
		_show("breaker", "The breaker is off. Reset it in the garage.", "Go to the garage", "garage")
		return true
	for site: Site in state.sites:
		if not site.breaker_on:
			_show("breaker", PowerWords.of_place(state, site.id), PowerWords.go_to(site.id), site.id)
			return true
		for number: int in range(1, site.racks.size() + 1):
			if not site.rack(number).breaker_on:
				_show("breaker", "The breaker of rack %d in the %s is off." % [number, site.kind.title],
						PowerWords.go_to(site.id), site.id)
				return true
	for site: Site in state.sites:
		var watts: float = state.power_watts(site.id)
		if watts <= state.power_limit(site.id):
			if _show_rack(state, site):
				return true
			continue
		if site.has_racks():
			_show("power", "The %s needs %s W. The breaker trips above %s W." % [site.kind.title,
				UiKit.count(ceili(watts)), UiKit.count(floori(state.power_limit(site.id)))],
					PowerWords.go_to(site.id), site.id)
		else:
			_show("power", "The PCs need %s W. The breaker trips above %s W. Stop one." % [
				UiKit.count(ceili(watts)), UiKit.count(floori(state.power_limit()))], "Go to the rack",
					"rack")
		return true
	if is_back and speed_index == 0:
		_show("paused", "The power is back, but the time is paused.", "Continue")
		return true
	return false


## The first rack of a place that needs more than its own breaker permits.
func _show_rack(state: GameState, site: Site) -> bool:
	for number: int in range(1, site.racks.size() + 1):
		var watts: float = state.rack_watts(number, site.id)
		if watts > site.kind.rack_limit_w:
			_show("power", "Rack %d in the %s needs %s W. Its breaker trips above %s W." % [number, site.kind.title,
				UiKit.count(ceili(watts)), UiKit.count(floori(site.kind.rack_limit_w))], PowerWords.go_to(site.id), site.id)
			return true
	return false


func _show(new_step: String, text: String, action: String, new_path: String = "") -> void:
	step = new_step
	path = new_path
	_text = text
	_action = action
