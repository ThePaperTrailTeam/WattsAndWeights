class_name Main
extends Control
## Joins the state, the clock, the texts, and the screens. It is the only place that moves
## the simulation. The screens read the state and send commands to it.

const BAR_HEIGHT: float = 56.0
const PARTS_FOLDER: String = "res://data/parts"
const TEXT_FILE: String = "res://data/text/events.json"
const ROOM_SCENE: String = "res://ui/room/room_view.tscn"
const TOAST_SCRIPT: String = "res://ui/hud/event_toast.gd"
## The index of 1x in `SimClock.SPEEDS`.
const NORMAL_SPEED: int = 2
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
## The name of the open screen: `room` or `workbench`.
var view: String = ""

var top_bar: TopBar
## The garage. Null if its scene is absent.
var room: Control
## The cards of the events. Null if the script is absent.
var toast: Control

## The texts have their own random numbers, so a text never changes the simulation.
var _text_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _place: Control
var _is_changed: bool = false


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
	# Task 12 loads the newest save here.
	play(GameState.create(catalog, randi()))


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
	if room != null:
		room.call("bind", state)
	show_view("workbench" if room == null else "room")
	_sync_clock()


## Moves the game by one frame of real time. `_process` calls it.
func advance(delta: float) -> void:
	var speed: int = clock.index
	for hour: int in clock.advance(delta):
		state.step_hour()
		if clock.index != speed:
			break
	# At 100x the state changes 240 times each second, but a screen draws one time each frame.
	if _is_changed:
		_is_changed = false
		_refresh()


func show_view(name: String) -> void:
	view = "workbench" if name == "room" and room == null else name
	if room != null:
		room.visible = view == "room"
	_show_place()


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


func _process(delta: float) -> void:
	advance(delta)


## The keys come here before a button gets them, because Space also pushes a button.
func _input(event: InputEvent) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	var field: LineEdit = focused as LineEdit
	if event is InputEventKey:
		if handle_key(event, field != null and field.is_editing()):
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
	_make_toast()
	top_bar = TopBar.new()
	top_bar.clock = clock
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = BAR_HEIGHT
	top_bar.view_chosen.connect(show_view)
	top_bar.speed_chosen.connect(set_speed)
	add_child(top_bar)


func _make_room() -> void:
	if not ResourceLoader.exists(ROOM_SCENE):
		return
	room = (load(ROOM_SCENE) as PackedScene).instantiate() as Control
	_fill(room)
	room.connect("bench_selected", show_view.bind("workbench"))
	room.connect("breaker_selected", _on_breaker_selected)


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
	top_bar.show_place(view, false)


func _refresh() -> void:
	top_bar.refresh()


## Each change of the speed ends here, so that the bar and the room agree with the clock.
func _sync_clock() -> void:
	top_bar.refresh()
	if room != null:
		room.call("set_clock_speed", clock.speed())


func _on_changed() -> void:
	_is_changed = true


func _on_happened(event: Dictionary) -> void:
	var type: String = event["type"]
	var is_important: bool = IMPORTANT.has(type)
	var text: String = deck.draw(type, event, _text_rng)
	state.text_memory = deck.to_dict()
	if toast != null and not text.is_empty():
		toast.call("show_event", text, is_important)
	if is_important and clock.index > NORMAL_SPEED:
		clock.select(NORMAL_SPEED)
	if type == "breaker_tripped":
		# The game continues at 1x or slower, because `select` keeps the last speed.
		clock.select(0)
	_sync_clock()


func _on_breaker_selected() -> void:
	if not state.breaker_on:
		state.reset_breaker()
