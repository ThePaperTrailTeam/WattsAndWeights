class_name JobsApp
extends OsApp
## Odd Jobs: the broken PCs of the street. It shows the repair on the workbench and the offer
## of now, with the words of the customer. The texts never name the fault.

## False until the workshop can hold the PC of a customer. Then nobody can finish a repair, so
## the program says this, and no line of the guide leads to a repair.
const CAN_FINISH: bool = false
## The place of a repair. It becomes `workshop/repair` with the workshop part.
const WORKSHOP: String = "workshop"

## The texts of each repair, by its id. `Main` reads them.
var texts: Dictionary = {}
## The text with no job. `Main` reads it.
var empty_text: String = "":
	set(value):
		empty_text = value
		empty_label.text = value
## A test can change it.
var can_finish: bool = CAN_FINISH

## The repair on the workbench, and the offer.
var taken: Card
var offer: Card
var workshop_button: Button
var give_button: Button
var take_button: Button
var refuse_button: Button
var empty_label: Label

var _state: GameState
var _key: String = ""


## One job: what is wrong, what the PC must do at the end, and the pay.
class Card:
	extends PanelContainer
	var state_label: Label = UiKit.label("", "CapsLabel")
	var title_label: Label = UiKit.paragraph("", "HeadLabel")
	var customer_label: Label = UiKit.paragraph("", "DimLabel")
	var complaint_label: Label = UiKit.paragraph("")
	var needs_label: Label = UiKit.paragraph("")
	var pay_label: Label = UiKit.paragraph("")
	var problem_label: Label = UiKit.paragraph("", "BadLabel")
	var keys: HBoxContainer = UiKit.row(6)

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var body: VBoxContainer = UiKit.column(6)
		add_child(body)
		state_label.uppercase = false
		for each: Control in [state_label, title_label, customer_label, complaint_label,
				needs_label, pay_label, problem_label, keys]:
			body.add_child(each)

	func show_job(job: RepairJob, text: Dictionary, problem: String) -> void:
		title_label.text = text.get("title", job.id)
		customer_label.text = "From %s" % text.get("customer", "a customer")
		complaint_label.text = text.get("complaint", "")
		needs_label.text = "At the end, the PC must reach %s TFLOPS and have %s GB of card memory." % [
			UiKit.number(job.min_tflops, 1), UiKit.count(ceili(job.min_vram_gb))]
		pay_label.text = "Pay: %s. You pay for the new parts." % UiKit.money(job.pay)
		problem_label.text = problem
		problem_label.visible = not problem.is_empty()


func _init() -> void:
	app_id = "jobs"
	title = "Odd Jobs"
	first_size = Vector2(600.0, 400.0)
	smallest = Vector2(460.0, 320.0)
	var body: VBoxContainer = UiKit.column(6)
	taken = Card.new()
	workshop_button = _key_of(taken, "Go to the workshop", func() -> void: go_wanted.emit(WORKSHOP))
	give_button = _key_of(taken, "Give it back...", _ask_to_give_back)
	offer = Card.new()
	take_button = _key_of(offer, "Take the job", take, "PrimaryButton")
	refuse_button = _key_of(offer, "Refuse", refuse)
	empty_label = UiKit.paragraph("")
	for each: Control in [taken, offer, empty_label]:
		body.add_child(each)
	var scroll: ScrollContainer = UiKit.scroll(body)
	scroll.theme_type_variation = "PlainScroll"
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	margin.add_child(scroll)
	add_child(margin)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	refresh()


func refresh() -> void:
	var job: RepairJob = _state.repair_offer()
	var key: String = "%s %s %d %s" % [
		"" if _state.repair == null else _state.repair.id, "" if job == null else job.id,
		_state.repair_days_left(), can_finish]
	if key == _key:
		return
	_key = key
	taken.visible = _state.repair != null
	if taken.visible:
		taken.state_label.text = "Your job. It has no time limit."
		taken.show_job(_state.repair, _text_of(_state.repair), "" if can_finish else
				"The workshop has no place for this PC yet, so you cannot finish the job now.")
	offer.visible = job != null
	if offer.visible:
		var days: int = _state.repair_days_left()
		offer.state_label.text = "New job. The offer ends %s." % (
				"today" if days == 1 else "in %d days" % days)
		var problem: String = _state.take_repair_problem()
		take_button.disabled = not problem.is_empty()
		if problem.is_empty() and not can_finish:
			problem = "The workshop has no place for this PC yet. You can take the job, but you " \
					+ "cannot finish it now."
		offer.show_job(job, _text_of(job), problem)
	empty_label.visible = not taken.visible and not offer.visible


## A new offer that the player can take now.
func badge() -> int:
	return 1 if _state != null and _state.repair == null and _state.repair_offer() != null else 0


func take() -> void:
	if _state.take_repair().is_empty():
		_show_again()


func refuse() -> void:
	if _state.refuse_repair().is_empty():
		_show_again()


func _show_again() -> void:
	refresh()
	changed.emit()


func _ask_to_give_back() -> void:
	ask(title, "Give the PC back as it is? You get no money.", ["Give it back", "Cancel"],
			func(index: int) -> void:
				if index == 0 and _state.give_back_repair().is_empty():
					_show_again())


func _text_of(job: RepairJob) -> Dictionary:
	return texts.get(job.id, {})


func _key_of(card: Card, text: String, action: Callable, variation: String = "") -> Button:
	var made: Button = UiKit.button(text, "", variation)
	made.pressed.connect(action)
	card.keys.add_child(made)
	return made
