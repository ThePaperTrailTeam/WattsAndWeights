class_name OsDesktop
extends Control
## The screen of Shutters 99: the wallpaper, the icons, the windows, and the task bar. It
## knows the programs only as `OsApp`, and it knows nothing about the game.
##
## The desktop keeps the place that the player gave to a window. A small screen shows the
## window at the nearest place that fits, so a larger screen later shows the old place again.

## The open windows, their order, or their places changed.
signal changed
## A program came to the front from its icon, the Begin menu, or a path.
signal app_opened(app_id: String)
## The player selected "Shut down..." in the Begin menu.
signal shut_down_pressed

const TASK_BAR: float = 30.0
## An icon has a picture of 32 pixels and a name of one or two lines.
const ICON: Vector2 = Vector2(96.0, 76.0)
const NAME_Y: float = 42.0
const NAME_LINE: float = 15.0
## The part of a title bar that stays on the screen, at least.
const REACH: float = 90.0
const TASK_WIDTH: float = 182.0
const BEGIN: Rect2 = Rect2(4.0, 3.0, 76.0, 24.0)
const CLOCK_WIDTH: float = 50.0
const TRAY_ITEM: float = 22.0
## The program with the settings of the display. It is in the Begin menu, and has no icon.
const SETTINGS: String = "display"

## The windows that can be on the screen at the same time. One more window puts the one that
## the player did not use for the longest time on the task bar.
var max_open: int = 2:
	set(value):
		max_open = maxi(value, 1)
		_keep_limit()
		_show()
var scheme: OsScheme = OsScheme.standard()
## The text of the clock on the task bar.
var clock: String = "":
	set(value):
		if value != clock:
			clock = value
			_clock.queue_redraw()

var wallpaper: OsWallpaper
var saver: OsSaver
## The messages of the game above the task bar.
var notices: OsNotices
var apps: Dictionary[String, OsApp] = {}
var windows: Dictionary[String, OsWindow] = {}
## The icons on the desktop and the buttons on the task bar, by the id of the program.
var icons: Dictionary[String, OsButton] = {}
var tasks: Dictionary[String, OsButton] = {}
## The numbers on the icons, by the id of the program.
var badges: Dictionary[String, int] = {}
var begin_button: OsButton
## The small pictures beside the clock.
var tray: Array[OsButton] = []
var begin_menu: OsBeginMenu
## A second line of the task bar, above the first one, or null. `set_line` sets it.
var line: Control
var box: OsBox

var _layer: Control
var _bar: Control
var _line_high: float = 0.0
var _clock: Control
## The open programs from the back to the front, and in the order of the task bar.
var _order: Array[String] = []
var _task_order: Array[String] = []
## The open programs that are only on the task bar, and the ones that fill the screen.
var _small: Dictionary[String, bool] = {}
var _full: Dictionary[String, bool] = {}
## The places of the windows, also of closed ones, and the windows that the player moved.
var _wanted: Dictionary[String, Rect2] = {}
var _moved: Dictionary[String, bool] = {}
## The programs that are not on this computer now. They have no icon, and they do not open.
var _absent: Dictionary[String, bool] = {}
var _drag_id: String = ""
var _drag_kind: String = ""
var _drag_from: Vector2 = Vector2.ZERO
var _drag_rect: Rect2 = Rect2()
## The control that had the keyboard before the first question.
var _focus_before: Control
## The questions that wait: [head, text, buttons, answer].
var _questions: Array[Array] = []


