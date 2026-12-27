class_name TrainForm
extends VBoxContainer
## The choices before a training run: the name, the size, and the tokens. It shows the
## memory, the time, the cost, and the expected quality before the start. Its look comes from
## `PaperTheme`. The form is for one machine and its helpers, or for a rack of the hall that trains at night. After
## the first model, it has two more pages, and `RecipeForm` makes them.

signal started

const SIZE_MIN: float = 0.1
const SIZE_MAX: float = 1.0
const TOKENS_MIN: float = 1.0
const TOKENS_MAX: float = 50.0
const TOKENS_STEP: float = 0.5
## A PC in a rack can have more memory and help, so it can make a larger model.
const RACK_SIZE_MAX: float = 3.0
const RACK_TOKENS_MAX: float = 100.0
## The first run takes about two minutes at 1x. A later run can take five minutes.
const FIRST_HOURS: float = 288.0
const LATER_HOURS: float = 720.0
const NIGHTS: int = 14
## A model with this many tokens for each parameter gets the most from its training time.
const TOKENS_FOR_SIZE: float = 20.0
## The expected quality is this much below or above the real one.
const GUESS: float = 0.15
const NAMES: Array[String] = [
	"Kevin 0.1", "Parrot Mini", "Clever Toaster", "Lawnmower LM", "Mostly Harmless",
	"Garage Genius", "Autocomplete Pro", "Brenda Large (Small)", "Definitely Awake",
	"Seven Words", "The Intern", "Prophet of Shelf 2", "Confident Bob", "Warm Regards",
	"Probably Fine", "Kevin 0.2 Final", "Kevin 0.2 Final 2",
]

var name_field: LineEdit
## The names of the pages: `run`, `kind`, and `text`.
var pages: PaperMarks
var recipe_form: RecipeForm
var size_slider: HSlider
var tokens_slider: HSlider
## The PCs in the same place for this run. The line and the slider show only if another PC is free.
var team_slider: HSlider
var team_label: Label
var memory_label: Label
var time_label: Label
var real_label: Label
var cost_label: Label
## The price of the text. It hides for free text.
var text_cost_label: Label
var quality_label: Label
## Names the processor when it feeds less than the speed of the cards.
var slow_label: Label
## Says what the network does to a run of more than one PC.
var network_label: Label
var better_label: Label
var warning_label: Label
var reason_label: Label
var start_button: Button

var _state: GameState
var _machine_id: int = 0
## The rack that trains at night, or 0.
var _rack: int = 0
var _size_label: Label
var _tokens_label: Label
var _next_name: int = 0
## The page with the name, the size, and the values.
var _run_page: VBoxContainer
## What the run makes, as `LabRules.expected` says.
var _plan: AiModel


