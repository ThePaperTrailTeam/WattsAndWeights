class_name MenuBoard
extends ClipboardView
## The menu of the game on the clipboard: the pause, the slots, a new game, the options, and the
## credits. It works in the garage and in front of the door. The pages call the commands of
## `GameFront` and show the reason of a command that does not work.
##
## The pages stand on each other. `go_back` answers a question with no, then it goes one page back,
## and then it closes the clipboard.

## The clipboard came up or went away.
signal opened_changed
## The player used a line that is no button, so the owner plays its click.
signal clicked

## Two fast presses must not select a thing on the next page. A page takes no press before this.
const QUIET_SECONDS: float = 0.25
const NO_WAY_BACK: String = "You cannot get it back."

var front: GameFront
var settings: GameSettings
var options: OptionPages
## The sections of the credits: `[{"title": "", "lines": [""]}]`.
var credits: Array = []
## The line to write a name on, or null.
var field: LineEdit

var _display: DisplayTrial
## The pages from the first one to the one that shows: each has its `id`, its values, and the
## number of the line that had the keyboard.
var _path: Array[Dictionary] = []
var _status: String = ""
var _is_bad: bool = false
## What the page of the pause says about the save, and if the save failed.
var _saved: Array = ["", false]
var _quiet: float = 0.0
## The frames until the page scrolls to its question, or to its first line.
var _to_end: int = 0
var _to_top: int = 0
var _asked: String = ""
## Why the game cannot quit.
var _problem: String = ""


func _init(new_front: GameFront, new_settings: GameSettings, display: DisplayTrial) -> void:
	super()
	front = new_front
	settings = new_settings
	_display = display
	options = OptionPages.new(page, settings, display)
	page.chosen.connect(_on_chosen)
	page.changed.connect(_on_changed)
	page.mark_chosen.connect(_on_mark)
	page.answered.connect(_on_answered)
	display.changed.connect(_on_display)


# ---------------------------------------------------------------- open and close

## The menu in the game. `problem` says why the game is not saved, or is empty.
func open_pause(problem: String) -> void:
	_start("pause")
	_show_save(problem)


## A page for the door: `load`, `new`, `options`, or `credits`.
func open_page(id: String) -> void:
	_start(id)


## A page with only a text, for something that the player must know at the door.
func open_text(title: String, text: String) -> void:
	_start("text", {"title": title, "text": text})


## The program must end, but the game is not saved.
func ask_quit(problem: String) -> void:
	if not is_open() or page_id() != "pause":
		_start("pause")
	# The question has the reason, so the page does not say it two times.
	_saved = ["", false]
	_say("")
	_again()
	_problem = problem
	_ask("quit", problem + " Quit without a save?", "Quit without a save", "Stay")


func close() -> void:
	if not is_open():
		return
	_path.clear()
	_drop_trial()
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	super()
	opened_changed.emit()


## One step back: the question, then the page, then the clipboard.
func go_back() -> void:
	if page.cancel_question():
		return
	_drop_trial()
	if _path.size() > 1:
		_path.pop_back()
		_say("")
		_quiet = QUIET_SECONDS
		_build()
	else:
		close()


## The name of the page that shows, or an empty text.
func page_id() -> String:
	return "" if _path.is_empty() else _path[-1]["id"]


## What the page says about the last command.
func status() -> String:
	return _status


func _start(id: String, values: Dictionary = {}) -> void:
	_drop_trial()
	_path.clear()
	_say("")
	var was_open: bool = is_open()
	options.forget_display()
	# The clipboard must show before a line of it can take the keyboard.
	open(_light)
	_go(id, values)
	if not was_open:
		opened_changed.emit()


## The light of the room on the paper, for the next time that the clipboard comes up.
func use_light(light: Color) -> void:
	_light = light


# ---------------------------------------------------------------- the frames and the keys