## A part of the desktop that draws itself and has no action.
class Picture:
	extends Control
	var paint: Callable

	func _draw() -> void:
		paint.call(Ink.new(self))


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallpaper = OsWallpaper.new()
	add_child(wallpaper)
	_layer = Control.new()
	_layer.clip_contents = true
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	_bar = _picture(_draw_bar)
	_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bar)
	begin_button = OsButton.new(_draw_begin)
	begin_button.tooltip_text = "All programs"
	_bar.add_child(begin_button)
	_clock = _picture(_draw_clock)
	_bar.add_child(_clock)
	notices = OsNotices.new()
	add_child(notices)
	begin_menu = OsBeginMenu.new()
	begin_menu.app_chosen.connect(func(app_id: String) -> void:
		close_begin()
		start(app_id))
	begin_menu.shut_down_pressed.connect(func() -> void:
		close_begin()
		shut_down_pressed.emit())
	begin_menu.minimum_size_changed.connect(arrange)
	add_child(begin_menu)
	begin_button.pressed.connect(func() -> void:
		if begin_menu.visible:
			close_begin()
		else:
			open_begin())
	box = OsBox.new()
	box.answered.connect(_on_answered)
	add_child(box)
	saver = OsSaver.new()
	add_child(saver)
	theme = OsTheme.build(scheme)
	resized.connect(arrange)
	# A question that waits during a trip gets the keyboard back with the power.
	visibility_changed.connect(func() -> void:
		if is_asking() and is_visible_in_tree():
			box.take_focus.call_deferred())
	arrange()


# ---------------------------------------------------------------- the programs

## Adds a program with its icon and its window. The window is closed.
func add_app(app: OsApp) -> void:
	var id: String = app.app_id
	apps[id] = app
	app.changed.connect(_on_app_changed.bind(id))
	app.asked.connect(ask)
	var window: OsWindow = OsWindow.new()
	window.scheme = scheme
	window.visible = false
	window.hold(app)
	window.close_pressed.connect(close_app.bind(id))
	window.small_pressed.connect(minimize_app.bind(id))
	window.full_pressed.connect(toggle_full.bind(id))
	window.grabbed.connect(func(kind: String, at: Vector2) -> void: _start_drag(id, kind, at))
	window.pulled.connect(_pull)
	window.let_go.connect(end_drag)
	windows[id] = window
	_layer.add_child(window)
	if id != SETTINGS:
		var item: OsButton = OsButton.new(_draw_icon.bind(id))
		item.pressed.connect(start.bind(id))
		icons[id] = item
		add_child(item)
		move_child(item, _layer.get_index())
	var task: OsButton = OsButton.new(_draw_task.bind(id))
	task.pressed.connect(_on_task.bind(id))
	task.visible = false
	tasks[id] = task
	_bar.add_child(task)
	begin_menu.show_apps(_programs(), scheme)
	_on_app_changed(id)
	arrange()


## Shows or hides a program: its icon, its line in the Begin menu, and its window.
func set_installed(app_id: String, is_there: bool) -> void:
	if not apps.has(app_id) or is_there == has_program(app_id):
		return
	if is_there:
		_absent.erase(app_id)
	else:
		close_app(app_id)
		_absent[app_id] = true
	if icons.has(app_id):
		icons[app_id].visible = is_there
	begin_menu.show_apps(_programs(), scheme)
	arrange()


## True if the program is on this computer.
func has_program(app_id: String) -> bool:
	return apps.has(app_id) and not _absent.has(app_id)


func _programs() -> Dictionary[String, OsApp]:
	var there: Dictionary[String, OsApp] = {}
	for id: String in apps:
		if has_program(id):
			there[id] = apps[id]
	return there


## Adds a small picture of the game icons beside the clock. Connect its `pressed`.
func add_tray(picture: String, tip: String) -> OsButton:
	var item: OsButton = OsButton.new(func(ink: Ink, me: OsButton) -> void:
		if me.is_hovered() or me.has_focus(true):
			Shutters.paint(ink, Shutters.Shape.RAISED, Rect2(Vector2.ZERO, me.size), scheme,
					scheme.face_high)
		ink.icon(picture, Vector2(3.0, 2.0), 14.0, scheme.text))
	item.tooltip_text = tip
	tray.append(item)
	_bar.add_child(item)
	arrange()
	return item


