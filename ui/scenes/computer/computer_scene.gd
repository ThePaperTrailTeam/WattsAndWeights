class_name ComputerScene
extends GameScene
## The work computer. It puts the programs on the desktop of Shutters 99, and joins them to
## the game: the paths, the power, and the save. The desktop fills the glass of the monitor in
## the 3D room. The room behind it shows the monitor and the desk.
##
## A topic is the id of a program, and then a topic of this program: `shop`, `shop/<type of
## part>`, `models`, `models/<id of a model>`, `chat/<id of a model>`,
## `mail`, `mail/<id of a mail>`, `news`, `store`, `jobs`, `goals`, `display`, or the id of a program
## that the player bought.

## The player opened a shop, or bought a thing.
signal shopping
## The player set a price, also if it is the same price.
signal price_chosen
## The player selected "Shut down..." in the Begin menu.
signal menu_wanted
## The player selected a speed on the task bar.
signal speed_chosen(index: int)

## The key of the windows in the memory of the save.
const MEMORY: String = "desktop"
## The windows on the screen at the same time, and the number with the second monitor.
const WINDOWS: int = 2
const MORE_WINDOWS: int = 3

var desktop: OsDesktop
## The numbers of the company on the task bar, and the list of what needs attention.
var bar: StatusBar
var alert_list: AlertList
var shop: ShopApp
var inventory: InventoryApp
var finances: FinancesApp
var models: ModelsApp
var chat: ChatApp
var mail: MailApp
var news: NewsApp
var store: StoreApp
var jobs: JobsApp
var goals: GoalsApp
var display: DisplayApp
## The programs of the store, by the id of the item.
var programs: Dictionary[String, ProgramApp] = {}
## The note on the black screen after a breaker trip, and its button.
var dark_note: PanelContainer
var garage_button: Button
## The pointer that the player sees now, or an empty text for the one of the system.
var cursor_id: String = ""

var _state: GameState
var _glass: OsDesktop.Picture
var _is_dark: bool = false


func _init() -> void:
	desktop = OsDesktop.new()
	desktop.changed.connect(func() -> void: view_changed.emit())
	desktop.app_opened.connect(_on_app_opened)
	desktop.shut_down_pressed.connect(func() -> void: menu_wanted.emit())
	desktop.add_tray("power", "The breaker is in the garage").pressed.connect(
			func() -> void: go_wanted.emit("garage"))
	add_child(desktop)
	bar = StatusBar.new()
	bar.speed_chosen.connect(func(index: int) -> void: speed_chosen.emit(index))
	bar.alerts_pressed.connect(func() -> void:
		alert_list.visible = not alert_list.visible
		_show_alerts())
	desktop.set_line(bar, StatusBar.HIGH)
	alert_list = AlertList.new()
	alert_list.go_wanted.connect(func(path: String) -> void:
		alert_list.visible = false
		go_wanted.emit(path))
	desktop.add_popup(alert_list)
	shop = ShopApp.new()
	shop.bought.connect(func() -> void: shopping.emit())
	_add_app(shop)
	inventory = InventoryApp.new()
	_add_app(inventory)
	finances = FinancesApp.new()
	_add_app(finances)
	models = ModelsApp.new()
	models.price_chosen.connect(func() -> void: price_chosen.emit())
	_add_app(models)
	chat = ChatApp.new()
	chat.answered.connect(func() -> void: memory_changed.emit())
	# The chat on the screen follows the model that the player selects.
	models.selected.connect(func(id: int) -> void:
		if desktop.is_shown("chat"):
			chat.show_model(id))
	mail = MailApp.new()
	_add_app(mail)
	# The first icons stand beside the windows, so the ones with a number are there.
	jobs = JobsApp.new()
	_add_app(jobs)
	_add_app(chat)
	news = NewsApp.new()
	_add_app(news)
	store = StoreApp.new()
	store.bought.connect(func() -> void: shopping.emit())
	store.preview_changed.connect(_on_preview_changed)
	_add_app(store)
	goals = GoalsApp.new()
	_add_app(goals)
	desktop.saver.ended.connect(_on_saver_ended)
	display = DisplayApp.new()
	display.look_chosen.connect(func() -> void:
		store.stop_preview()
		_show_looks())
	display.saver_wanted.connect(func() -> void: desktop.saver.show_now())
	_add_app(display)
	for item: StoreItem in ItemCatalog.standard().all():
		if item.kind in ["program", "joke"]:
			programs[item.id] = ProgramApp.new(item)
			_add_app(programs[item.id])
	_glass = OsDesktop.Picture.new()
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass.paint = _paint_glass
	add_child(_glass)
	_make_dark_note()
	resized.connect(_layout)
	_layout()


