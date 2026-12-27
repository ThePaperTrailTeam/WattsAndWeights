class_name RecipeForm
extends RefCounted
## Two pages of the training form: `kind_page` has the type of the model, its start, and its precision, and
## `text_page` has the sources of its text. They change `recipe`, and then they send `changed`.

signal changed

## The best models that a fine-tune can start from. More of them would make a long way around.
const MOST_STARTS: int = 5

var recipe: Recipe = Recipe.new()
var kind_page: VBoxContainer = UiKit.column(Palette.S8)
var text_page: VBoxContainer = UiKit.column(2)
var type_marks: PaperMarks
var type_label: Label
## The builds that the research opened. The page has no line for them before.
var design_marks: PaperMarks
var design_label: Label
## Goes to the next model that the run can start from. The first choice is a run from zero.
var start_key: PaperButton
var focus_marks: PaperMarks
var bits_marks: PaperMarks
var bits_label: Label
var test_tick: PaperChoice
var text_label: Label
## The line of each source, by its id.
var ticks: Dictionary[String, PaperChoice] = {}

var _state: GameState
var _focus_head: Label
var _design_head: Label
var _sources: Array[String] = []


func _init() -> void:
	kind_page.add_child(UiKit.label("Type of the model", "CapsLabel"))
	type_marks = _marks(kind_page, func(id: String) -> void:
		recipe.type = id
		# A model of a different family is no start for this type.
		if not _starts().any(func(one: Array) -> bool: return one[0] == recipe.base_id and one[1] == recipe.base_rival):
			_start_from([0, ""]))
	type_label = _text(kind_page)
	_design_head = UiKit.label("Build", "CapsLabel")
	kind_page.add_child(_design_head)
	design_marks = _marks(kind_page, func(id: String) -> void: recipe.design = id)
	design_label = _text(kind_page)
	kind_page.add_child(UiKit.label("Start", "CapsLabel"))
	start_key = PaperButton.new()
	start_key.tooltip_text = "A run from zero learns all of its text. A fine-tune takes a model that is ready, and it makes one score better in a tenth of the time.\nClick for the next one."
	start_key.pressed.connect(_next_start)
	kind_page.add_child(start_key)
	_focus_head = UiKit.label("The score to make better", "CapsLabel")
	kind_page.add_child(_focus_head)
	focus_marks = _marks(kind_page, func(id: String) -> void: recipe.focus = id)
	kind_page.add_child(UiKit.label("Precision", "CapsLabel"))
	bits_marks = _marks(kind_page, func(id: String) -> void: recipe.bits = id.to_int())
	bits_label = _text(kind_page)
	test_tick = PaperChoice.new("Add the questions of the public test")
	test_tick.tick = 0
	test_tick.detail = "The result of the test is much better. The model is not. People may find out."
	test_tick.pressed.connect(func() -> void:
		recipe.has_test = not recipe.has_test
		_tell())
	kind_page.add_child(test_tick)
	text_page.add_child(UiKit.label("Up to %d sources, each with the same part" % Recipe.MOST_SOURCES, "CapsLabel"))
	for source: DataSource in DataSource.all():
		var line: PaperChoice = PaperChoice.new(source.name)
		line.tick = 0
		line.pressed.connect(_turn.bind(source.id))
		ticks[source.id] = line
		text_page.add_child(line)
	text_label = _text(text_page)


## Starts again with the usual recipe.
func reset(state: GameState) -> void:
	_state = state
	recipe = Recipe.new()
	_sources = [DataSource.USUAL]
	refresh(1.0)


## `tokens_b` is the text of the run now.
func refresh(tokens_b: float) -> void:
	var type: ModelType = ModelType.of(recipe.type)
	var ids: PackedStringArray = PackedStringArray()
	var names: PackedStringArray = PackedStringArray()
	for one: ModelType in ModelType.all():
		ids.append(one.id)
		names.append(one.name)
	type_marks.set_marks(ids, names, recipe.type)
	type_label.text = "%s It needs %s of the training memory of a chat." % [type.about, _times(type.memory)] if type.memory != 1.0 else type.about
	_show_design()
	_show_start()
	_focus_head.visible = recipe.is_tune()
	focus_marks.visible = recipe.is_tune()
	names = PackedStringArray()
	for score: String in Scores.LEARNED:
		names.append(Scores.NAMES[score])
	focus_marks.set_marks(PackedStringArray(Scores.LEARNED), names, recipe.focus)
	bits_marks.set_marks(PackedStringArray(["16", "8"]), PackedStringArray(["16 bits", "8 bits"]), str(recipe.bits))
	bits_label.text = "The usual precision." if recipe.bits == 16 \
			else "It needs %d percent less memory. The model loses %d points." % [
				roundi((1.0 - Recipe.SMALL_MEMORY) * 100.0), roundi(Recipe.SMALL_COST)]
	test_tick.tick = 1 if recipe.has_test else 0
	for id: String in ticks:
		_show_source(ticks[id], DataSource.find(id), tokens_b)
	text_label.text = _text_words(tokens_b)