## Gives the task bar a second line, as on an old PC with a high task bar. It is always there.
func set_line(content: Control, high: float) -> void:
	line = content
	_line_high = high
	_bar.add_child(line)
	arrange()


func bar_high() -> float:
	return TASK_BAR + _line_high


## Puts a panel above the windows and the task bar, but below a message box.
func add_popup(popup: Control) -> void:
	add_child(popup)
	move_child(popup, box.get_index())


## Opens a program, or brings it to the front, and shows the topic in it. With no topic, the
## program shows its first page.
func open_app(app_id: String, topic: String = "") -> void:
	if not has_program(app_id):
		return
	bring_to_front(app_id)
	apps[app_id].open(topic)
	apps[app_id].refresh()
	app_opened.emit(app_id)
	changed.emit()


## Opens a program from an icon or a menu. An open program stays at the page that it shows.
func start(app_id: String) -> void:
	if _order.has(app_id):
		bring_to_front(app_id)
		app_opened.emit(app_id)
	else:
		open_app(app_id)


## Puts the window of a program in front of the others. A closed one opens.
func bring_to_front(app_id: String) -> void:
	if not has_program(app_id) or front() == app_id:
		return
	var was_shown: bool = is_shown(app_id)
	if not _order.has(app_id):
		_task_order.append(app_id)
		if not _moved.has(app_id):
			_wanted[app_id] = _first_place(app_id)
	_order.erase(app_id)
	_order.append(app_id)
	_small.erase(app_id)
	_keep_limit()
	_show()
	if not was_shown:
		apps[app_id].refresh()


func close_app(app_id: String) -> void:
	if not _order.has(app_id):
		return
	_forget_drag(app_id)
	_order.erase(app_id)
	_task_order.erase(app_id)
	_small.erase(app_id)
	_show()


## Takes the window from the screen. Its button stays on the task bar.
func minimize_app(app_id: String) -> void:
	if not is_shown(app_id):
		return
	_forget_drag(app_id)
	_small[app_id] = true
	_show()


## Makes a window as large as the screen, or gives its old place back.
func toggle_full(app_id: String) -> void:
	if not is_shown(app_id):
		return
	_forget_drag(app_id)
	if _full.has(app_id):
		_full.erase(app_id)
	else:
		_full[app_id] = true
	bring_to_front(app_id)
	_show()


## The id of the front window, or an empty text.
func front() -> String:
	for index: int in range(_order.size() - 1, -1, -1):
		if not _small.has(_order[index]):
			return _order[index]
	return ""


## The open programs from the back to the front, also the ones that are only on the task bar.
func open_ids() -> Array[String]:
	return _order.duplicate()


## True if the window is open and not only on the task bar.
func is_shown(app_id: String) -> bool:
	return _order.has(app_id) and not _small.has(app_id)


func is_full(app_id: String) -> bool:
	return _full.has(app_id)


## Shows the state again in each window on the screen, and the numbers on the icons.
func refresh() -> void:
	for id: String in _order:
		if not _small.has(id):
			apps[id].refresh()
	for id: String in icons:
		_show_badge(id)


## A number can change while the window is closed, so the desktop asks each program.
func _show_badge(app_id: String) -> void:
	var count: int = apps[app_id].badge()
	if badges.get(app_id, 0) != count:
		badges[app_id] = count
		icons[app_id].queue_redraw()


## The player does not see the screen now: a different scene, or no power. The windows stay.
func leave_screen() -> void:
	end_drag()
	close_begin()
	for id: String in _order:
		if not _small.has(id):
			apps[id].leave_screen()


# ---------------------------------------------------------------- the questions and the menu

## Shows a message box. `on_answer` gets the index of the button, or -1 if the player closed
## the box. A second question waits for the answer of the first one.
func ask(head: String, text: String, buttons: PackedStringArray,
		on_answer: Callable = Callable()) -> void:
	_questions.append([head, text, buttons, on_answer])
	if _questions.size() == 1:
		end_drag()
		close_begin()
		_focus_before = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		box.ask(head, text, buttons)


