class_name PeopleApp
extends OsApp
## The jobs of the office, and the night shift of the hall. The player reads the letters of the people who want a job, hires one of
## them, changes the wage, answers the offer of a rival, and lets somebody go. The program is on the computer only after the move
## to the office. A topic is a job.

## The part of the usual wage that one push on a key adds or takes away.
const WAGE_STEP: float = 0.1
const HELP_TEXTS: Dictionary[String, String] = {
	Crew.BREAKER: "Resets a breaker and stops the newest work that is too much for it.",
	Crew.DUST: "Blows out the dust of a place when there is much of it.",
	Crew.PRICE: "Sets the fair price of your models each morning.",
}

## The name, the letter, and the line about the desk of each person, by the key. `Main` reads them.
var texts: Dictionary = {}

var wage_label: Label
var list: OsList
var name_label: Label
var letter_label: Label
## The skill, the mood, and what is special about the person.
var skill_label: Label
## What this job does for the company.
var job_label: Label
var state_label: Label
var offer_panel: PanelContainer
var offer_label: Label
var pay_button: Button
var leave_button: Button
## The tasks that a person can do for the player, by the task, and why the person cannot do each one yet.
var help_checks: Dictionary[String, CheckBox] = {}
var help_labels: Dictionary[String, Label] = {}
var hire_button: Button
var next_button: Button
var less_button: Button
var more_button: Button
var go_button: Button

var _state: GameState
var _key: String = ""
## The index of the letter that the player reads, for a free desk.
var _letter: int = 0


func _init() -> void:
	app_id = "people"
	title = "People"
	first_size = Vector2(640.0, 560.0)
	smallest = Vector2(600.0, 500.0)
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
		OsList.Column.make("Job", 120.0, 0.0), OsList.Column.make("Person", 130.0, 1.0),
		OsList.Column.make("Skill", 48.0, 0.0, true), OsList.Column.make("Mood", 74.0, 0.0),
		OsList.Column.make("Wage a day", 84.0, 0.0, true), OsList.Column.make("State", 112.0, 0.0)]
	list.picked.connect(func(_id: String) -> void:
		_letter = 0
		_show_desk())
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
	skill_label = UiKit.paragraph("")
	job_label = UiKit.paragraph("")
	state_label = UiKit.paragraph("", "DimLabel")
	_make_offer()
	for each: Control in [name_label, offer_panel, letter_label, skill_label, job_label, state_label]:
		side_body.add_child(each)
	for task: String in Crew.TASKS:
		var box: CheckBox = CheckBox.new()
		box.text = HELP_TEXTS[task]
		box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.toggled.connect(func(is_on: bool) -> void: _do(_state.crew().set_help(_state, task, is_on)))
		help_checks[task] = box
		help_labels[task] = UiKit.paragraph("", "DimLabel")
		side_body.add_child(box)
		side_body.add_child(help_labels[task])
	var keys: HBoxContainer = UiKit.row(6)
	body.add_child(keys)
	hire_button = UiKit.button("Hire", "", "PrimaryButton")
	hire_button.pressed.connect(_on_hired)
	keys.add_child(hire_button)
	next_button = UiKit.button("")
	next_button.pressed.connect(func() -> void:
		_letter += 1
		_show_desk())
	keys.add_child(next_button)
	less_button = UiKit.button("Pay less")
	less_button.pressed.connect(_change_wage.bind(-1))
	keys.add_child(less_button)
	more_button = UiKit.button("Pay more")
	more_button.pressed.connect(_change_wage.bind(1))
	keys.add_child(more_button)
	keys.add_child(UiKit.spring())
	go_button = UiKit.button("Let go...")
	go_button.pressed.connect(_ask_to_let_go)
	keys.add_child(go_button)


func _make_offer() -> void:
	offer_panel = UiKit.panel()
	var line: HBoxContainer = UiKit.row()
	offer_panel.add_child(line)
	offer_label = UiKit.paragraph("")
	offer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(offer_label)
	pay_button = UiKit.button("", "", "PrimaryButton")
	pay_button.pressed.connect(func() -> void: _do(_state.crew().answer_offer(_state, list.selected, true)))
	leave_button = UiKit.button("Say goodbye")
	leave_button.pressed.connect(func() -> void: _do(_state.crew().answer_offer(_state, list.selected, false)))
	for each: Button in [pay_button, leave_button]:
		each.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(each)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	_letter = 0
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
		var row: OsList.Row = OsList.Row.make(job, _cells(job, one), one == null)
		rows.append(row)
		key += "|%s|%s|%s" % [" ".join(row.cells), "" if one == null else _work_text(one), "" if one == null or one.offer == null else one.offer.company]
	if key == _key:
		return
	_key = key
	wage_label.text = "Nobody works here, except you. You get no wage." if _state.staff.is_empty() \
			else "The wages are %s a day." % UiKit.money(_state.wages_per_hour() * 24.0)
	list.show_rows(rows)
	_show_desk()


