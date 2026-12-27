class_name PeopleApp
extends OsApp
## The two desks of the office, and the night shift of the hall. The player reads the letter of the person who wants a job, hires that
## person, and lets somebody go. The program is on the computer only after the move to the office.

const JOBS: Dictionary[String, String] = {Staff.TECHNICIAN: "Technician", Staff.SALES: "Salesperson", Staff.NIGHT: "Night technician"}

## The name, the letter, and the line about the desk of each person, by the key. `Main` reads them.
var texts: Dictionary = {}

var wage_label: Label
var list: OsList
var name_label: Label
var letter_label: Label
## What this job does for the company.
var job_label: Label
var state_label: Label
var hire_button: Button
var go_button: Button

var _state: GameState
var _key: String = ""


func _init() -> void:
	app_id = "people"
	title = "People"
	first_size = Vector2(580.0, 440.0)
	smallest = Vector2(520.0, 420.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	var now: PanelContainer = UiKit.panel()
	body.add_child(now)
	wage_label = UiKit.paragraph("")
	now.add_child(wage_label)
	list = OsList.new()
	list.columns = [
		OsList.Column.make("Job", 124.0, 0.0), OsList.Column.make("Person", 150.0, 1.0),
		OsList.Column.make("Wage a day", 96.0, 0.0, true), OsList.Column.make("State", 130.0, 0.0)]
	list.picked.connect(func(_id: String) -> void: _show_desk())
	body.add_child(list)
	var page: PanelContainer = UiKit.panel()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(page)
	var side_body: VBoxContainer = UiKit.column(6)
	side_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll: ScrollContainer = UiKit.scroll(side_body)
	scroll.theme_type_variation = "PlainScroll"
	page.add_child(scroll)
	name_label = UiKit.paragraph("", "HeadLabel")
	letter_label = UiKit.paragraph("")
	job_label = UiKit.paragraph("")
	state_label = UiKit.paragraph("", "DimLabel")
	for each: Label in [name_label, letter_label, job_label, state_label]:
		side_body.add_child(each)
	var keys: HBoxContainer = UiKit.row(6)
	body.add_child(keys)
	hire_button = UiKit.button("Hire", "", "PrimaryButton")
	hire_button.pressed.connect(_on_hired)
	keys.add_child(hire_button)
	go_button = UiKit.button("Let go...")
	go_button.pressed.connect(_ask_to_let_go)
	keys.add_child(go_button)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	refresh()
	list.select(Staff.JOBS[0])
	_show_desk()


func refresh() -> void:
	var rows: Array[OsList.Row] = []
	var key: String = str(_state.hour / 24)
	var jobs: Array[String] = _jobs()
	list.custom_minimum_size.y = OsList.EDGE * 2.0 + OsList.HEAD + OsList.LINE * float(jobs.size())
	for job: String in jobs:
		var one: Staff.Person = _state.person(job)
		var row: OsList.Row = OsList.Row.make(job, PackedStringArray([
			JOBS[job], person_name(_key_of(job)), UiKit.money(Staff.WAGES[job]), _state_word(one)]), one == null)
		rows.append(row)
		key += "|%s|%s" % [" ".join(row.cells), "" if one == null else _work_text(one)]
	if key == _key:
		return
	_key = key
	wage_label.text = "Nobody works here, except you. You get no wage." if _state.staff.is_empty() \
			else "The wages are %s a day." % UiKit.money(_state.wages_per_hour() * 24.0)
	list.show_rows(rows)
	_show_desk()


## The jobs of the company. The night shift comes with the hall.
func _jobs() -> Array[String]:
	return Staff.JOBS + Staff.HALL_JOBS if _state.has_hall() else Staff.JOBS


## The name for the key of a person.
func person_name(key: String) -> String:
	return _text(key, "name", key)


func _text(key: String, field: String, other: String = "") -> String:
	return (texts.get(key, {}) as Dictionary).get(field, other)


## The person at this desk, or the one who wants it.
func _key_of(job: String) -> String:
	var one: Staff.Person = _state.person(job)
	return _state.applicant(job) if one == null else one.key


func _state_word(one: Staff.Person) -> String:
	if one == null:
		return "Wants the job"
	if one.job == Staff.SALES:
		return "On the phone"
	if one.machine_id != 0:
		return "Repairs a PC"
	return "At home" if one.job == Staff.NIGHT and RepairCrew.is_day(_state.hour) else "Ready"


func _show_desk() -> void:
	var job: String = list.selected
	if not JOBS.has(job):
		return
	var one: Staff.Person = _state.person(job)
	var key: String = _key_of(job)
	name_label.text = "%s, %s" % [person_name(key), JOBS[job].to_lower()]
	letter_label.text = _text(key, "letter" if one == null else "desk")
	job_label.text = _job_text(job)
	state_label.text = "The first day is today. You can let a person go, and then you pay %d more days." % Staff.NOTICE_DAYS \
			if one == null else _work_text(one)
	hire_button.visible = one == null
	hire_button.text = "Hire for %s a day" % UiKit.money(Staff.WAGES[job])
	hire_button.disabled = not _state.hire_problem(job).is_empty()
	go_button.visible = one != null


func _job_text(job: String) -> String:
	if job == Staff.TECHNICIAN:
		var text: String = "A technician changes the dead part of a PC in %d hours, at day and at night. If you have no spare part of the same kind, the technician orders one with your money." % Staff.REPAIR_HOURS
		return text if not _state.has_hall() else text + " In the hall, no work starts after %d:00, because the last bus goes then. It starts again at %02d:00." % [
				RepairCrew.DAY_END, RepairCrew.DAY_START]
	if job == Staff.NIGHT:
		return "This technician works only in the hall, from %d:00 to %02d:00. A part that dies at 02:00 does not wait for the morning, and a missing part comes one day sooner. This saves more than the wage only while the customers need all servers of the hall." % [
				RepairCrew.DAY_END, RepairCrew.DAY_START]
	return "A salesperson brings an offer of a contract each %d days. Without one, an offer comes each %d days." % [
		Staff.OFFER_DAYS, ContractBook.EVERY_DAYS]


func _work_text(one: Staff.Person) -> String:
	var days: int = (_state.hour - one.since) / 24 + 1
	var text: String = "Day %d in the company." % days
	if one.job == Staff.SALES:
		return text
	var machine: Machine = _state.find_machine(one.machine_id)
	if machine != null:
		return text + " Now at work on %s, hour %d of %d." % [machine.name, one.work_hours, Staff.REPAIR_HOURS]
	var next: Machine = RepairCrew.next_repair(_state, one)
	if next != null:
		return text + " The next PC is %s." % next.name
	for each: Machine in _state.machines:
		if each.dead_part.is_empty() or not RepairCrew.covers(one.job, each.site_id) or _is_in_work(each):
			continue
		if not RepairCrew.is_on_duty(one.job, each.site_id, _state.hour):
			return text + " %s waits until %02d:00." % [
					each.name, RepairCrew.DAY_END if one.job == Staff.NIGHT else RepairCrew.DAY_START]
		return text + " %s waits for a spare part: %s." % [each.name, _state.catalog.find(each.dead_part).name]
	return text + (" No PC of the hall waits for a repair." if one.job == Staff.NIGHT else " No PC waits for a repair.")


func _is_in_work(machine: Machine) -> bool:
	return _state.staff.any(func(one: Staff.Person) -> bool: return one.machine_id == machine.id)


func _on_hired() -> void:
	if _state.hire(list.selected).is_empty():
		_show_again()


func _ask_to_let_go() -> void:
	var job: String = list.selected
	var one: Staff.Person = _state.person(job)
	if one == null:
		return
	ask(title, "Let %s go? You pay the wages of %d more days: %s." % [
			person_name(one.key), Staff.NOTICE_DAYS, UiKit.money(Staff.WAGES[job] * Staff.NOTICE_DAYS)],
			["Let go", "Cancel"], func(index: int) -> void:
				if index == 0 and _state.let_go(job).is_empty():
					_show_again())


func _show_again() -> void:
	_key = ""
	refresh()
	changed.emit()