func is_asking() -> bool:
	return not _questions.is_empty()


## Closes all questions with no answer, for a new game.
func drop_questions() -> void:
	_questions.clear()
	box.visible = false


func open_begin() -> void:
	begin_menu.next_tip()
	begin_menu.visible = true
	begin_button.queue_redraw()
	arrange()
	begin_menu.take_focus()


func close_begin() -> void:
	begin_menu.visible = false
	begin_button.queue_redraw()


func _on_answered(index: int) -> void:
	if _questions.is_empty():
		return
	var question: Array = _questions.pop_front()
	if not _questions.is_empty():
		box.ask(_questions[0][0], _questions[0][1], _questions[0][2])
	var on_answer: Callable = question[3]
	if on_answer.is_valid():
		on_answer.call(index)
	if not is_asking() and is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


## Closes the thing on top, for Esc: the message box, or the Begin menu. The windows stay, so
## that Esc is a short way out. False if there is nothing to close.
func go_back() -> bool:
	if is_asking():
		box.answer(-1)
		return true
	if begin_menu.visible:
		close_begin()
		return true
	return false


## True while the player drags a window, or while the front program or a question is busy.
func is_busy() -> bool:
	if is_asking():
		return true
	return is_dragging() or (not front().is_empty() and apps[front()].is_busy())


# ---------------------------------------------------------------- the places

## The part of the desktop above the task bar.
func area() -> Rect2:
	return Rect2(0.0, 0.0, maxf(size.x, 0.0), maxf(size.y - bar_high(), 0.0))


## The place of a window on the screen now.
func window_rect(app_id: String) -> Rect2:
	return Rect2(windows[app_id].position, windows[app_id].size)


## The low frame with the tray and the clock, from the corner of the task bar.
func tray_rect() -> Rect2:
	var wide: float = CLOCK_WIDTH + float(tray.size()) * TRAY_ITEM + (4.0 if tray.size() > 0 else 0.0)
	return Rect2(size.x - wide - 4.0, _line_high + 3.0, wide, 24.0)


## Moves a window as near to this place as possible. The title bar stays on the screen.
func move_window(app_id: String, to: Vector2) -> void:
	_give_place(app_id, Rect2(to, _wanted.get(app_id, _first_place(app_id)).size))


func resize_window(app_id: String, new_size: Vector2) -> void:
	_give_place(app_id, Rect2(window_rect(app_id).position, new_size))


func is_dragging() -> bool:
	return not _drag_id.is_empty()


## Lets a window go. It stays where it is.
func end_drag() -> void:
	if is_dragging():
		_drag_id = ""
		changed.emit()


## The nearest place that is fully on the screen. A window that nobody moved stands there.
func fit_inside(rect: Rect2) -> Rect2:
	var room: Rect2 = area()
	var new_size: Vector2 = rect.size.min(room.size)
	return Rect2(rect.position.clamp(Vector2.ZERO, room.size - new_size).round(), new_size.round())


## The nearest place at which the player can use a window that they moved.
func fit(rect: Rect2, smallest: Vector2) -> Rect2:
	var room: Rect2 = area()
	var low: Vector2 = smallest.min(room.size)
	var new_size: Vector2 = rect.size.clamp(low, room.size)
	# The three buttons are at the right side of the title bar, and its text at the left side.
	var at: Vector2 = rect.position.clamp(
			Vector2(REACH - new_size.x, 0.0),
			Vector2(maxf(room.size.x - REACH, REACH - new_size.x),
					maxf(room.size.y - OsWindow.EDGE - OsWindow.BAR, 0.0)))
	return Rect2(at.round(), new_size.round())


func _give_place(app_id: String, rect: Rect2) -> void:
	if not apps.has(app_id):
		return
	_full.erase(app_id)
	_moved[app_id] = true
	_wanted[app_id] = fit(rect, apps[app_id].smallest)
	_place_window(app_id)