func open(topic: String) -> void:
	if _jobs().has(topic):
		_letter = 0
		list.select(topic)
		_show_desk()


func is_at(topic: String) -> bool:
	return topic.is_empty() or topic == list.selected


## The people who want an answer.
func badge() -> int:
	return 0 if _state == null else _state.staff.filter(func(one: Staff.Person) -> bool: return one.offer != null or one.warned > 0).size()


## The jobs of the company. The night shift comes with the hall.
func _jobs() -> Array[String]:
	return Staff.all_jobs() if _state.has_hall() else Staff.JOBS + Staff.SKILLED


## The name of the job at the start of a sentence.
static func job_title(job: String) -> String:
	return Staff.TITLES[job].left(1).to_upper() + Staff.TITLES[job].substr(1)


func _cells(job: String, one: Staff.Person) -> PackedStringArray:
	if one == null:
		return PackedStringArray([job_title(job), "Nobody", "", "", "", "%d letters" % _state.applicants(job).size()])
	return PackedStringArray([
		job_title(job), person_name(one.key), str(one.skill) if Staff.SKILLED.has(job) else "", _mood_word(one.mood),
		UiKit.money(one.wage), _state_word(one)])


static func _mood_word(mood: float) -> String:
	if mood < Crew.LOW_MOOD:
		return "Bad"
	if mood < 50.0:
		return "Low"
	return "Good" if mood < Crew.HAPPY_MOOD else "Very good"


## The name for the key of a person.
func person_name(key: String) -> String:
	return _text(key, "name", key)


func _text(key: String, field: String, other: String = "") -> String:
	return (texts.get(key, {}) as Dictionary).get(field, other)


## The person at this desk, or the one of the letter.
func _key_of(job: String) -> String:
	var one: Staff.Person = _state.person(job)
	if one != null:
		return one.key
	var keys: Array[String] = _state.applicants(job)
	return keys[_letter % keys.size()]


func _state_word(one: Staff.Person) -> String:
	if one.offer != null:
		return "Has an offer"
	if one.warned > 0:
		return "Wants to go"
	if one.job == Staff.SALES:
		return "On the phone"
	if Staff.SKILLED.has(one.job):
		return "At work"
	if one.machine_id != 0:
		return "Repairs a PC"
	return "At home" if one.job == Staff.NIGHT and RepairCrew.is_day(_state.hour) else "Ready"


func _show_desk() -> void:
	var job: String = list.selected
	if not Staff.TITLES.has(job):
		return
	var one: Staff.Person = _state.person(job)
	var key: String = _key_of(job)
	name_label.text = "%s, %s" % [person_name(key), Staff.TITLES[job]]
	letter_label.text = _text(key, "letter" if one == null else "desk")
	job_label.text = _job_text(job)
	var skill: int = Staff.first_skill(_state.rng.seed, job, key) if one == null else one.skill
	var lines: PackedStringArray = PackedStringArray()
	if Staff.SKILLED.has(job):
		lines.append("The skill is %d of %d." % [skill, Staff.MOST_SKILL])
	lines.append(Staff.TRAITS[Staff.TRAIT_OF[key]])
	if one != null:
		lines.append(_mood_text(one))
	skill_label.text = " ".join(lines)
	state_label.text = "The first day is today. You can let a person go, and then you pay %d more days." % Staff.NOTICE_DAYS \
			if one == null else _work_text(one)
	_show_offer(one)
	_show_help(job)
	hire_button.visible = one == null
	hire_button.text = "Hire for %s a day" % UiKit.money(Staff.fair_wage(job, key, skill))
	hire_button.disabled = not _state.hire_problem(job).is_empty()
	var count: int = _state.applicants(job).size()
	next_button.visible = one == null and count > 1
	next_button.text = "Next letter (%d of %d)" % [_letter % count + 1, count]
	for each: Button in [go_button, less_button, more_button]:
		each.visible = one != null
	if one != null:
		less_button.disabled = _next_wage(one, -1) < one.fair_wage() * StaffRules.LEAST_WAGE
		more_button.disabled = _next_wage(one, 1) > one.fair_wage() * StaffRules.MOST_WAGE


## The mood now, where it goes, and the reasons.
func _mood_text(one: Staff.Person) -> String:
	var text: String = "The mood is %d of 100" % roundi(one.mood)
	var goal: float = Crew.mood_goal(_state, one)
	text += "." if absf(goal - one.mood) < 1.0 else ", and it goes to %d." % roundi(goal)
	for reason: Array in Crew.reasons(_state, one):
		text += " %s (%+d)." % [(reason[0] as String).trim_suffix("."), roundi(reason[1])]
	if one.warned > 0:
		text += " With no better mood, this person leaves on %s." % GameState.date_of(one.warned + Crew.WARN_DAYS * 24)
	return text + " The usual wage is %s." % UiKit.money(one.fair_wage())