func _init() -> void:
	add_theme_constant_override("separation", Palette.S8)
	pages = PaperMarks.new()
	pages.set_marks(PackedStringArray(["run", "kind", "text"]), PackedStringArray(["Run", "Recipe", "Training text"]), "run")
	pages.mark_chosen.connect(func(_id: String) -> void: refresh())
	add_child(pages)
	_run_page = UiKit.column(Palette.S8)
	add_child(_run_page)
	recipe_form = RecipeForm.new()
	recipe_form.changed.connect(refresh)
	add_child(recipe_form.kind_page)
	add_child(recipe_form.text_page)
	_run_page.add_child(UiKit.label("Name of the model", "CapsLabel"))
	var name_row: HBoxContainer = UiKit.row()
	_run_page.add_child(name_row)
	name_field = LineEdit.new()
	name_field.max_length = 24
	name_field.placeholder_text = "Name of the model"
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.text_changed.connect(func(_text: String) -> void: refresh())
	name_row.add_child(name_field)
	var other: Button = UiKit.button("Other name")
	other.tooltip_text = "Suggest a different name"
	other.pressed.connect(func() -> void:
		_suggest_name()
		refresh())
	name_row.add_child(other)

	_size_label = _slider_head("Size", "A larger model is better, but it needs more memory and time.")
	size_slider = _slider(SIZE_MIN, SIZE_MAX, 0.01)
	_tokens_label = _slider_head(
			"Training text", "More text makes a better model, but the run takes longer.")
	tokens_slider = _slider(TOKENS_MIN, TOKENS_MAX, TOKENS_STEP)
	team_label = _slider_head("PCs for this run", "More PCs work together, but they wait for the network.")
	team_slider = _slider(1.0, 2.0, 1.0)

	var well: PanelContainer = UiKit.panel("Well")
	_run_page.add_child(well)
	var values: VBoxContainer = UiKit.column(Palette.S4)
	well.add_child(values)
	memory_label = _value(values, "Memory")
	time_label = _value(values, "Game time")
	real_label = _value(values, "You wait at 1x")
	cost_label = _value(values, "Electricity")
	text_cost_label = _value(values, "Training text")

	slow_label = _note(_run_page)
	network_label = _note(_run_page)
	warning_label = _note(_run_page)
	quality_label = _value(self, "Expected quality")
	better_label = _note(self)
	reason_label = _note(self)
	start_button = UiKit.button("Start training", "", "PrimaryButton")
	start_button.pressed.connect(_start)
	add_child(start_button)


## Shows this machine with good first values.
func show_machine(state: GameState, machine_id: int) -> void:
	_state = state
	_rack = 0
	_machine_id = machine_id
	_reset_recipe()
	start_button.text = "Start training"
	var machine: Machine = state.find_machine(machine_id)
	var hours: float = FIRST_HOURS if state.models.is_empty() else LATER_HOURS
	var is_in_rack: bool = machine.site_id != Site.GARAGE
	size_slider.max_value = RACK_SIZE_MAX if is_in_rack else SIZE_MAX
	tokens_slider.max_value = RACK_TOKENS_MAX if is_in_rack else TOKENS_MAX
	team_slider.set_value_no_signal(1.0)
	var start: Vector2 = first_values(machine, hours, _state.effect("train_memory"))
	size_slider.set_value_no_signal(start.x)
	tokens_slider.set_value_no_signal(start.y)
	_suggest_name()
	refresh()


## Shows the servers of a rack in the hall, which train together at night. The values give a model in about
## `NIGHTS`.
func show_rack(state: GameState, rack: int) -> void:
	_state = state
	_rack = rack
	_reset_recipe()
	start_button.text = "Train at night"
	size_slider.max_value = RACK_SIZE_MAX
	tokens_slider.max_value = RACK_TOKENS_MAX
	size_slider.set_value_no_signal(SIZE_MIN)
	tokens_slider.set_value_no_signal(TOKENS_MIN)
	var machine: Machine = _shown_machine()
	if machine != null:
		var hours: float = float(NIGHTS * ShiftPlan.night_hours()) * _state.team_tflops(_ids()) / machine.work_tflops()
		var start: Vector2 = first_values(machine, hours, _state.effect("train_memory"))
		size_slider.set_value_no_signal(start.x)
		tokens_slider.set_value_no_signal(start.y)
	_suggest_name()
	refresh()


## The first run has no recipe to think about, so the form shows only one page.
func _reset_recipe() -> void:
	recipe_form.reset(_state)
	pages.selected = "run"
	pages.visible = not _state.models.is_empty()


## Goes to the first page. False if it shows already.
func go_back() -> bool:
	if pages.selected == "run":
		return false
	pages.selected = "run"
	refresh()
	return true