## Each new window stands a little lower and more to the right than the last one.
func _first_place(app_id: String) -> Rect2:
	var beside: Rect2 = _place_beside(apps[app_id].neighbor, apps[app_id].first_size)
	if beside.has_area():
		return beside
	var step: float = 26.0 * float(maxi(_task_order.size() - 1, 0) % 5)
	return Rect2(Vector2(ICON.x + 18.0 + step, 8.0 + step), apps[app_id].first_size)


## The place at the right or at the left side of a window on the screen, or an empty one. With
## too little space on both sides, the window stands at the edge where it hides less.
func _place_beside(neighbor: String, wide: Vector2) -> Rect2:
	if not is_shown(neighbor):
		return Rect2()
	var other: Rect2 = window_rect(neighbor)
	var last: float = maxf(area().end.x - wide.x, 0.0)
	var right: float = other.end.x + 6.0
	var left: float = other.position.x - 6.0 - wide.x
	var x: float = right
	if right > last:
		x = left if left >= 0.0 else (last if right - last <= -left else 0.0)
	return Rect2(Vector2(x, other.position.y), wide)


func _place_window(app_id: String) -> void:
	var window: OsWindow = windows[app_id]
	var rect: Rect2 = area()
	if not _full.has(app_id):
		rect = _wanted.get(app_id, Rect2())
		rect = fit(rect, apps[app_id].smallest) if _moved.has(app_id) else fit_inside(rect)
	window.is_full = _full.has(app_id)
	window.position = rect.position
	window.size = rect.size


func _start_drag(app_id: String, kind: String, at: Vector2) -> void:
	bring_to_front(app_id)
	if _full.has(app_id):
		return
	_drag_id = app_id
	_drag_kind = kind
	_drag_from = at
	_drag_rect = window_rect(app_id)


func _pull(at: Vector2) -> void:
	if not is_dragging():
		return
	var way: Vector2 = at - _drag_from
	if _drag_kind == "move":
		_give_place(_drag_id, Rect2(_drag_rect.position + way, _drag_rect.size))
	else:
		# The corner follows the pointer, but not out of the screen.
		var room: Vector2 = area().size - _drag_rect.position
		_give_place(_drag_id, Rect2(_drag_rect.position, (_drag_rect.size + way).min(room)))


func _forget_drag(app_id: String) -> void:
	if _drag_id == app_id:
		end_drag()


# ---------------------------------------------------------------- the save

## The open windows, their order, and all places, in values that JSON has.
func to_dict() -> Dictionary:
	var places: Dictionary = {}
	for id: String in _wanted:
		var rect: Rect2 = _wanted[id]
		places[id] = [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
	return {
		"open": _order.duplicate(), "tasks": _task_order.duplicate(), "small": _small.keys(),
		"full": _full.keys(), "places": places, "moved": _moved.keys(),
	}


## Opens the windows of `to_dict` again. It ignores a program that does not exist and a value
## of a wrong type.
func restore(d: Dictionary) -> void:
	end_drag()
	_order = _known(d.get("open"))
	_task_order = _known(d.get("tasks"))
	for id: String in _order:
		if not _task_order.has(id):
			_task_order.append(id)
	_task_order = _task_order.filter(func(id: String) -> bool: return _order.has(id))
	_small.clear()
	for id: String in _known(d.get("small")):
		if _order.has(id):
			_small[id] = true
	_full.clear()
	for id: String in _known(d.get("full")):
		_full[id] = true
	_moved.clear()
	for id: String in _known(d.get("moved")):
		_moved[id] = true
	_wanted.clear()
	var places: Variant = d.get("places")
	if places is Dictionary:
		for id: String in apps:
			var rect: Rect2 = _rect_from((places as Dictionary).get(id))
			if rect.has_area():
				_wanted[id] = rect
	for id: String in _order:
		if not _wanted.has(id):
			_wanted[id] = _first_place(id)
	_keep_limit()
	_show()
	refresh()


func _known(value: Variant) -> Array[String]:
	var ids: Array[String] = []
	if value is Array:
		for id: Variant in value:
			if id is String and has_program(id) and not ids.has(id):
				ids.append(id)
	return ids


func _rect_from(value: Variant) -> Rect2:
	if not value is Array or (value as Array).size() != 4:
		return Rect2()
	for number: Variant in value:
		if not (number is float or number is int) or not is_finite(number):
			return Rect2()
	return Rect2(value[0], value[1], value[2], value[3])


# ---------------------------------------------------------------- the look

func set_scheme(new_scheme: OsScheme) -> void:
	scheme = new_scheme
	wallpaper.scheme = scheme
	for window: OsWindow in windows.values():
		window.scheme = scheme
	begin_menu.show_apps(_programs(), scheme)
	notices.scheme = scheme
	box.scheme = scheme
	saver.scheme = scheme
	theme = OsTheme.build(scheme)
	TextSize.fill(theme)
	draw_again()


## Draws each control again, after a change of the scheme or of the size of a pixel.
func draw_again() -> void:
	propagate_call("queue_redraw")


func _enter_tree() -> void:
	Shutters.measure(get_viewport())
	get_viewport().size_changed.connect(_on_view_changed)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_on_view_changed)
	get_viewport().gui_focus_changed.disconnect(_on_focus_changed)