## A fine-tune keeps the build of its first model, so the marks are only for a run from zero.
func _show_design() -> void:
	var ids: PackedStringArray = PackedStringArray()
	var names: PackedStringArray = PackedStringArray()
	for id: String in ModelDesign.ALL:
		if ModelDesign.problem(_state, id).is_empty():
			ids.append(id)
			names.append(ModelDesign.NAMES[id])
	var is_open: bool = ids.size() > 1 and not recipe.is_tune()
	for each: Control in [_design_head, design_marks, design_label] as Array[Control]:
		each.visible = is_open
	if is_open:
		design_marks.set_marks(ids, names, recipe.design)
		design_label.text = ModelDesign.ABOUT[recipe.design]


## The price and the danger of the text in one or two sentences.
func _text_words(tokens_b: float) -> String:
	var price: float = recipe.price(tokens_b)
	var words: String = "This text is free." if price <= 0.0 else "This text costs %s." % UiKit.money(price)
	var risk: float = recipe.risk()
	if risk > 1.0:
		return words + " A court will probably ask about it."
	if risk > 0.3:
		return words + " A court can ask about it."
	return words + (" A court has a small chance with it." if risk > 0.0 else " Nobody can go to court about it.")


func _show_source(line: PaperChoice, source: DataSource, tokens_b: float) -> void:
	var is_in: bool = _sources.has(source.id)
	line.tick = 1 if is_in else 0
	line.caption = source.name if source.price <= 0.0 else "%s, %s a billion" % [source.name, UiKit.cash(source.price)]
	var points: PackedStringArray = PackedStringArray()
	for score: String in Scores.LEARNED:
		if source.scores[score] != 0.0:
			points.append("%s %+d" % [Scores.NAMES[score], roundi(source.scores[score])])
	line.tooltip_text = "%s\n\nQuality of the text: %d percent of the web.\n%s" % [
		source.about, roundi(source.quality * 100.0), ", ".join(points)]
	var problem: String = LabRules.source_problem(_state, source.id)
	if problem.is_empty() and source.most > 0.0 and is_in:
		problem = LabRules.source_problem(_state, source.id, tokens_b * recipe.data.get(source.id, 0.0))
	line.disabled = not is_in and (not problem.is_empty() or _sources.size() >= Recipe.MOST_SOURCES)
	if not problem.is_empty():
		line.tooltip_text += "\n\n" + problem
	line.queue_redraw()


## Takes a source in or out. The last one stays, because a model needs text.
func _turn(id: String) -> void:
	if _sources.has(id):
		if _sources.size() > 1:
			_sources.erase(id)
	elif _sources.size() < Recipe.MOST_SOURCES:
		_sources.append(id)
	recipe.use_sources(_sources)
	_tell()


# ---------------------------------------------------------------- the start of the run

## What a run of this type can start from: the number of a model, or the company of an open one.
func _starts() -> Array[Array]:
	var found: Array[Array] = [[0, ""]]
	var family: String = ModelType.of(recipe.type).family
	var own: Array[AiModel] = _state.models.filter(func(model: AiModel) -> bool:
		return ModelType.of(model.recipe.type).family == family)
	own.sort_custom(func(a: AiModel, b: AiModel) -> bool: return a.quality > b.quality)
	for model: AiModel in own.slice(0, MOST_STARTS):
		found.append([model.id, ""])
	if family == ModelType.of(ModelType.CHAT).family:
		for rival: Rival in LabRules.open_rivals(_state):
			found.append([0, rival.company.id])
	return found


func _next_start() -> void:
	var all: Array[Array] = _starts()
	var now: int = 0
	for index: int in all.size():
		if all[index][0] == recipe.base_id and all[index][1] == recipe.base_rival:
			now = index
	_start_from(all[(now + 1) % all.size()])
	_tell()


func _start_from(start: Array) -> void:
	recipe.base_id = start[0]
	recipe.base_rival = start[1]


func _show_start() -> void:
	start_key.reason = "" if _starts().size() > 1 else "no model of this type to start from"
	start_key.caption = "From zero"
	start_key.detail = "next" if _starts().size() > 1 else ""
	if recipe.base_id > 0 and _state.find_model(recipe.base_id) != null:
		start_key.caption = "Fine-tune %s" % _state.find_model(recipe.base_id).name
	for rival: Rival in LabRules.open_rivals(_state):
		if rival.company.id == recipe.base_rival:
			start_key.caption = "Fine-tune the open model of %s" % rival.company.name


# ---------------------------------------------------------------- the parts

func _tell() -> void:
	changed.emit()


func _times(value: float) -> String:
	return "%s times" % UiKit.number(value, 1) if value > 1.0 else "%d percent" % roundi(value * 100.0)


func _marks(page: Container, action: Callable) -> PaperMarks:
	var made: PaperMarks = PaperMarks.new()
	made.mark_chosen.connect(func(id: String) -> void:
		action.call(id)
		_tell())
	page.add_child(made)
	return made


func _text(page: Container) -> Label:
	var made: Label = UiKit.paragraph("", "SmallLabel")
	page.add_child(made)
	return made