func advance(delta: float) -> void:
	super(delta)
	_quiet = maxf(_quiet - delta, 0.0)
	if not is_open():
		return
	if _asked == "trial" and page.is_asking():
		(page.get_child(-1) as PaperQuestion).text_label.text = options.question()
	if _to_end > 0:
		_to_end -= 1
		scroll.scroll_vertical = roundi(scroll.get_v_scroll_bar().max_value)
	if _to_top > 0:
		_to_top -= 1
		scroll.scroll_vertical = 0


## True while the page takes no press, because it came a moment ago.
func is_quiet() -> bool:
	return _quiet > 0.0


## The keys come here before a line of the page gets them.
func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed():
		return
	var is_press: bool = event is InputEventMouseButton or event.is_action("ui_accept")
	if not is_open():
		# The clipboard goes down. A click on it does nothing, and the keys are for the game.
		if event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	if is_press and is_quiet():
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and not event.is_action("ui_cancel"):
		if page_id() == "key" and not page.is_asking():
			if not event.is_echo():
				_use_key(event)
			get_viewport().set_input_as_handled()
		elif _scroll_with(event):
			get_viewport().set_input_as_handled()


## The keys of a page that is only a text move it. The page keys move each long page.
func _scroll_with(event: InputEvent) -> bool:
	var way: float = 0.0
	if event.is_action("ui_page_down"):
		way = scroll.size.y - STEP
	elif event.is_action("ui_page_up"):
		way = STEP - scroll.size.y
	elif _lines().size() == 1 and event.is_action("ui_down"):
		way = STEP
	elif _lines().size() == 1 and event.is_action("ui_up"):
		way = -STEP
	scroll.scroll_vertical += roundi(way)
	return way != 0.0


# ---------------------------------------------------------------- the pages

## Puts a page on top.
func _go(id: String, values: Dictionary = {}) -> void:
	_drop_trial()
	if not _path.is_empty():
		_path[-1]["line"] = _line_now()
	_say("")
	_path.append(values.merged({"id": id, "line": -1}))
	_quiet = QUIET_SECONDS
	_build()


## Shows the page on top again, with the keyboard on the same line.
func _again() -> void:
	_path[-1]["line"] = _line_now()
	_build()


func _build() -> void:
	var values: Dictionary = _path[-1]
	_asked = ""
	field = null
	_to_end = 0
	_to_top = 3 if values["line"] < 0 else 0
	page.clear()
	match values["id"]:
		"pause":
			page.title("Pause")
			for line: Array in [["continue", "Continue"], ["save", "Save"], ["load", "Load"],
					["options", "Options"], ["records", "Records"], ["door", "To the door"], ["quit", "Quit"]]:
				page.choice(line[0], line[1])
			page.space(14.0)
			if _status.is_empty():
				_say(_saved[0], _saved[1])
			_show_status()
		"load":
			_load_page()
		"slot":
			_slot_page(front.slots()[values["slot"] - 1])
		"name":
			_name_page(front.slots()[values["slot"] - 1])
		"new":
			_new_page()
		"new_in":
			_new_in_page(front.slots()[values["slot"] - 1], values)
		"key":
			page.title("New key")
			page.text("Press the new key for: %s." % KeyMap.ACTIONS[values["action"]])
			page.text("The key now: %s. Escape goes back." % KeyMap.label(values["action"]), true)
			_show_status()
			page.space(10.0)
			# Each key is the answer here, so only the pointer uses this line.
			page.line("back", "Back").focus_mode = Control.FOCUS_NONE
		"records":
			RecordsPage.build(page, front.records.dates)
		"credits":
			_credits_page()
		"text":
			_title(values["title"])
			page.text(values["text"])
			page.space(10.0)
			page.line("back", "Back")
		_:
			options.build(values["id"])
	_join_lines()
	_take_line(values["line"])


func _load_page() -> void:
	page.title("Load")
	for info: SaveSlots.Info in front.slots():
		_slot_line(info)
	page.space(8.0)
	page.line("back", "Back")