func _on_view_changed() -> void:
	Shutters.measure(get_viewport())
	draw_again()


## A window with the keyboard is the front window.
func _on_focus_changed(control: Control) -> void:
	for id: String in _order:
		if windows[id].is_ancestor_of(control):
			bring_to_front(id)
			return


## A push on any part of a window brings it to the front. The control below the pointer also
## gets the push.
func _input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or not button.pressed or not is_visible_in_tree():
		return
	var below: Control = get_viewport().gui_get_hovered_control()
	if below == null:
		return
	if begin_menu.visible and below != begin_button and not begin_menu.is_ancestor_of(below):
		close_begin()
	for id: String in _order:
		if windows[id] == below or windows[id].is_ancestor_of(below):
			bring_to_front(id)
			return


## Gives a key to the front program, if no control used it. True if the program used it.
func use_key(event: InputEventKey) -> bool:
	return not front().is_empty() and not is_asking() and event.pressed and not event.echo \
			and apps[front()].use_key(event)


func _shortcut_input(event: InputEvent) -> void:
	if event is InputEventKey and is_visible_in_tree() and use_key(event as InputEventKey):
		get_viewport().set_input_as_handled()


## The window that has the fewest uses goes to the task bar.
func _keep_limit() -> void:
	var shown: Array[String] = _order.filter(
			func(id: String) -> bool: return not _small.has(id))
	while shown.size() > max_open:
		_forget_drag(shown[0])
		_small[shown.pop_front()] = true


func _show() -> void:
	var on_top: String = front()
	for id: String in windows:
		var window: OsWindow = windows[id]
		var was_visible: bool = window.visible
		window.visible = is_shown(id)
		if was_visible and not window.visible:
			apps[id].leave_screen()
		window.is_front = id == on_top
		if window.visible:
			_place_window(id)
	for id: String in _order:
		_layer.move_child(windows[id], -1)
	_arrange_tasks()
	changed.emit()


func _on_app_changed(app_id: String) -> void:
	var app: OsApp = apps[app_id]
	windows[app_id].title = app.title
	windows[app_id].icon = _icon_of(app)
	tasks[app_id].tooltip_text = app.title
	tasks[app_id].queue_redraw()
	if icons.has(app_id):
		icons[app_id].tooltip_text = "Open: %s" % app.title
		icons[app_id].queue_redraw()
		_show_badge(app_id)


