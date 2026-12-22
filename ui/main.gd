class_name Main
extends Control
## Joins the state, the clock, the texts, and the screens. It is the only place that moves
## the simulation. The screens read the state and send commands to it.

const BAR_HEIGHT: float = 56.0
const PARTS_FOLDER: String = "res://data/parts"
const TEXT_FILE: String = "res://data/text/events.json"
const CHAT_FILE: String = "res://data/text/chat.json"
const ROOM_SCENE: String = "res://ui/room/room_view.tscn"
const TOAST_SCRIPT: String = "res://ui/hud/event_toast.gd"
## The index of 1x in `SimClock.SPEEDS`.
const NORMAL_SPEED: int = 2
## The real seconds between two saves.
const SAVE_SECONDS: float = 30.0
## A player saw an event card that is older than this.
const CARD_SEEN_SECONDS: float = 1.5
## The seconds in which a panel at the side moves in.
const SIDE_TIME: float = 0.25
## An event of these types returns a higher speed to 1x.
const IMPORTANT: Array[String] = [
	"breaker_tripped", "supply_overload", "training_done", "first_dollar", "cash_negative",
]

## The folder of the saves. A test sets its own folder before `start`.
@export var save_folder: String = "user://saves"

## Set these before `start` to replace the files of the game.
var catalog: Catalog
var deck: TextDeck

var state: GameState
var clock: SimClock = SimClock.new()
var store: SaveStore
## The name of the open screen: `room`, `workbench`, or `models`.
var view: String = ""

var top_bar: TopBar
## The garage. Null if its scene is absent.
var room: Control
## The cards of the events. Null if the script is absent.
var toast: Control
var workbench: Workbench
var models: ModelPanel
var shop: ShopPanel
var machine_panel: MachinePanel
var guide: GuideLine
var menu: GameMenu
## The open panel on the right third: `shop`, `machine`, or an empty text.
var side: String = ""

## The texts have their own random numbers, so a text never changes the simulation.
var _text_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _place: Control
var _is_changed: bool = false
var _save_wait: float = 0.0
## An important event asks for a save at the end of the frame.
var _wants_save: bool = false
## True after a save that failed, until a save is good again.
var _save_failed: bool = false
## True after the player reset the breaker, until the time runs again.
var _is_back: bool = false
## What `GuideLine` remembers. It is in the save.
var _guide_memory: Dictionary = {}
## The part of the side panel that shows, from 0 to 1.
var _side_share: float = 0.0:
	set(value):
		_side_share = value
		_place_side()
var _side_tween: Tween
## The panel that shows or moves out.
var _side_panel: Control


func _ready() -> void:
	get_tree().root.theme = ThemeBuilder.build()
	if state == null:
		start()


## Loads the data, makes the screens, and starts a game.
func start() -> void:
	if catalog == null:
		catalog = Catalog.load_dir(PARTS_FOLDER)
	if deck == null:
		deck = TextDeck.from_text(FileAccess.get_file_as_string(TEXT_FILE))
	for problem: String in catalog.errors + deck.errors:
		push_warning(problem)
	store = SaveStore.new(save_folder)
	_text_rng.randomize()
	_make_screens()
	var saved: GameState = store.load_latest(catalog)
	play(GameState.create(catalog, randi()) if saved == null else saved)
	if not store.notice.is_empty():
		tell(store.notice, true)


## Shows a game, a new one or one from a save.
func play(new_state: GameState) -> void:
	if state != null:
		state.changed.disconnect(_on_changed)
		state.happened.disconnect(_on_happened)
	state = new_state
	deck.restore(state.text_memory)
	state.changed.connect(_on_changed)
	state.happened.connect(_on_happened)
	top_bar.bind(state)
	workbench.bind(state)
	models.bind(state)
	models.chat.book.restore(_memory_of("chat"))
	_guide_memory = _memory_of("guide")
	shop.bind(state)
	machine_panel.bind(state)
	close_side()
	if room != null:
		room.call("bind", state)
	show_view("workbench" if room == null else "room")
	_sync_clock()