## The size and the tokens that give a good model on this machine in about `hours`. `memory` is the part of the
## usual memory that a run needs.
static func first_values(machine: Machine, hours: float, memory: float = 1.0) -> Vector2:
	var one: float = ModelMath.train_hours(1.0, 1.0, machine.work_tflops())
	if not is_finite(one):
		return Vector2(SIZE_MIN, TOKENS_MIN)
	var room: float = machine.usable_memory_gb() / (ModelMath.train_memory_gb(1.0) * memory)
	var size: float = minf(sqrt(hours / (one * TOKENS_FOR_SIZE)), room)
	size = clampf(floorf(size * 100.0 + 0.0001) / 100.0, SIZE_MIN, SIZE_MAX)
	var tokens: float = minf(hours / (one * size), machine.most_tokens_b())
	tokens = floorf(tokens / TOKENS_STEP) * TOKENS_STEP
	return Vector2(size, clampf(tokens, TOKENS_MIN, TOKENS_MAX))


## The quality that a person can expect, as whole numbers from low to high.
static func quality_range(params_b: float, tokens_b: float) -> Vector2i:
	return range_of(ModelMath.quality(ModelMath.loss(params_b, tokens_b, 1.0)))


static func range_of(real: float) -> Vector2i:
	return Vector2i(
			floori(real * (1.0 - GUESS)), mini(ceili(real * (1.0 + GUESS)) + 1, 100))


func refresh() -> void:
	if _state == null:
		return
	var recipe: Recipe = recipe_form.recipe
	_plan = LabRules.expected(_state, recipe, size_slider.value, tokens_slider.value)
	var machine: Machine = _shown_machine()
	if machine == null:
		return
	_run_page.visible = pages.selected == "run"
	recipe_form.kind_page.visible = pages.selected == "kind"
	recipe_form.text_page.visible = pages.selected == "text"
	# A fine-tune has the size of its first model, and its text is a part of the text of that model.
	size_slider.editable = not recipe.is_tune()
	tokens_slider.editable = not recipe.is_tune()
	var size: float = _run_size().x
	var tokens: float = _run_size().y
	recipe_form.refresh(tokens)
	_size_label.text = "%.2f billion parameters" % size
	_tokens_label.text = "%.1f billion tokens" % tokens
	_show_team(machine)
	_show_memory(machine, size)
	if machine.site_id != Site.GARAGE:
		_show_rack_time(machine, size, tokens)
	else:
		_show_time(machine, size, tokens)
	_show_slow(machine)
	var price: float = recipe.price(tokens)
	text_cost_label.text = UiKit.money(price)
	(text_cost_label.get_parent() as Control).visible = price > 0.0
	var guess: Vector2i = range_of(_plan.quality)
	quality_label.text = "%d to %d of 100" % [guess.x, guess.y]
	_show_best(_plan.quality)
	UiKit.tip(quality_label, "A guess from the size, the text, and the recipe of the model.\n"
			+ "The run shows the exact quality at its end.\n\n%s" % score_words(_plan))
	var problem: String = _state.night_problem(_rack, name_field.text, size_slider.value, tokens_slider.value, recipe) if _rack > 0 \
			else _state.training_problem(_machine_id, name_field.text, size_slider.value, tokens_slider.value, others(), recipe)
	reason_label.text = problem
	reason_label.visible = not problem.is_empty()
	start_button.disabled = not problem.is_empty()
	start_button.tooltip_text = problem


## The parameters and the tokens of the run.
func _run_size() -> Vector2:
	if not recipe_form.recipe.is_tune():
		return Vector2(size_slider.value, tokens_slider.value)
	return LabRules.size_of(_state, recipe_form.recipe, size_slider.value, tokens_slider.value)


## The five scores of a model in one line for each.
static func score_words(model: AiModel) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for score: String in Scores.ALL:
		lines.append("%s: %d" % [Scores.NAMES[score], roundi(model.score(score))])
	return "\n".join(lines)


## The machine whose memory the form shows. For a rack, it is the first server that can train this model, or
## the first one with work for the shift. Null if there is none.
func _shown_machine() -> Machine:
	if _rack == 0:
		return _state.find_machine(_machine_id)
	var ids: Array[int] = _crew()
	if not ids.is_empty():
		return _state.find_machine(ids[0])
	for machine: Machine in ShiftPlan.servers(_state, _rack):
		if _state.shift_plan.is_on_shift(_state, machine):
			return machine
	return null