## A line for a slot in a list. An empty one does nothing.
func _slot_line(info: SaveSlots.Info) -> void:
	if info.is_empty:
		page.line("", "%d  Empty" % info.number).disabled = true
	else:
		page.line("slot_%d" % info.number, "%d  %s" % [info.number, info.name], slot_text(info))


func _slot_page(info: SaveSlots.Info) -> void:
	_title(info.name)
	page.text("Slot %d. %s" % [info.number, slot_text(info)], true)
	_show_status()
	page.space(8.0)
	var load_line: PaperChoice = page.choice("load_it", "Load")
	if not info.is_good:
		load_line.reason = "The game cannot use this save."
	page.choice("rename", "Rename")
	var delete_line: PaperChoice = page.choice("delete", "Delete")
	if info.number == front.current_slot() and not front.is_at_door():
		delete_line.reason = GameFront.IN_PLAY
	page.space(8.0)
	page.line("back", "Back")


func _name_page(info: SaveSlots.Info) -> void:
	page.title("Name")
	page.text("The name of the game in slot %d:" % info.number)
	_field(info.name, "Garage %d" % info.number)
	_show_status()
	page.space(8.0)
	page.choice("use_name", "Use this name")
	page.line("back", "Back")


## The first empty slot has its name line at once. With five full slots, the player selects one.
func _new_page() -> void:
	page.title("New game")
	page.text("All five slots are full. Select the game that goes away.")
	page.space(4.0)
	for info: SaveSlots.Info in front.slots():
		_slot_line(info)
	page.space(8.0)
	page.line("back", "Back")


func _new_in_page(info: SaveSlots.Info, values: Dictionary) -> void:
	page.title("New game")
	if info.is_empty:
		page.text("The new game goes into slot %d. Its name:" % info.number)
	else:
		page.text("The new game takes the place of %s in slot %d. Its name:" % [info.name, info.number])
	_field(values.get("name", ""), NewGamePage.name_of(NewGamePage.setup_of(values), info.number))
	page.space(4.0)
	NewGamePage.build(page, values)
	_show_status()
	page.space(8.0)
	page.choice("start", "Start")
	page.line("back", "Back")


func _credits_page() -> void:
	page.title("Credits")
	for section: Variant in credits:
		if not section is Dictionary:
			continue
		if section.get("title") is String:
			_wrap(page.head(section["title"]))
		if section.get("lines") is Array:
			for line: Variant in section["lines"]:
				if line is String:
					var label: Label = page.text(line)
					# A license and a name stay as they are.
					if not Language.has_own_words(line):
						label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		page.space(8.0)
	page.line("back", "Back")


## What a list says about a game, such as `6 January 2020, day 41. $442. 1 PC.`
func slot_text(info: SaveSlots.Info) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if info.is_good:
		parts.append("%s, day %s." % [info.date, UiKit.count(info.hour / 24 + 1)])
		parts.append("%s. %d %s." % [UiKit.cash(info.cash), info.pcs, "PC" if info.pcs == 1 else "PCs"])
		if info.saved_at > 0:
			var bias: int = Time.get_time_zone_from_system()["bias"]
			parts.append("Saved %s." % Time.get_datetime_string_from_unix_time(
					info.saved_at + bias * 60, true).left(16))
	if not info.reason.is_empty():
		parts.append(info.reason)
	if info.number == front.current_slot() and not front.is_at_door():
		parts.append("This game is in play.")
	return " ".join(parts)


# ---------------------------------------------------------------- the parts of a page