## Moves the game by one frame of real time. `_process` calls it.
func advance(delta: float) -> void:
	var speed: int = clock.index
	for hour: int in (0 if menu.visible else clock.advance(delta)):
		state.step_hour()
		if clock.index != speed:
			break
	# At 100x the state changes 240 times each second, but a screen draws one time each frame.
	if _is_changed:
		_is_changed = false
		_refresh()
	_save_wait += minf(delta, 1.0)
	if _wants_save or _save_wait >= SAVE_SECONDS:
		save_now()


## Saves the game. An empty text on success, or the reason. The player sees a reason one time.
func save_now() -> String:
	_wants_save = false
	_save_wait = 0.0
	_remember_texts()
	var problem: String = store.save(state)
	if not problem.is_empty() and not _save_failed:
		tell(problem + "\nThe game continues, and it tries again.", true)
	_save_failed = not problem.is_empty()
	return problem


func show_view(name: String) -> void:
	if name != view:
		_clear_old_cards()
		# The finished PC stands in the garage now, so the workbench is free.
		workbench.start_new_build()
	if name == "workbench":
		_slow_down()
	view = "workbench" if name == "room" and room == null else name
	if room != null:
		room.visible = view == "room"
	workbench.visible = view == "workbench"
	if side == "machine" and view != "room":
		close_side()
	workbench.refresh()
	models.visible = view == "models"
	models.refresh()
	_show_place()


## The shop opens over the right third of the room and of the workbench.
func open_shop(type: String = "") -> void:
	_slow_down()
	shop.show_type(type)
	_open_side("shop")


## The panel of a machine opens in the place of the shop.
func open_machine(machine_id: int) -> void:
	if state.find_machine(machine_id) == null:
		return
	if room != null:
		room.set("selected_machine_id", machine_id)
	machine_panel.show_machine(machine_id)
	_open_side("machine")


func close_side() -> void:
	side = ""
	if room != null:
		room.set("selected_machine_id", 0)
	_move_side(0.0)


## A short text in the cards of the events.
func tell(text: String, is_important: bool = false) -> void:
	if toast != null:
		toast.call("show_event", text, is_important)


## At 100x, ten days go by in each second. A person who builds or buys needs more time.
func _slow_down() -> void:
	if clock.index > NORMAL_SPEED:
		set_speed(NORMAL_SPEED)


## A player who opens a different screen saw the cards that are there for some time.
func _clear_old_cards() -> void:
	var cards: EventToast = toast as EventToast
	if cards == null:
		return
	for index: int in range(cards.card_count() - 1, -1, -1):
		if cards.card(index).age > CARD_SEEN_SECONDS:
			cards.dismiss(cards.card(index))


func set_speed(index: int) -> void:
	clock.select(index)
	_sync_clock()


## Does the action of a key. False if the game does not use the key now.
func handle_key(event: InputEventKey, is_writing: bool) -> bool:
	if is_writing or not event.pressed or event.echo:
		return false
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return false
	if event.is_action("speed_pause"):
		clock.toggle_pause()
		_sync_clock()
		return true
	if event.is_action("speed_up"):
		set_speed(clock.index + 1)
		return true
	if event.is_action("speed_down"):
		# Minus from a pause does nothing, and minus never pauses.
		if clock.index > 1:
			set_speed(clock.index - 1)
		return true
	for index: int in range(1, SimClock.SPEEDS.size()):
		if event.is_action("speed_%d" % index):
			set_speed(index)
			return true
	return false


## Esc closes the thing on top. If nothing is open, it opens the menu.
func press_escape() -> void:
	if menu.visible:
		if menu.ask.is_asking():
			menu.ask.close()
		else:
			menu.close()
	elif not go_back():
		open_menu()


func open_menu() -> void:
	menu.open(save_now())


## True if Esc closed something.
func go_back() -> bool:
	if side == "machine" and machine_panel.ask.is_asking():
		machine_panel.ask.close()
		return true
	if side == "shop" and not shop.details_id.is_empty():
		shop.close_details()
		return true
	if side.is_empty():
		return false
	close_side()
	return true


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	# The window closes. The engine stops the game after this.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state != null:
		save_now()


## The keys come here before a button gets them, because Space also pushes a button.
func _input(event: InputEvent) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	var field: LineEdit = focused as LineEdit
	if event is InputEventKey:
		var is_writing: bool = field != null and field.is_editing()
		if event.is_action_pressed("ui_cancel") and not is_writing:
			press_escape()
			get_viewport().set_input_as_handled()
		elif not menu.visible and handle_key(event, is_writing):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and field != null:
		# A click next to a text field ends the writing.
		if not field.get_global_rect().has_point(make_input_local(event).position):
			field.release_focus()


