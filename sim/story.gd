class_name Story
extends GameArea
## The story of Garage 2 after its last question. The player answers the mail of Robin with one of `CHOICES`. With
## no answer, Robin stays across the street. Each way has its letters and one small effect.
## Event: `robin_choice` with `choice`.

const DAY: int = 24
## The hour of the day in which a letter comes.
const HOUR: int = 9
## The mail with the question. `GameState._story` is the number of the last mail of the first year.
const QUESTION: String = "story_12"
const LAST_MAIL: int = 12
const ANSWER_DAYS: int = 30
## Robin takes the desk at Omnivast, stays across the street, or works with the player.
const CHOICES: Array[String] = ["desk", "rival", "partner"]
## The key of `GameState.EFFECTS` for each way, and its factor.
const EFFECTS: Dictionary[String, Array] = {
	"desk": ["api_demand", 1.05], "rival": ["user_growth", 1.05], "partner": ["train_speed", 1.06],
}
## The letters of each way come this many days after the answer.
const LETTER_DAYS: Array[int] = [2, 40, 95, 160, 240]
const GARAGE_2: String = "garage_2"
## The id of Robin as an owner of the company.
const OWNER: String = "robin"

## One of `CHOICES`, or an empty text before the answer.
var choice: String = ""
## The hour of the question and of the answer, or 0.
var asked: int = 0
var answered: int = 0
## The letters that came after the answer.
var letters: int = 0


## The save has the number of the last story mail with the key `story`.
func key() -> String:
	return "garage_2"


func effect(name: String) -> float:
	return EFFECTS[choice][1] if not choice.is_empty() and EFFECTS[choice][0] == name else 1.0


func is_waiting() -> bool:
	return asked > 0 and choice.is_empty()


func until() -> int:
	return asked + ANSWER_DAYS * DAY


func step(state: GameState) -> void:
	if state._story < LAST_MAIL or not state.rules().has_story():
		return
	if asked == 0:
		asked = maxi(state.hour, 1)
		# In an old save, the mailbox can have lost the question.
		if not state.mailbox.mails().any(func(mail: Dictionary) -> bool: return mail["key"] == QUESTION):
			state.mailbox.add(QUESTION, {}, state.hour)
	elif choice.is_empty():
		if state.hour >= until():
			_choose(state, "rival")
	elif letters < LETTER_DAYS.size() and state.hour % DAY == HOUR and state.hour >= answered + LETTER_DAYS[letters] * DAY:
		letters += 1
		state.mailbox.add("robin_%s_%d" % [choice, letters], {}, state.hour)


func answer_problem(new_choice: String) -> String:
	if not CHOICES.has(new_choice):
		return "Robin does not know this answer."
	if not choice.is_empty():
		return "You gave your answer to Robin."
	return "" if asked > 0 else "Robin did not ask yet."


func answer(state: GameState, new_choice: String) -> String:
	var problem: String = answer_problem(new_choice)
	if not problem.is_empty():
		return problem
	_choose(state, new_choice)
	return state._done()


func _choose(state: GameState, new_choice: String) -> void:
	choice = new_choice
	answered = state.hour
	if choice != "rival":
		# Nobody is in the garage across the street any more.
		var garage: Rival = state.rivals().find(GARAGE_2)
		if garage != null and not garage.is_closed:
			garage.is_closed = true
			garage.closed_hour = state.hour
	if choice == "partner":
		state.investors().add_partner(OWNER)
	Investors._read_runs(state)
	state._events.append({"type": "robin_choice", "choice": choice})


func to_dict() -> Dictionary:
	return {"choice": choice, "asked": asked, "answered": answered, "letters": letters}


func read(data: Dictionary, state: GameState) -> void:
	if data.is_empty():
		return
	var reader: SaveReader = SaveReader.new()
	var way: String = reader.text(data, "choice")
	var question: int = reader.integer(data, "asked", 0, state.hour)
	var reply: int = reader.integer(data, "answered", 0, state.hour)
	var count: int = reader.integer(data, "letters", 0, LETTER_DAYS.size())
	if reader.ok and (way.is_empty() or CHOICES.has(way)):
		choice = way
		asked = question
		answered = reply
		letters = count