## A push on the button of the front window puts the window on the task bar.
func _on_task(app_id: String) -> void:
	if front() == app_id:
		minimize_app(app_id)
	else:
		bring_to_front(app_id)
		app_opened.emit(app_id)


## Puts all things at their places. Call it after a change of the size. The engine sends no
## signal for a change that comes before the desktop is in the tree.
func arrange() -> void:
	var room: Rect2 = area()
	_put(wallpaper, room)
	_put(_layer, room)
	_put(_bar, Rect2(0.0, room.end.y, size.x, bar_high()))
	if line != null:
		_put(line, Rect2(0.0, 1.0, size.x, _line_high))
	_put(begin_button, Rect2(BEGIN.position + Vector2(0.0, _line_high), BEGIN.size))
	_put(_clock, tray_rect())
	for index: int in tray.size():
		_put(tray[index], Rect2(tray_rect().position + Vector2(4.0 + float(index) * TRAY_ITEM, 3.0),
				Vector2(20.0, 18.0)))
	var each: int = maxi(floori((room.size.y - 8.0) / (ICON.y + 4.0)), 1)
	var index: int = 0
	for id: String in icons:
		if not has_program(id):
			continue
		_put(icons[id], Rect2(Vector2(10.0 + float(index / each) * (ICON.x + 4.0),
				8.0 + float(index % each) * (ICON.y + 4.0)), ICON))
		index += 1
	for id: String in _order:
		_place_window(id)
	_arrange_tasks()
	var menu: Vector2 = begin_menu.get_combined_minimum_size()
	_put(begin_menu, Rect2(Vector2(BEGIN.position.x, room.end.y - menu.y + 2.0), menu))
	_put(notices, room)
	notices.arrange()
	_put(box, Rect2(Vector2.ZERO, size))
	_put(saver, Rect2(Vector2.ZERO, size))


func _arrange_tasks() -> void:
	var left: float = BEGIN.end.x + 8.0
	var room: float = tray_rect().position.x - 4.0 - left
	var wide: float = minf(TASK_WIDTH, floorf(room / maxf(float(_task_order.size()), 1.0)) - 4.0)
	for id: String in tasks:
		var place: int = _task_order.find(id)
		tasks[id].visible = place >= 0
		_put(tasks[id], Rect2(left + float(maxi(place, 0)) * (wide + 4.0), _line_high + 3.0, maxf(wide, 0.0), 24.0))
		tasks[id].queue_redraw()


func _put(item: Control, rect: Rect2) -> void:
	item.position = rect.position
	item.size = rect.size


func _picture(paint: Callable) -> Picture:
	var made: Picture = Picture.new()
	made.paint = paint
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.resized.connect(made.queue_redraw)
	return made


## The name of an icon in one or two lines. A longer name ends with three dots.
static func name_lines(name: String) -> PackedStringArray:
	if name_width(name) <= ICON.x:
		return PackedStringArray([name])
	var words: PackedStringArray = Language.of(name).split(" ", false)
	var first: String = words[0]
	var count: int = 1
	while count < words.size() - 1 and name_width(first + " " + words[count]) <= ICON.x:
		first += " " + words[count]
		count += 1
	var font: Font = ArtFonts.sans_medium()
	var rest: String = " ".join(words.slice(count))
	if rest.is_empty():
		return PackedStringArray([OsWindow.short(font, first, 13, ICON.x - 6.0)])
	return PackedStringArray([OsWindow.short(font, first, 13, ICON.x - 6.0),
		OsWindow.short(font, rest, 13, ICON.x - 6.0)])


## The width of the field behind one line of a name.
static func name_width(line: String) -> float:
	return Ink.width_of(ArtFonts.sans_medium(), line, 13) + 6.0


static func _icon_of(app: OsApp) -> String:
	return app.app_id if app.icon.is_empty() else app.icon