func _make_screens() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop: PanelContainer = UiKit.panel("Backdrop")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_place = Control.new()
	_place.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place.offset_top = BAR_HEIGHT
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_place)
	_make_room()
	_make_workbench()
	_make_models()
	_make_shop()
	_make_machine_panel()
	_make_guide()
	_make_toast()
	top_bar = TopBar.new()
	top_bar.clock = clock
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = BAR_HEIGHT
	top_bar.view_chosen.connect(show_view)
	top_bar.speed_chosen.connect(set_speed)
	top_bar.shop_pressed.connect(
			func() -> void: close_side() if side == "shop" else open_shop(shop.type))
	add_child(top_bar)
	top_bar.menu_pressed.connect(open_menu)
	_make_menu()


func _make_room() -> void:
	if not ResourceLoader.exists(ROOM_SCENE):
		return
	room = (load(ROOM_SCENE) as PackedScene).instantiate() as Control
	_fill(room)
	room.connect("bench_selected", show_view.bind("workbench"))
	room.connect("breaker_selected", _on_breaker_selected)
	room.connect("machine_selected", open_machine)


func _make_workbench() -> void:
	workbench = Workbench.new()
	workbench.finished.connect(_on_finished)
	workbench.shop_wanted.connect(open_shop)
	workbench.room_wanted.connect(show_view.bind("room"))
	workbench.build_changed.connect(_on_changed)
	_fill(workbench)


func _make_models() -> void:
	models = ModelPanel.new()
	models.chat.book = ChatBook.from_text(FileAccess.get_file_as_string(CHAT_FILE))
	for problem: String in models.chat.book.errors:
		push_warning(problem)
	models.chat.answered.connect(_remember_texts)
	models.price_chosen.connect(_on_price_chosen)
	models.room_wanted.connect(show_view.bind("room"))
	models.machine_wanted.connect(func(id: int) -> void:
		show_view("room")
		open_machine(id))
	_fill(models)


func _make_shop() -> void:
	shop = ShopPanel.new()
	shop.on_bench = workbench.on_bench
	shop.close_pressed.connect(close_side)
	_place.add_child(shop)
	_place.resized.connect(_place_side)


func _make_machine_panel() -> void:
	machine_panel = MachinePanel.new()
	machine_panel.close_pressed.connect(close_side)
	machine_panel.told.connect(tell)
	machine_panel.models_wanted.connect(show_view.bind("models"))
	_place.add_child(machine_panel)
	_place_side()


func _make_guide() -> void:
	guide = GuideLine.new()
	guide.visible = false
	guide.pressed.connect(_on_guide_pressed)
	guide.minimum_size_changed.connect(_place_side)
	_place.add_child(guide)


func _make_menu() -> void:
	menu = GameMenu.new()
	menu.continue_pressed.connect(menu.close)
	menu.new_game_pressed.connect(_on_new_game)
	menu.quit_pressed.connect(_on_quit)
	add_child(menu)


## Two panels use the same place, so one of them goes away when the other one opens.
func _open_side(name: String) -> void:
	side = name
	if name != "machine" and room != null:
		room.set("selected_machine_id", 0)
	_side_panel = shop if name == "shop" else machine_panel
	_place_side()
	_move_side(1.0)