func bind(state: GameState) -> void:
	_state = state
	desktop.drop_questions()
	alert_list.visible = false
	bar.bind(state)
	for app: OsApp in desktop.apps.values():
		app.bind(state)
	var memory: Variant = state.text_memory.get("chat")
	chat.book.restore(
			(memory as Dictionary).duplicate(true) if memory is Dictionary else {})
	_show_looks()
	_use_items()
	var places: Variant = state.text_memory.get(MEMORY)
	desktop.restore(places as Dictionary if places is Dictionary else {})
	if not places is Dictionary:
		desktop.open_app("shop" if state.models.is_empty() else "models")


func enter() -> void:
	cursor_id = _look("cursor")
	OsCursor.use(cursor_id)


func leave() -> bool:
	if not is_dark() and desktop.is_asking():
		return false
	desktop.leave_screen()
	alert_list.visible = false
	cursor_id = ""
	OsCursor.release()
	return true


## The glass of the monitor, as the room shows it.
func glass_rect() -> Rect2:
	return GarageLayout.glass_rect(size)


## A click on the desk or on the wall is a step back from the monitor.
func _gui_input(event: InputEvent) -> void:
	var push: InputEventMouseButton = event as InputEventMouseButton
	if push != null and push.pressed and push.button_index == MOUSE_BUTTON_LEFT \
			and not glass_rect().has_point(push.position):
		accept_event()
		go_wanted.emit("garage")


func refresh() -> void:
	_show_looks()
	_use_items()
	if _is_dark == _state.breaker_on:
		_set_dark(not _state.breaker_on)
	if is_dark():
		return
	bar.refresh()
	_show_alerts()
	desktop.clock = "%02d:00" % (_state.hour % 24)
	desktop.refresh()


func open(topic: String) -> void:
	var fields: PackedStringArray = topic.split("/", true, 1)
	desktop.open_app(fields[0], fields[1] if fields.size() > 1 else "")


func is_at(topic: String) -> bool:
	if topic.is_empty():
		return true
	var fields: PackedStringArray = topic.split("/", true, 1)
	if is_dark() or fields[0] != desktop.front():
		return false
	return fields.size() == 1 or desktop.apps[fields[0]].is_at(fields[1])


func is_busy() -> bool:
	return not is_dark() and desktop.is_busy()


func is_dark() -> bool:
	return _is_dark


func shows_step(step: String) -> bool:
	# The note on the black screen says this.
	return step == "breaker"


func go_back() -> bool:
	if is_dark():
		return false
	if alert_list.visible and not desktop.is_asking():
		alert_list.visible = false
		return true
	return desktop.go_back()


func guide_place() -> Rect2:
	return Rect2(Vector2.ZERO, size)


func card_place() -> Rect2:
	return glass_rect()


func remember(memory: Dictionary) -> void:
	memory["chat"] = chat.book.to_dict()
	memory[MEMORY] = desktop.to_dict()


## Gives the programs the PC on the blueprint.
func join_workshop(workshop: WorkshopScene) -> void:
	shop.on_bench = workshop.on_bench
	shop.draft = workshop.draft_build
	shop.draft_name = workshop.draft_name
	inventory.on_bench = workshop.on_bench
	inventory.draft_name = workshop.draft_name


## Changes the colors of the computer. An unknown id gives the standard colors.
func set_scheme(scheme_id: String) -> void:
	var scheme: OsScheme = OsScheme.find(scheme_id)
	desktop.set_scheme(scheme)
	bar.scheme = scheme


## The look of a kind that the screen shows now: the one of the player, or the preview of the
## store. Only the screen knows the preview, so it never enters the state or a save.
func _look(kind: String) -> String:
	var item: StoreItem = _state.item_catalog.find(store.tried)
	return item.id if item != null and item.kind == kind else str(_state.active[kind])


func _on_preview_changed() -> void:
	_show_looks()
	if store.tried == desktop.saver.id:
		desktop.saver.show_now()


## The preview of a saver ends with the saver.
func _on_saver_ended() -> void:
	if store.tried == desktop.saver.id:
		store.stop_preview()


## Shows the wallpaper, the saver, the colors, and the pointer.
func _show_looks() -> void:
	var wallpaper: String = _look("wallpaper")
	if desktop.wallpaper.id != wallpaper:
		desktop.wallpaper.id = wallpaper
		# The names of the icons can need a field now.
		desktop.draw_again()
	desktop.saver.id = _look("saver")
	if desktop.scheme.id != OsScheme.find(_look("scheme")).id:
		set_scheme(_look("scheme"))
	if not cursor_id.is_empty() and cursor_id != _look("cursor"):
		cursor_id = _look("cursor")
		OsCursor.use(cursor_id)


## Each program that the player owns is on the computer, and the second monitor gives space.
func _use_items() -> void:
	for id: String in programs:
		desktop.set_installed(id, _state.items.has(id))
	var count: int = MORE_WINDOWS if _state.items.has("desk_monitor") else WINDOWS
	if desktop.max_open != count:
		desktop.max_open = count