func _crew() -> Array[int]:
	return _state.shift_plan.crew(_state, _rack, _run_size().x, _run_size().y, recipe_form.recipe)


## All machines of the run.
func _ids() -> Array[int]:
	if _rack > 0:
		var crew: Array[int] = _crew()
		return crew if not crew.is_empty() else [_shown_machine().id] as Array[int]
	var ids: Array[int] = [_machine_id]
	ids.append_array(others())
	return ids


## The PCs that work with this one, as the slider says.
func others() -> Array[int]:
	return _state.team_mates(_machine_id).slice(0, roundi(team_slider.value) - 1)


func _show_team(machine: Machine) -> void:
	var mates: Array[int] = []
	if _rack == 0:
		mates = _state.team_mates(_machine_id)
	team_slider.visible = not mates.is_empty()
	(team_label.get_parent() as Control).visible = team_slider.visible or _rack > 0
	# A range of one value is no choice, so the slider then keeps its last range and is hidden.
	team_slider.max_value = maxf(float(mates.size() + 1), 2.0)
	if mates.is_empty():
		team_slider.set_value_no_signal(1.0)
	var ids: Array[int] = _ids()
	var like: float = _state.team_tflops(ids) / machine.work_tflops() if machine.has_card() else 1.0
	team_label.text = "1 PC" if ids.size() == 1 else "%d PCs work like %.1f" % [ids.size(), like]
	var names: PackedStringArray = PackedStringArray()
	for id: int in ids:
		names.append(_state.find_machine(id).name)
	UiKit.tip(team_label, "This run uses: %s.\nEach PC holds the full model and all of its text." % ", ".join(names))
	network_label.visible = ids.size() > 1 and like < 0.9 * float(ids.size())
	if network_label.visible:
		var gbit: int = _state.find_site(machine.site_id).switch_gb
		network_label.text = "The PCs wait for the switch of %d Gbit/s.%s" % [gbit,
			" This PC alone is faster." if like <= 1.0 else ""]
		if gbit < Site.SWITCH_SPEEDS[-1]:
			network_label.text += " A faster switch helps."


## Says when the player has a model that is as good as this one.
func _show_best(quality: float) -> void:
	var best: AiModel = null
	for model: AiModel in _state.models:
		if model.recipe.type == recipe_form.recipe.type and (best == null or model.quality > best.quality):
			best = model
	better_label.visible = best != null and roundi(quality) <= roundi(best.quality)
	if better_label.visible:
		better_label.text = "%s has %d of 100. Use more parameters or more text to be better." % [
			best.name, roundi(best.quality)]


func _show_memory(machine: Machine, size: float) -> void:
	var recipe: Recipe = recipe_form.recipe
	var need: float = _state.train_memory_gb(size, recipe)
	# The messages of the game round the need up in the same way.
	memory_label.text = "%s of %s GB" % [
		UiKit.number(ceilf(need * 10.0 - 0.0001) / 10.0, 1), UiKit.number(machine.usable_memory_gb())]
	UiKit.tint(memory_label, Tone.NIGHT_0 if need <= machine.usable_memory_gb() else Tone.RED_PRINT)
	UiKit.tip(memory_label, "%.2f billion parameters x %s GB = %s GB\n" % [
		size, UiKit.number(_state.train_memory_gb(1.0, recipe)), UiKit.number(need)]
			+ "%s has %s GB of card memory.\nIts %s GB of PC memory feed %s GB of card memory. The smaller one counts." % [
				machine.name, UiKit.number(machine.memory_gb), UiKit.number(machine.pc_memory_gb),
				UiKit.number(machine.pc_memory_gb / ModelMath.PC_GB_FOR_CARD_GB)])