func _title(text: String) -> void:
	page.title(text).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _wrap(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _field(text: String, hint: String) -> void:
	field = page.field("name", text, hint)
	field.max_length = SaveSlots.NAME_LETTERS
	field.caret_column = text.length()


func _say(text: String, is_bad: bool = false) -> void:
	_status = text
	_is_bad = is_bad


func _show_status() -> void:
	if not _status.is_empty():
		var label: Label = page.text(_status, not _is_bad)
		if _is_bad:
			label.theme_type_variation = "BadLabel"


## The result of a save, on the page of the pause.
func _show_save(problem: String) -> void:
	_saved = ["The game is paused and saved.", false] if problem.is_empty() \
			else ["The game is paused, but it is not saved. " + problem, true]
	_say("")
	_again()


## Shows the reason of a command that did not work.
func _fail(problem: String) -> void:
	_say(problem, true)
	_again()


## The lines that can have the keyboard, from the top.
func _lines() -> Array[Control]:
	var found: Array[Control] = []
	for child: Node in page.get_children():
		for each: Node in ([child] if not child is PaperQuestion else [(child as PaperQuestion).no, (child as PaperQuestion).yes]):
			var line: Control = each as Control
			if line.focus_mode == Control.FOCUS_ALL and not (line is BaseButton and (line as BaseButton).disabled):
				found.append(line)
	return found


## Up and down stay on the page, also at its first and its last line. Without this, the keyboard
## can go to a thing of the game behind the clipboard.
func _join_lines() -> void:
	var lines: Array[Control] = _lines()
	for index: int in lines.size():
		if not lines[index].is_inside_tree():
			return
		var before: NodePath = lines[index - 1].get_path()
		var after: NodePath = lines[(index + 1) % lines.size()].get_path()
		var me: NodePath = lines[index].get_path()
		lines[index].focus_neighbor_top = before
		lines[index].focus_previous = before
		lines[index].focus_neighbor_bottom = after
		lines[index].focus_next = after
		lines[index].focus_neighbor_left = me
		lines[index].focus_neighbor_right = me


func _line_now() -> int:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return -1 if focused == null else _lines().find(focused)


## Gives the keyboard to a line, or with -1 to the first one below the marks.
func _take_line(number: int) -> void:
	var lines: Array[Control] = _lines()
	if lines.is_empty() or not is_inside_tree():
		return
	if number < 0:
		number = 1 if lines[0] is PaperMarks and lines.size() > 1 else 0
	var line: Control = lines[mini(number, lines.size() - 1)]
	line.grab_focus()
	if line == field:
		field.edit()


# ---------------------------------------------------------------- the questions

func _ask(id: String, text: String, yes: String, no: String) -> void:
	_path[-1]["line"] = _line_now()
	page.ask(id, text, yes, no)
	_asked = id
	_quiet = QUIET_SECONDS
	_join_lines()
	_to_top = 0
	_to_end = 4


func _on_answered(id: String, is_yes: bool) -> void:
	_asked = ""
	_quiet = QUIET_SECONDS
	_join_lines()
	_take_line(_path[-1]["line"])
	if id == "trial":
		if is_yes:
			_display.keep()
		else:
			_display.take_back()
		return
	if not is_yes:
		if id == "quit":
			_show_save(_problem)
		return
	match id:
		"quit":
			front.quit(true)
		"load":
			_load(true)
		"delete":
			_delete()
		"start":
			_new_game()
		"reset_keys":
			settings.reset_keys()
			_again()


## A new picture that waits goes away with its page.
func _drop_trial() -> void:
	if _display.is_waiting():
		_display.take_back()


## The trial started or ended. After the end, the page shows the picture of now.
func _on_display() -> void:
	if not is_open() or _path.is_empty():
		return
	if _display.is_waiting():
		return
	options.forget_display()
	if page_id() == "video":
		_path[-1]["line"] = -1
		_build()


# ---------------------------------------------------------------- what the player does

func _on_mark(id: String) -> void:
	clicked.emit()
	_drop_trial()
	options.forget_display()
	_path[-1]["id"] = id
	_path[-1]["line"] = 0
	_build()


func _on_changed(id: String, value: Variant) -> void:
	if id == "name":
		# Enter ends the writing, and goes to the button below the other lines. It starts no game and changes no name yet.
		var lines: Array[Control] = _lines()
		var next: int = lines.find(field) + 1
		while next < lines.size() - 1 and not (lines[next] is PaperChoice and (lines[next] as PaperChoice).tick < 0):
			next += 1
		_take_line(next)
		return
	_drop_trial()
	if not value is bool:
		clicked.emit()
	if page_id() == "new_in":
		_path[-1]["name"] = field.text
		_path[-1][id] = value
		_again()
		return
	if options.use(id, value):
		_again()


func _on_chosen(id: String) -> void:
	if not is_open():
		return
	_drop_trial()
	if id.begins_with("slot_"):
		var number: int = int(id.trim_prefix("slot_"))
		_go("slot" if page_id() == "load" else "new_in", {"slot": number})
		return
	if id.begins_with(OptionPages.KEY):
		_go("key", {"action": id.trim_prefix(OptionPages.KEY)})
		return
	match id:
		"continue":
			close()
		"back":
			go_back()
		"save":
			_show_save(front.save_now())
		"load", "records", "credits":
			_go(id)
		"options":
			_go("video")
		"door":
			var problem: String = front.to_door()
			if not problem.is_empty():
				_fail(problem)
		"quit":
			var problem: String = front.quit()
			if not problem.is_empty():
				ask_quit(problem)
		"load_it":
			_load(false)
		"rename":
			_go("name", {"slot": _slot()})
		"use_name":
			var problem: String = front.rename_slot(_slot(), field.text)
			if problem.is_empty():
				go_back()
			else:
				_fail(problem)
		"delete":
			var info: SaveSlots.Info = front.slots()[_slot() - 1]
			_ask("delete", "Delete %s in slot %d? %s" % [info.name, info.number, NO_WAY_BACK],
					"Delete it", "Keep it")
		"start":
			_path[-1]["name"] = field.text
			var info: SaveSlots.Info = front.slots()[_slot() - 1]
			if info.is_empty:
				_new_game()
			else:
				_ask("start", "Start a new game in the place of %s? The old game goes away. %s" % [
						info.name, NO_WAY_BACK], "Start the new game", "Keep the old one")
		"use_display":
			options.use_display()
			_ask("trial", options.question(), "Keep it", "Go back")
		"reset_keys":
			_ask("reset_keys", "Take back each key that you changed?", "Use the standard keys", "Keep my keys")
		"mods_folder":
			DirAccess.make_dir_recursive_absolute(DataFiles.FOLDER)
			OS.shell_open(ProjectSettings.globalize_path(DataFiles.FOLDER))


## The slot of the page.
func _slot() -> int:
	return _path[-1]["slot"]


## Starts the page for a new game: the name line for the first empty slot, or the list.
func open_new_game() -> void:
	var number: int = front.first_empty_slot()
	if number == 0:
		_start("new")
	else:
		_start("new_in", {"slot": number})


func _load(without_save: bool) -> void:
	if not without_save and not front.is_saved():
		var reason: String = front.save_now()
		if not reason.is_empty():
			_ask("load", "The game in play is not saved. %s Load this game and lose the progress?" % reason,
					"Load it", "Stay")
			return
	var problem: String = front.load_game(_slot(), without_save)
	if problem.is_empty():
		close()
	else:
		_fail(problem)


func _delete() -> void:
	var problem: String = front.delete_slot(_slot())
	if problem.is_empty():
		go_back()
	else:
		_fail(problem)


func _new_game() -> void:
	var name: String = _path[-1]["name"]
	var is_empty: bool = front.slots()[_slot() - 1].is_empty
	var setup: GameSetup = NewGamePage.setup_of(_path[-1])
	if name.strip_edges().is_empty() and setup.kind != GameSetup.CAMPAIGN:
		name = NewGamePage.name_of(setup, _slot())
	var problem: String = front.new_game(_slot(), name, setup) if is_empty \
			else front.replace_game(_slot(), name, setup)
	if problem.is_empty():
		close()
	else:
		_fail(problem)


## A new key for an action. A key that is not free shows its reason, and the page waits again.
func _use_key(event: InputEventKey) -> void:
	var problem: String = settings.choose_key(_path[-1]["action"], KeyMap.code_of(event))
	if problem.is_empty():
		clicked.emit()
		go_back()
	else:
		_fail(problem)