func _show_alerts() -> void:
	var alerts: Array[Alerts.Alert] = Alerts.list(_state)
	bar.set_alerts(alerts.size(), alerts.any(
			func(alert: Alerts.Alert) -> bool: return alert.is_red))
	if alert_list.visible:
		alert_list.show_alerts(alerts)
		alert_list.position = Vector2(desktop.size.x - alert_list.size.x - 4.0,
				desktop.area().end.y - alert_list.size.y - 2.0)


## A push next to the list of the alerts closes it. Its key on the bar does this too.
func _input(event: InputEvent) -> void:
	var push: InputEventMouseButton = event as InputEventMouseButton
	if push == null or not push.pressed or not alert_list.is_visible_in_tree():
		return
	var at: Vector2 = make_input_local(event).position + global_position
	if not alert_list.get_global_rect().has_point(at) \
			and not bar.alert_button.get_global_rect().has_point(at):
		alert_list.visible = false


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_on_view_changed)


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_on_view_changed)
	OsCursor.release()


## The pointer has real pixels, so a new scale needs a new picture.
func _on_view_changed() -> void:
	if not cursor_id.is_empty():
		Shutters.measure(get_viewport())
		OsCursor.use(cursor_id)


func _add_app(app: OsApp) -> void:
	app.go_wanted.connect(func(path: String) -> void: go_wanted.emit(path))
	app.told.connect(func(text: String, is_important: bool) -> void: told.emit(text, is_important))
	desktop.add_app(app)


func _on_app_opened(app_id: String) -> void:
	if app_id in ["shop", "store"] and not is_dark():
		shopping.emit()


## Without power, the screen is black. The windows are the same when the power is back.
func _set_dark(is_off: bool) -> void:
	_is_dark = is_off
	_glass.queue_redraw()
	if is_off:
		desktop.leave_screen()
		alert_list.visible = false
	desktop.visible = not is_off
	dark_note.visible = is_off
	view_changed.emit()


# ---------------------------------------------------------------- the controls

## A paper note on the glass. It is not a window, because the computer is off.
func _make_dark_note() -> void:
	dark_note = PanelContainer.new()
	dark_note.visible = false
	dark_note.add_theme_stylebox_override("panel", Metal.sheet(Metal.MASKING, 20.0))
	var body: VBoxContainer = UiKit.column(Palette.S12)
	dark_note.add_child(body)
	var head: Label = UiKit.label("No power")
	head.add_theme_font_override("font", ArtFonts.hand())
	head.add_theme_font_size_override("font_size", 28)
	var text: Label = UiKit.paragraph(
			"The breaker tripped, and the computer uses the same circuit. Reset the breaker "
			+ "in the garage. Nothing that you bought is lost.")
	text.add_theme_font_override("font", ArtFonts.sans_medium())
	text.add_theme_font_size_override("font_size", 16)
	text.custom_minimum_size.x = 340.0
	for label: Label in [head, text]:
		label.add_theme_color_override("font_color", Metal.PEN)
		body.add_child(label)
	garage_button = UiKit.button("Go to the garage")
	Metal.style_key(garage_button, true)
	garage_button.pressed.connect(func() -> void: go_wanted.emit("garage"))
	body.add_child(garage_button)
	add_child(dark_note)
	dark_note.minimum_size_changed.connect(_place_dark_note)


func _place_dark_note() -> void:
	dark_note.reset_size()
	var screen: Rect2 = glass_rect()
	# The card of the event hangs above the note.
	dark_note.position = Vector2(screen.get_center().x - dark_note.size.x / 2.0,
			screen.end.y - dark_note.size.y - 48.0).round()


func _layout() -> void:
	var glass: Rect2 = glass_rect()
	for item: Control in [desktop, _glass]:
		item.position = glass.position
		item.size = glass.size.max(Vector2.ZERO)
	desktop.arrange()
	_place_dark_note()


## The glass is darker at its edge, and it reflects the light of the room a little. With no
## power, only the reflection shows.
func _paint_glass(ink: Ink) -> void:
	var room: Vector2 = _glass.size
	if _is_dark:
		ink.box(Rect2(Vector2.ZERO, room), Shutters.GLASS_OFF)
	for step: int in 5:
		ink.frame(Rect2(Vector2.ZERO, room).grow(-0.5 - float(step)),
				Color(0.0, 0.0, 0.0, 0.5 - 0.1 * float(step)), 1.0)
	ink.fill(PackedVector2Array([
		Vector2(room.x * 0.74, 0.0), Vector2(room.x * 0.92, 0.0),
		Vector2(room.x * 0.64, room.y), Vector2(room.x * 0.46, room.y),
	]), Color(1.0, 1.0, 1.0, 0.05 if _is_dark else 0.018))