## Says that the processor slows the run, and how many cores do not.
func _show_slow(machine: Machine) -> void:
	slow_label.visible = machine.fed_tflops < machine.speed_tflops
	if slow_label.visible:
		slow_label.text = "The processor slows this run. Its %s cores feed %s TFLOPS, but the cards have %s. %d cores feed them all." % [
			UiKit.number(machine.build.parts_in("cpu")[0].num("cores")), UiKit.number(machine.fed_tflops),
			UiKit.number(machine.speed_tflops), ModelMath.cores_for(machine.asked_tflops)]


## A hot PC trains slower, so the time uses the heat of the garage with this PC at work.
func _show_time(machine: Machine, size: float, tokens: float) -> void:
	var watts: float = _state.power_watts() - machine.watts() + machine.load_watts
	var celsius: float = machine.busy_temperature(_state.temperature_at(watts))
	var heat: float = RoomPower.speed_factor(celsius)
	var speed: float = _state.training_speed(celsius)
	var hours: float = ModelMath.train_hours(size, tokens, machine.work_tflops()) / speed
	time_label.text = UiKit.game_time(hours)
	var help: String = "6 x %.2f billion x %.1f billion operations\n/ %s TFLOPS = %s" % [
		size, tokens, UiKit.number(machine.work_tflops()), UiKit.game_time(hours * speed)]
	if heat < 1.0:
		help += "\nThis PC gets %s at work, so it runs at %d percent." % [
			Units.heat(celsius), roundi(heat * 100.0)]
	if speed != heat:
		help += "\nYour items make each training %s percent faster." % \
				UiKit.number(_state.buff("training_speed") * 100.0, 1)
	if speed != 1.0:
		help += "\n= %s" % UiKit.game_time(hours)
	UiKit.tip(time_label, help)
	real_label.text = UiKit.real_time(hours)
	UiKit.tip(real_label, "One game day is 10 seconds at 1x.\nAt 10x: %s. At 100x: %s." % [
		UiKit.real_time(hours, 10.0), UiKit.real_time(hours, 100.0)])
	var cost: float = _state.electricity(machine.load_watts) * hours
	cost_label.text = UiKit.money(cost)
	UiKit.tip(cost_label, "%d W x %d hours x $%.2f for each kWh = %s" % [
		roundi(machine.load_watts), roundi(hours), _state.electricity(1000.0), UiKit.money(cost)])
	var warning: String = ""
	if machine.load_watts > machine.supply_watts:
		warning = "The power supply gives %d W, but this PC needs %d W at work. It turns off." % [
			roundi(machine.supply_watts), roundi(machine.load_watts)]
	elif watts > _state.power_limit():
		warning = "The garage then needs %s W. The breaker trips above %s W." % [
			UiKit.count(roundi(watts)), UiKit.count(roundi(_state.power_limit()))]
	warning_label.text = warning
	warning_label.visible = not warning.is_empty()