func _draw_bar(ink: Ink) -> void:
	Shutters.raised(ink, Rect2(Vector2.ZERO, _bar.size), scheme)
	if line != null:
		# A groove between the two lines.
		ink.box(Rect2(4.0, _line_high, _bar.size.x - 8.0, 1.0), scheme.shadow)
		ink.box(Rect2(4.0, _line_high + 1.0, _bar.size.x - 8.0, 1.0), scheme.light)


func _draw_clock(ink: Ink) -> void:
	Shutters.paint(ink, Shutters.Shape.GROOVE, Rect2(Vector2.ZERO, _clock.size), scheme, scheme.face)
	ink.text_center(ArtFonts.sans_medium(), Vector2(_clock.size.x - CLOCK_WIDTH / 2.0, 17.0), clock,
			13, scheme.text)


func _draw_begin(ink: Ink, me: OsButton) -> void:
	var is_down: bool = me.is_down()
	is_down = is_down or begin_menu.visible
	Shutters.button(ink, Rect2(Vector2.ZERO, me.size), is_down, me.is_hovered(), scheme)
	var move: Vector2 = Vector2.ONE if is_down else Vector2.ZERO
	Shutters.mark(ink, Vector2(8.0, 4.0) + move, 15.0)
	ink.text(ArtFonts.sans_bold(), Vector2(27.0, 17.0) + move, "Begin", 14, scheme.text)
	if me.has_focus(true):
		Shutters.dots(ink, Rect2(Vector2.ZERO, me.size).grow(-4.0), scheme.text)


func _draw_task(ink: Ink, me: OsButton, id: String) -> void:
	var is_down: bool = front() == id or me.is_down()
	Shutters.button(ink, Rect2(Vector2.ZERO, me.size), is_down, me.is_hovered(), scheme)
	var move: Vector2 = Vector2.ONE if is_down else Vector2.ZERO
	var app: OsApp = apps[id]
	OsIcons.draw(ink, _icon_of(app), Rect2(Vector2(6.0, 4.0) + move, Vector2(16.0, 16.0)),
			scheme)
	var font: Font = ArtFonts.sans_bold() if front() == id else ArtFonts.sans_medium()
	ink.text(font, Vector2(27.0, 17.0) + move, OsWindow.short(font, app.title, 13, me.size.x - 34.0),
			13, scheme.text)
	if me.has_focus(true):
		Shutters.dots(ink, Rect2(Vector2.ZERO, me.size).grow(-4.0), scheme.text)


func _draw_icon(ink: Ink, me: OsButton, id: String) -> void:
	var app: OsApp = apps[id]
	var middle: float = me.size.x / 2.0
	OsIcons.draw(ink, _icon_of(app), Rect2(middle - 16.0, 6.0, 32.0, 32.0), scheme)
	var name: String = app.title if app.short_name.is_empty() else app.short_name
	var lines: PackedStringArray = name_lines(name)
	var wide: float = 0.0
	for line: String in lines:
		wide = maxf(wide, name_width(line))
	var ground: Rect2 = Rect2(middle - wide / 2.0, NAME_Y, wide, float(lines.size()) * NAME_LINE + 3.0)
	var is_marked: bool = me.is_hovered() or me.has_focus(true)
	ink.box(ground, scheme.select if is_marked else wallpaper.label_ground())
	if me.has_focus(true):
		Shutters.dots(ink, ground, scheme.select_text)
	for index: int in lines.size():
		ink.text_center(ArtFonts.sans_medium(),
				Vector2(middle, NAME_Y + 13.0 + float(index) * NAME_LINE), lines[index], 13,
				scheme.select_text if is_marked else scheme.wall_text)
	var count: int = badges.get(id, 0)
	if count > 0:
		ink.disc(Vector2(middle + 17.0, 9.0), 9.0, Tone.NIGHT_0)
		ink.disc(Vector2(middle + 17.0, 9.0), 7.5, Tone.SPOT)
		ink.text_center(ArtFonts.sans_bold(), Vector2(middle + 17.0, 13.0), str(mini(count, 99)), 11,
				Tone.NIGHT_0)
