class_name Lab
extends GameArea
## The research of the company. It starts in the office. The people and each better model give points, and the points
## go into the step that the player selected. `ResearchBook` has the steps.
## Its event is `research_done`: `id`, `name`, and `branch`.

## The points for each point of quality that a new model is better than all models of the player before it.
const FOR_QUALITY: float = 1.0

## The ids of the steps that are ready, in the order of their end.
var done: Array[String] = []
## The points that no step used yet.
var points: float = 0.0
## The step that the points go into, or an empty text.
var topic: String = ""
## The points of all days, for the screen.
var total: float = 0.0
var book: ResearchBook = ResearchBook.standard()

## The best quality that already gave its points.
var _seen_quality: float = 0.0
var _factors: Dictionary[String, float] = {}


func key() -> String:
	return "lab"


func effect(name: String) -> float:
	return _factors.get(name, 1.0)


func step(state: GameState) -> void:
	var best: float = Rivals.best_quality(state)
	if best > _seen_quality:
		if state.has_office():
			add(FOR_QUALITY * (best - _seen_quality))
		_seen_quality = best
	var now: ResearchBook.Step = book.find(topic)
	if now != null and points >= now.cost:
		_finish(state, now)


func add(amount: float) -> void:
	points += amount
	total += amount


## True if a step that is ready opened this rule.
func has(rule: String) -> bool:
	return done.any(func(id: String) -> bool: return book.find(id).opens == rule)


## Why the research of this step cannot start, or an empty text.
func topic_problem(state: GameState, id: String) -> String:
	var one: ResearchBook.Step = book.find(id)
	if one == null:
		return "There is no research with the name %s." % id
	if done.has(id):
		return "%s is ready." % one.name
	if not state.has_office():
		return "The research starts in the office. The garage has no whiteboard."
	var before: ResearchBook.Step = book.before(one)
	if before != null and not done.has(before.id):
		return "First you need %s." % before.name
	if not one.place.is_empty() and state.find_site(one.place) == null:
		return "This research needs %s." % SiteKind.of(one.place).a_title
	return ""


## The points go into this step. The step before it loses nothing, because the points are only used at the end.
func start(state: GameState, id: String) -> String:
	var problem: String = topic_problem(state, id)
	if not problem.is_empty():
		return problem
	topic = id
	return state._done()


## True if the points wait for a step that the player can select.
func is_waiting(state: GameState) -> bool:
	return topic.is_empty() and book.all().any(func(one: ResearchBook.Step) -> bool:
		return points >= one.cost and topic_problem(state, one.id).is_empty())


func _finish(state: GameState, one: ResearchBook.Step) -> void:
	points -= one.cost
	topic = ""
	done.append(one.id)
	_count_factors()
	# A run keeps its progress, but the network and the speed are different now.
	for run: TrainingRun in state.runs:
		TrainingRules._read_run(state, run)
	state._events.append({"type": "research_done", "id": one.id, "name": one.name, "branch": ResearchBook.BRANCHES[one.branch][0]})


func _count_factors() -> void:
	_factors.clear()
	for id: String in done:
		var effects: Dictionary[String, float] = book.find(id).effects
		for name: String in effects:
			_factors[name] = _factors.get(name, 1.0) * effects[name]


func to_dict() -> Dictionary:
	return {"done": done.duplicate(), "points": points, "topic": topic, "total": total, "seen": _seen_quality}


## A step that is not in the book any more is not in the save.
func read(data: Dictionary, state: GameState) -> void:
	done.clear()
	points = 0.0
	total = 0.0
	topic = ""
	# An old save gets no points for the models that it already has.
	_seen_quality = Rivals.best_quality(state)
	if not data.is_empty():
		var reader: SaveReader = SaveReader.new()
		var ids: Array[String] = reader.texts(data, "done")
		var now: float = reader.number(data, "points", 0.0, GameState.MAX_MONEY)
		var sum: float = reader.number(data, "total", 0.0, GameState.MAX_MONEY)
		var chosen: String = reader.text(data, "topic")
		var seen: float = reader.number(data, "seen", 0.0, 100.0)
		if reader.ok:
			for id: String in ids:
				if book.find(id) != null and not done.has(id):
					done.append(id)
			points = now
			total = sum
			_seen_quality = seen
			topic = chosen if topic_problem(state, chosen).is_empty() else ""
	_count_factors()