func _show_offer(one: Staff.Person) -> void:
	offer_panel.visible = one != null and one.offer != null
	if not offer_panel.visible:
		return
	offer_label.text = "%s offers %s a day. With no answer until %s, %s." % [
			one.offer.company, UiKit.money(one.offer.wage), GameState.date_of(one.offer.until),
			"this person stays anyway" if one.mood >= Crew.HAPPY_MOOD else "this person goes there"]
	pay_button.text = "Pay %s a day" % UiKit.money(one.offer.wage)


## The tasks that the person of this job can do for the player.
func _show_help(job: String) -> void:
	for task: String in Crew.TASKS:
		var problem: String = _state.crew().help_problem(_state, task)
		var is_shown: bool = Crew.TASKS[task] == job and _state.person(job) != null
		help_checks[task].visible = is_shown
		help_checks[task].set_pressed_no_signal(_state.crew().helped.has(task))
		help_checks[task].disabled = not problem.is_empty()
		help_labels[task].text = problem
		help_labels[task].visible = is_shown and not problem.is_empty()


func _job_text(job: String) -> String:
	if job == Staff.TECHNICIAN:
		var text: String = "A technician changes the dead part of a PC in %d hours, at day and at night. If you have no spare part of the same kind, the technician orders one with your money." % Staff.REPAIR_HOURS
		return text if not _state.has_hall() else text + " In the hall, no work starts after %d:00, because the last bus goes then. It starts again at %02d:00." % [
				RepairCrew.DAY_END, RepairCrew.DAY_START]
	if job == Staff.NIGHT:
		return "This technician works only in the hall, from %d:00 to %02d:00. A part that dies at 02:00 does not wait for the morning, and a missing part comes one day sooner. This saves more than the wage only while the customers need all servers of the hall." % [
				RepairCrew.DAY_END, RepairCrew.DAY_START]
	match job:
		Staff.RESEARCHER:
			return "A researcher brings points for the program Research each day: about %.1f for each point of the skill." % Crew.POINTS
		Staff.DATA:
			return "A data engineer cleans the text for your runs. It is %d percent better for each point of the skill." % roundi(Crew.DATA_SHARE * 100.0)
		Staff.SUPPORT:
			return "A support person answers the users. They come %d percent faster for each point of the skill, and the trust grows slowly. More than %d users for each point are too much work." % [
				roundi(Crew.SUPPORT_SHARE * 100.0), roundi(Crew.USERS_FOR_SKILL)]
		Staff.LAWYER:
			return "A lawyer reads the sources of your text. For each point of the skill, a case about them is %d percent less likely, and contracts pay %d percent more." % [
				roundi(Crew.LAWYER_RISK * 100.0), roundi(Crew.LAWYER_PAY * 100.0)]
		Staff.SECURITY:
			return "A security person reads the mails that nobody else should open. For each point of the skill, an attack is %d percent less likely, and contracts pay %d percent more, because the customers ask who guards their data." % [
				roundi(Crew.SECURITY_RISK * 100.0), roundi(Crew.SECURITY_PAY * 100.0)]
	return "A salesperson brings an offer of a contract each %d days. Without one, an offer comes each %d days." % [
		Staff.OFFER_DAYS, ContractBook.EVERY_DAYS]


func _work_text(one: Staff.Person) -> String:
	var days: int = (_state.hour - one.since) / 24 + 1
	var text: String = "Day %d in the company." % days
	if one.job == Staff.SALES or Staff.SKILLED.has(one.job):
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
	_do(_state.hire(list.selected, _key_of(list.selected)))


## The wage after one push. It is a number with no cents.
func _next_wage(one: Staff.Person, direction: int) -> float:
	return roundf(one.wage + float(direction) * maxf(one.fair_wage() * WAGE_STEP, 1.0))


func _change_wage(direction: int) -> void:
	var one: Staff.Person = _state.person(list.selected)
	if one != null:
		_do(_state.set_wage(one.job, _next_wage(one, direction)))


func _ask_to_let_go() -> void:
	var job: String = list.selected
	var one: Staff.Person = _state.person(job)
	if one == null:
		return
	ask(title, "Let %s go? You pay the wages of %d more days: %s." % [
			person_name(one.key), Staff.NOTICE_DAYS, UiKit.money(one.wage * Staff.NOTICE_DAYS)],
			["Let go", "Cancel"], func(index: int) -> void:
				if index == 0:
					_letter = 0
					_do(_state.let_go(job)))


func _do(problem: String) -> void:
	if problem.is_empty():
		changed.emit()
	_key = ""
	refresh()
	_show_desk()