func _move_side(share: float) -> void:
	_show_place()
	if _side_tween != null:
		_side_tween.kill()
	if not is_inside_tree():
		_side_share = share
		return
	_side_tween = create_tween()
	_side_tween.tween_property(self, "_side_share", share, SIDE_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _place_side() -> void:
	var width: float = roundf(_place.size.x / 3.0)
	for panel: Control in [shop, machine_panel]:
		if panel == null:
			continue
		panel.visible = panel == _side_panel and _side_share > 0.0
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.offset_left = _place.size.x - width * _side_share
		panel.offset_right = panel.offset_left + width - _place.size.x
	workbench.cover_right = width * _side_share
	if guide != null:
		# The line stands below the shelves, in the middle of the free part.
		var free: float = _place.size.x - width * _side_share
		var box: Vector2 = guide.get_combined_minimum_size()
		guide.size = box
		guide.position = Vector2(
				(free - box.x) / 2.0, _place.size.y - box.y - Palette.S12).round()
	if toast != null:
		# The cards of the events stay in the middle of the free part.
		toast.offset_right = -width * _side_share


func _make_toast() -> void:
	if not ResourceLoader.exists(TOAST_SCRIPT):
		return
	toast = (load(TOAST_SCRIPT) as GDScript).new() as Control
	_fill(toast)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Puts a screen into the area below the top bar.
func _fill(screen: Control) -> void:
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place.add_child(screen)


func _show_place() -> void:
	top_bar.room_button.disabled = room == null
	top_bar.show_place(view, side == "shop")
	_show_guide()


## The other screens have their own lines for the next step, so the guide is only in the room.
func _show_guide() -> void:
	var was_done: bool = _guide_memory.has("done")
	_is_back = _is_back and clock.index == 0
	guide.refresh(state, clock.index, _guide_memory, _is_back)
	if _guide_memory.has("done") != was_done:
		_remember_texts()
	guide.visible = view == "room" and state.breaker_on and not guide.step.is_empty()
	# A purchase shows no part before the morning, so the line is next to the shop too. The
	# workbench has its own line.
	if guide.step == "delivery" and view != "workbench":
		guide.visible = view == "room" or side == "shop"
	if guide.step == "train" and side == "machine":
		guide.button.visible = false


func _refresh() -> void:
	top_bar.refresh()
	_show_guide()
	if view == "workbench":
		workbench.refresh()
	if view == "models":
		models.refresh()
	if side == "shop":
		shop.refresh()
	if side == "machine":
		if state.find_machine(machine_panel.machine_id) == null:
			close_side()
		else:
			machine_panel.refresh()


## Each change of the speed ends here, so that the bar and the room agree with the clock.
func _sync_clock() -> void:
	top_bar.refresh()
	_show_guide()
	workbench.speed_index = clock.index
	if room != null:
		room.call("set_clock_speed", clock.speed())


func _on_changed() -> void:
	_is_changed = true


func _on_happened(event: Dictionary) -> void:
	var type: String = event["type"]
	var is_important: bool = IMPORTANT.has(type)
	var text: String = deck.draw(type, event, _text_rng)
	_remember_texts()
	if not text.is_empty():
		tell(text, is_important)
	_wants_save = _wants_save or is_important
	if is_important and clock.index > NORMAL_SPEED:
		clock.select(NORMAL_SPEED)
	if type == "breaker_tripped":
		# The game continues at 1x or slower, because `select` keeps the last speed.
		clock.select(0)
	_sync_clock()


## The state keeps the texts that the player saw, so that a save has them.
func _remember_texts() -> void:
	state.text_memory = deck.to_dict()
	state.text_memory["chat"] = models.chat.book.to_dict()
	state.text_memory["guide"] = _guide_memory.duplicate()


func _memory_of(name: String) -> Dictionary:
	var memory: Variant = state.text_memory.get(name)
	return (memory as Dictionary).duplicate(true) if memory is Dictionary else {}


func _on_guide_pressed(step: String) -> void:
	match step:
		"build", "second":
			show_view("workbench")
		"train":
			open_machine(state.machines[0].id)
		"wait":
			set_speed(GuideLine.FAST)
		"paused", "delivery":
			clock.toggle_pause()
			_sync_clock()
		_:
			show_view("models")


func _on_price_chosen() -> void:
	_guide_memory["price"] = true
	_remember_texts()
	_is_changed = true


func _on_new_game() -> void:
	menu.close()
	clock.select(NORMAL_SPEED)
	play(GameState.create(catalog, randi()))
	save_now()


func _on_quit() -> void:
	var problem: String = save_now()
	if problem.is_empty():
		get_tree().quit()
	else:
		menu.ask.ask(problem + " Quit without a save?", "Quit without a save",
				func() -> void: get_tree().quit())


func _on_finished(build: PcBuild, name: String) -> void:
	var problem: String = state.assemble(build, name)
	if problem.is_empty():
		close_side()
		workbench.show_finished()
		if room != null:
			room.set("selected_machine_id", state.machines[-1].id)
	else:
		workbench.show_message(problem)


func _on_breaker_selected() -> void:
	if not state.breaker_on:
		_is_back = true
		state.reset_breaker()