## The time in a place with racks, with the heat and the network of all PCs of the run.
func _show_rack_time(machine: Machine, size: float, tokens: float) -> void:
	var kind: SiteKind = SiteKind.of(machine.site_id)
	var ids: Array[int] = _ids()
	var look: Dictionary = _state.team_outlook(ids)
	var speed: float = look["speed"]
	var tflops: float = _state.team_tflops(ids)
	var hours: float = ModelMath.train_hours(size, tokens, tflops) / speed
	# The run waits in the day, so its time on the clock is longer than its work.
	var clock: float = ShiftPlan.clock_hours(_state.hour, hours) if _rack > 0 else hours
	time_label.text = UiKit.game_time(clock)
	var help: String = "6 x %.2f billion x %.1f billion operations\n/ %s TFLOPS = %s" % [
		size, tokens, UiKit.number(tflops), UiKit.game_time(hours * speed)]
	if RoomPower.speed_factor(look["hottest_c"]) < 1.0:
		help += "\nThe hottest PC gets %s at work, so it is slower." % Units.heat(look["hottest_c"])
	if speed != 1.0:
		help += "\n= %s" % UiKit.game_time(hours)
	if _rack > 0:
		help += "\nThey work %d hours each night, so it takes %s." % [ShiftPlan.night_hours(), UiKit.game_time(clock)]
	UiKit.tip(time_label, help)
	real_label.text = UiKit.real_time(clock)
	UiKit.tip(real_label, "One game day is 10 seconds at 1x.\nAt 10x: %s. At 100x: %s." % [
		UiKit.real_time(clock, 10.0), UiKit.real_time(clock, 100.0)])
	var cost: float = _state.electricity(look["watts"]) * hours
	cost_label.text = UiKit.money(cost)
	UiKit.tip(cost_label, "%d W x %d hours x $%.2f for each kWh = %s\nThe cooling is not in it." % [
		roundi(look["watts"]), roundi(hours), _state.electricity(1000.0), UiKit.money(cost)])
	var warning: String = ""
	for id: int in ids:
		var one: Machine = _state.find_machine(id)
		if warning.is_empty() and one.load_watts > one.supply_watts:
			warning = "The power supply of %s gives %d W, but this PC needs %d W at work. It turns off." % [
				one.name, roundi(one.supply_watts), roundi(one.load_watts)]
	if warning.is_empty() and look["rack"] > 0:
		warning = "Rack %d then needs too many watts. Its breaker trips above %s W." % [
			look["rack"], UiKit.count(roundi(kind.rack_limit_w))]
	elif warning.is_empty() and look["room_watts"] > _state.power_limit(kind.id):
		warning = "The %s then needs %s W. The breaker trips above %s W." % [
			kind.title, UiKit.count(roundi(look["room_watts"])), UiKit.count(roundi(_state.power_limit(kind.id)))]
	if _rack > 0:
		warning = "\n".join(([warning] if not warning.is_empty() else []) + ShiftOutlook.warnings(_state, _rack, ids))
	warning_label.text = warning
	warning_label.visible = not warning.is_empty()


func _start() -> void:
	if _rack > 0:
		if _state.start_night_training(_rack, name_field.text, size_slider.value, tokens_slider.value, recipe_form.recipe).is_empty():
			started.emit()
		return
	if _state.start_training(
			_machine_id, name_field.text, size_slider.value, tokens_slider.value, others(), recipe_form.recipe).is_empty():
		started.emit()


## The next name of the list that no model has.
func _suggest_name() -> void:
	var used: Array[String] = []
	for model: AiModel in _state.models:
		used.append(model.name)
	for run: TrainingRun in _state.runs + _state.shift_plan.waiting_runs(_state):
		used.append(run.model.name)
	for step: int in NAMES.size():
		var name: String = NAMES[_next_name % NAMES.size()]
		_next_name += 1
		if not used.has(name) and name != name_field.text:
			name_field.text = name
			return
	name_field.text = "Model %d" % (used.size() + 1)


func _slider_head(name: String, help: String) -> Label:
	var line: HBoxContainer = UiKit.row()
	_run_page.add_child(line)
	line.add_child(UiKit.label(name, "", help))
	line.add_child(UiKit.spring())
	var value: Label = UiKit.label("", "NumberLabel", help)
	line.add_child(value)
	return value


func _slider(low: float, high: float, step: float) -> HSlider:
	var made: HSlider = HSlider.new()
	made.min_value = low
	made.max_value = high
	made.step = step
	made.custom_minimum_size.y = 20.0
	made.value_changed.connect(func(_value: float) -> void: refresh())
	_run_page.add_child(made)
	return made


func _value(parent: Container, name: String) -> Label:
	var line: HBoxContainer = UiKit.value_row(name)
	parent.add_child(line)
	return line.get_child(-1) as Label


func _note(parent: Container) -> Label:
	var made: Label = UiKit.paragraph("", "SmallLabel")
	UiKit.tint(made, Metal.PEN)
	made.visible = false
	parent.add_child(made)
	return made
