class_name Main
extends Control
## Joins the state, the clock, the texts, and the four scenes. It is the only place that
## moves the simulation. The scenes read the state and send commands to it.
##
## A path names a place in the game: the name of a scene, and then a topic of this scene.
## See `GameScene`. `go` opens a path.

const PARTS_FOLDER: String = "res://data/parts"
const TEXT_FILE: String = "res://data/text/events.json"
const CHAT_FILE: String = "res://data/text/chat.json"
const MAIL_FILE: String = "res://data/text/mail.json"
const NEWS_FILE: String = "res://data/text/news.json"
const RIVAL_FILE: String = "res://data/text/rivals.json"
const SYSTEM_FILE: String = "res://data/text/os.json"
const ITEM_FILE: String = "res://data/text/items.json"
const REPAIR_FILE: String = "res://data/text/repairs.json"
const CONTRACT_FILE: String = "res://data/text/contracts.json"
const PEOPLE_FILE: String = "res://data/text/people.json"
const GOAL_FILE: String = "res://data/text/goals.json"
const CREDITS_FILE: String = "res://data/text/credits.json"
## The keys that lead to a place. See `take_way`.
const WAYS: Array[String] = ["computer", "workshop", "rack", "garage", "office", "hall"]
## The path of the full room where the player is.
const BACK: String = "back"
## The game starts here.
const FIRST_SCENE: String = "computer"
## The index of 1x in `SimClock.SPEEDS`.
const NORMAL_SPEED: int = 2
## A player saw a message on the screen that is older than this.
const CARD_SEEN_SECONDS: float = 1.5
## An event of these types returns a higher speed to 1x.
const IMPORTANT: Array[String] = [
	"breaker_tripped", "supply_overload", "training_done", "first_dollar", "cash_negative",
	"office_tripped", "power_cut", "contract_offer", "contract_down", "copies_here", "api_slow",
	"loan_late", "rival_letter", "person_unhappy", "person_offer", "research_done",
	"last_run", "water_leak", "share_offer", "share_missed", "rescue_start", "rescue_mom",
]
## A dead part is important only for the first times. Later, the player knows it, and an office with
## many PCs would stop too often.
const FIRST_FAULTS: int = 3

## What the note on the monitor says about an event while the player is not at the computer: a
## few words, the way to the place, and the place. The computer has the full text. An event of a place
## with racks has its way from `_on_happened`.
const NOTES: Dictionary[String, Array] = {
	"training_done": ["{name} is ready.", "Go to the models", "computer/models"],
	"delivery": ["The parts are here.", "Go to the workshop", "workshop"],
	"supply_overload": ["{machine} shut down. Its power supply is too small.", "Go to the rack", "rack"],
	"first_dollar": ["{name} earned its first dollar!", "Go to the finances", "computer/finances"],
	"cash_negative": ["The cash is below zero.", "Go to the finances", "computer/finances"],
	"line_out": ["The internet is out until {until}.", "Show the line", "computer/internet"],
	"line_changed": ["The new line of {provider} works.", "Show the line", "computer/internet"],
	"goal_done": ["Done: {name}.", "Show the goals", "computer/goals"],
	"record": ["Record: {name}.", "", ""],
	"office_tripped": ["{place} tripped.", "", ""],
	"power_cut": ["Power cut in the {room} until {until}.", "", ""],
	"power_back": ["The {room} has power again.", "", ""],
	"ups_empty": ["The UPS of rack {rack} is empty.", "", ""],
	"pc_fault": ["{machine} has a dead part.", "Go to the PC", ""],
	"used_fault": ["The used part of {machine} died.", "Go to the PC", ""],
	"contract_offer": ["{company} has a contract for you.", "Read the offer", "computer/contracts"],
	"contract_down": ["{company} has no service.", "Show the contracts", "computer/contracts"],
	"contract_penalty": ["{company} costs you ${cost} each hour.", "Show the contracts", "computer/contracts"],
	"contract_left": ["{company} ended the contract.", "Show the contracts", "computer/contracts"],
	"contract_done": ["The contract with {company} is complete.", "Show the contracts", "computer/contracts"],
	"api_slow": ["Customers of the API leave.", "Show the API", "computer/api"],
	"office_offer": ["Somebody has an office for you.", "Read the mail", "computer/mail"],
	"hall_offer": ["Somebody has a hall for you.", "Read the mail", "computer/mail"],
	"loan_offer": ["The bank has a loan for you.", "Read the mail", "computer/mail"],
	"loan_late": ["Too little cash for the bank. The fee is ${fee}.", "Read the mail", "computer/mail"],
	"loan_done": ["The loan is paid back.", "Go to the finances", "computer/finances"],
	"power_line_cut": ["One line of the hall is out until {until}.", "Show the power", "computer/power"],
	"generator_on": ["The generator feeds the hall.", "Show the power", "computer/power"],
	"power_work_done": ["{name} is ready.", "Show the power", "computer/power"],
	"water_leak": ["A pipe in the hall leaks until {until}.", "Show the power", "computer/power"],
	"leak_fixed": ["The water in the hall runs again.", "Show the power", "computer/power"],
	"driver_letter": ["A lawyer wrote to you, very politely.", "Read the mail", "computer/mail"],
	"hall_load": ["The hall uses {percent}% of its power.", "Show the power", "computer/power"],
	"rival_war": ["{name} started a price war.", "Show the rivals", "computer/rivals"],
	"rival_copy": ["{name} copied your product.", "Show the rivals", "computer/rivals"],
	"research_done": ["{name} is ready.", "Show the research", "computer/research"],
	"person_unhappy": ["Your {job} is not happy.", "Show the people", "computer/people"],
	"person_left": ["Your {job} left.", "Show the people", "computer/people"],
	"person_offer": ["{company} wants your {job}.", "Show the people", "computer/people"],
	"rival_letter": ["The lawyers of {name} wrote to you.", "Show the letter", "computer/rivals"],
	"rival_won": ["You won against {name}.", "Show the rivals", "computer/rivals"],
	"rival_lost": ["You lost against {name}. It cost ${cost}.", "Show the rivals", "computer/rivals"],
	"rival_closed": ["{name} is closed.", "Show the rivals", "computer/rivals"],
	"data_case": ["A court looked at the text of {name}. It cost ${cost}.", "Show the models", "computer/models"],
	"world_event": ["{name}.", "Open the logbook", "computer/logbook/events"],
	"test_cheat": ["{name} knew the questions of the test.", "Show the models", "computer/models"],
	"partner_end": ["The partnership with {name} is over.", "Show the rivals", "computer/rivals"],
	"share_offer": ["{name} wants a part of the company.", "Show the shares", "computer/shares"],
	"share_goal": ["{name} is happy with you.", "Show the shares", "computer/shares"],
	"share_missed": ["{name} wanted more by today.", "Show the shares", "computer/shares"],
	"share_paid": ["The other owners got ${cost}.", "Show the shares", "computer/shares"],
	"board_vote": ["The board voted.", "Read the mail", "computer/mail"],
	"rescue_start": ["The company closes on {until} without cash.", "Show the shares", "computer/shares"],
	"rescue_done": ["The cash is above zero again.", "Go to the finances", "computer/finances"],
	"rescue_mom": ["Your mother paid the bank.", "Read the mail", "computer/mail"],
	"last_run": ["The last run ends on {until}.", "Show the future", "computer/future"],
	"ending": ["You are in the newspaper.", "", ""],
	"robin_choice": ["Robin has your answer.", "Read the mail", "computer/mail"],
	"company_closed": ["The company is closed.", "", ""],
	"copies_here": ["New servers in the hall: {count}.", "", ""],
}

## The events of the hall that have their own texts, because the ones of the office tell of its carpet.
const HALL_TEXTS: Dictionary[String, String] = {
	"office_tripped": "hall_tripped", "power_cut": "hall_cut", "power_back": "hall_back"}

## The folder of the slots and of the settings. A test sets its own folder before `start`.
@export var save_folder: String = "user://saves"

## Set these before `start` to replace the files of the game.
var catalog: Catalog
var deck: TextDeck
## The texts of each goal.
var _goals: Dictionary = {}

var state: GameState
var clock: SimClock = SimClock.new()
## The save files of the slot in play.
var store: SaveStore
## The commands of the title and of the menu.
var front: GameFront
## True if the program starts at the door of the garage and not in the last game.
var starts_at_door: bool = true
## A new window mode or resolution that waits for the answer of the player.
var display: DisplayTrial
var settings: GameSettings
## The window on a real screen, or null.
var game_window: GameWindow

var scenes: Dictionary[String, GameScene] = {}
## The name of the open scene.
var scene_name: String = ""
## The place of the company where the player is: a name of `Site`.
var site_id: String = Site.GARAGE

## The numbers of the company, on the screen of the computer.
var status_bar: StatusBar
## The 3D room. It shows behind the computer, in the garage, and during each move.
var stage: WorldStage
## The messages on the screen of the computer. They wait there for the player.
var notices: OsNotices
var guide: GuideLine
## The clipboard with the pages of the menu.
var menu: MenuBoard
var speed_sign: SpeedSign
var key_hints: KeyHints
var loading: LoadingScreen
## The newspaper at an end of the story.
var ending: EndingPage
var sound: GameSound

## The texts have their own random numbers, so a text never changes the simulation.
var _text_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _place: Control
var _is_changed: bool = false
var _save_wait: float = 0.0
## An important event asks for a save at the end of the frame.
var _wants_save: bool = false
## True after a save that failed, until a save is good again.
var _save_failed: bool = false
## True if the state changed after the last good save.
var is_unsaved: bool = false
## True if the state changed after the text of the save that waits.
var _is_newer: bool = false
## True while the door opens and the player walks in. The game goes on when the player is there.
var _is_walking_in: bool = false
## True while the payment of the hall opens it, so that its first walk starts.
var _is_first_walk: bool = false
## The breaker at the last look, and true after its reset until the time runs again.
var _had_power: bool = true
var _is_back: bool = false
## What `GuideLine` remembers. It is in the save.
var _guide_memory: Dictionary = {}
## The message that is on the note now, with its text, action, and path.
var _message: Dictionary = {}
## What is on the note now: its text, its action, and true if the player can hide it.
var _note: Array = []


func _ready() -> void:
	get_tree().root.theme = ThemeBuilder.build()
	# The button of the window must not end the program before the save is good.
	get_tree().auto_accept_quit = false
	if state == null:
		start()
	if DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor():
		game_window = GameWindow.new(get_window(), settings)
		game_window.start()
	for key: String in ["vertical_sync", "large_text", "interface_size"]:
		_use_setting(key)


## Loads the data, makes the scenes, and starts a game.
func start() -> void:
	var slots: SaveSlots = SaveSlots.new(save_folder)
	slots.open()
	settings = GameSettings.open(save_folder)
	DataFiles.open(DataFiles.FOLDER, settings.mods)
	if not GameSettings.is_choice("language", settings.language):
		settings.language = Language.ENGLISH
	Language.use(settings.language)
	if catalog == null:
		catalog = Catalog.load_dir(PARTS_FOLDER)
	if deck == null:
		deck = TextDeck.from_text(DataFiles.text(TEXT_FILE))
	for problem: String in catalog.errors + deck.errors:
		push_warning(problem)
	_goals = _read_texts(GOAL_FILE)
	front = GameFront.new(self, slots)
	front.door_changed.connect(_on_door_changed)
	front.slots_changed.connect(_show_door)
	settings.changed.connect(_use_setting)
	display = DisplayTrial.new(settings, _use_display, _window_size)
	KeyMap.use(settings.keys)
	Engine.max_fps = settings.frame_limit
	_text_rng.randomize()
	_make_screens()
	front.start(starts_at_door)
	# A run with no window draws no room, so there is nothing to wait for.
	if stage.here.still().can_draw():
		loading.open()
		stage.warm_up()


## A new game with a random seed. `setup` is null for the story.
func make_game(setup: GameSetup = null) -> GameState:
	return GameState.create(catalog, randi(), null, null, setup)


## Shows a game, a new one or one from a save. The player is at `place`, or still in front of the
## door. `GameFront` opens the door after this, because the room must show the new game first.
func play(new_state: GameState, place: String = FIRST_SCENE) -> void:
	if state != null:
		state.changed.disconnect(_on_changed)
		state.happened.disconnect(_on_happened)
	state = new_state
	store.forget()
	is_unsaved = false
	deck.restore(state.text_memory)
	front.records.add(state.records().done, Time.get_date_string_from_system())
	state.changed.connect(_on_changed)
	state.happened.connect(_on_happened)
	var memory: Variant = state.text_memory.get("guide")
	_guide_memory = (memory as Dictionary).duplicate(true) if memory is Dictionary else {}
	_had_power = state.breaker_on
	_is_back = false
	_message = {}
	sound.bind(state)
	_stand_in(Site.GARAGE)
	for scene: GameScene in scenes.values():
		scene.bind(state)
	(scenes["computer"] as ComputerScene).goals.line_box.set_pressed_no_signal(
			not _guide_memory.has("no_goals"))
	if not front.is_at_door():
		if not scene_name.is_empty():
			scenes[scene_name].leave()
		_open_scene(place, false)
	elif scene_name.is_empty():
		_go_outside(true)
	_sync_clock()


## Moves the game by one frame of real time. `_process` calls it.
func advance(delta: float) -> void:
	var speed: int = clock.index
	for hour: int in (0 if menu.is_open() or loading.is_waiting() or is_outside() or not state.endings().ended.is_empty()
			else clock.advance(delta)):
		state.step_hour()
		if clock.index != speed or not state.endings().ended.is_empty():
			break
	_show_ending()
	ending.advance(delta, not stage.is_moving() and stage.veil() <= 0.0)
	# At 100x the state changes 240 times each second, but a screen draws one time each frame.
	if _is_changed:
		_refresh()
	if front.is_at_door():
		# The last save is complete, and a game with no slot must not take one.
		return
	_save_wait += minf(delta, 1.0)
	# The save has two parts, one for each frame, because the two in one frame are slow.
	if store.is_prepared():
		_end_save(store.finish(state))
	elif _wants_save or _save_wait >= float(settings.save_seconds):
		_start_save()
		if front.current_slot() == 0:
			_end_save(GameFront.NO_SLOT)
		else:
			store.prepare(state)


## The newspaper comes when the story has an end, also after a load. It needs the full room for its photo.
func _show_ending() -> void:
	var id: String = "" if is_outside() else state.endings().ended
	if id == ending.shown:
		return
	if id.is_empty():
		ending.close()
		_show_signs()
		return
	if menu.is_open() or loading.is_waiting():
		return
	var room: String = "garage"
	for place: String in ["hall", "office"]:
		if id != "home" and _is_there(place):
			room = place
			break
	if not can_leave():
		return
	if scene_name != room:
		_open_scene(room, false)
	ending.open(state, room)
	_show_signs()


func _on_go_on() -> void:
	if state.endings().go_on(state).is_empty():
		clock.select(0)
		_sync_clock()


## Saves the game. An empty text on success, or the reason. The player sees a reason one time.
func save_now() -> String:
	_start_save()
	return _end_save(GameFront.NO_SLOT if front.current_slot() == 0 else store.save(state))


func _start_save() -> void:
	_wants_save = false
	_is_newer = false
	_save_wait = 0.0
	_remember_texts()


func _end_save(problem: String) -> String:
	if not problem.is_empty() and not _save_failed:
		tell(problem + "\nThe game continues, and it tries again.", true)
	_save_failed = not problem.is_empty()
	if problem.is_empty():
		is_unsaved = _is_newer
	return problem


# ---------------------------------------------------------------- the door

## True until the player is in the garage. Then the time does not run, no key of the game works,
## and no sign of the game shows.
func is_outside() -> bool:
	return front.is_at_door() or _is_walking_in


## False if a question of the open scene needs an answer first.
func can_leave() -> bool:
	return scenes[scene_name].leave()


## The player goes out of the garage, and the door closes. With `at_once`, the program starts.
func _go_outside(at_once: bool = false) -> void:
	scene_name = "garage"
	_stand_in(Site.GARAGE)
	_is_walking_in = false
	if at_once:
		sound.start_outside()
	sound.is_outside = true
	sound.place = scene_name
	_use_size()
	_show_door()
	_show_signs()
	if stage.size.x > 0.0:
		var walks: bool = not at_once and settings.has_motion() and is_inside_tree()
		# The straight way from the computer or the workshop goes through the closing door. So the
		# player first goes to the middle of the garage, and `_on_arrived` does the rest.
		if walks and (stage.place != "garage" or stage.is_moving()):
			stage.go_to("garage")
		else:
			stage.go_to("door", not walks)
	_show_place()
	_clear_old_messages()
	_refresh()


## The save is in the game, so the door opens.
func _on_door_changed(is_at_door: bool) -> void:
	menu.close()
	if is_at_door:
		_go_outside()
		return
	sound.is_outside = false
	# In a test with no tree, nobody walks.
	_is_walking_in = stage.size.x > 0.0
	_open_scene("garage", settings.has_motion())
	_show_signs()


## The light below the door and its choices follow the saves.
func _show_door() -> void:
	var has_save: bool = front.has_save()
	stage.set_door_save(has_save, front.last_pc_count())
	var choices: Array[Array] = DoorSheet.usual_choices(has_save)
	if stage.door_sheet.choice_ids().size() != choices.size():
		stage.door_sheet.set_choices(choices)


func _on_door_choice(id: String) -> void:
	if not front.is_at_door() or menu.is_open():
		return
	sound.play("button")
	menu.use_light(PaperTheme.LAMP_LIGHT)
	match id:
		"continue":
			var problem: String = front.continue_game()
			if not problem.is_empty():
				menu.open_text("The door stays closed", problem)
		"new":
			menu.open_new_game()
		"load", "records", "credits":
			menu.open_page(id)
		"options":
			_see_window()
			menu.open_page("video")
		"quit":
			front.quit()


## The letters and the speed are for a player who stands in a room, not for one who sees it for the first time.
func _show_signs() -> void:
	key_hints.visible = not is_outside() and not stage.is_first_walk() and not ending.is_open()
	speed_sign.visible = key_hints.visible


# ---------------------------------------------------------------- the scenes

## Opens a scene. The open scene stays if it has a question that needs an answer first.
func show_scene(name: String) -> void:
	if name == scene_name or not scenes.has(name) or not _is_there(name):
		return
	if not scenes[scene_name].leave():
		tell("Answer the question first.")
		return
	_open_scene(name, settings.has_motion())


## The player has the key now, so the first walk into the hall starts. With less motion, the hall only shows.
func _on_hall_rented() -> void:
	_is_first_walk = true
	show_scene(Site.HALL)
	_is_first_walk = false
	_show_signs()


## False for the office or the hall while the company does not have it.
func _is_there(name: String) -> bool:
	return (name != Site.OFFICE or state.has_office()) and (name != Site.HALL or state.has_hall())


## The scene of the full room where the player is. It has the name of its place.
func home() -> String:
	return site_id


## The player is in this place of the company now. The computer and the workshop are in each one.
func _stand_in(new_site: String) -> void:
	site_id = new_site
	sound.site_id = new_site
	for name: String in ["computer", "workshop"]:
		scenes[name].site_id = new_site


## Takes one of `WAYS` from here, for a key or for a click on its letter. After the first use of a
## key, its letter does not show any more. The rack, the way back, and the ways `office` and `hall` depend
## on the room where the player is. From each of the three places, the last two lead to the two other places.
func take_way(way: String, is_key: bool = false) -> void:
	var name: String = way
	match way:
		"garage":
			# It is one step back, as Esc: first from the near view of a PC.
			if scenes[scene_name].go_back():
				return
			name = home()
		"office":
			name = "garage" if site_id == Site.OFFICE else "office"
		"hall":
			name = "garage" if site_id == Site.HALL else "hall"
		"rack":
			if site_id != Site.GARAGE:
				name = home()
	var racks: RackRoomScene = scenes.get(name) as RackRoomScene if way == "rack" else null
	if name == scene_name and racks == null:
		return
	show_scene(name)
	if scene_name != name:
		return
	if racks != null and racks.rack == 0:
		racks.open("rack")
	if is_key and not way in ["office", "hall"]:
		settings.learn_key(KeyHints.SCENES[way])
	_show_hints()


func _show_hints() -> void:
	var racks: RackRoomScene = scenes.get(scene_name) as RackRoomScene
	var is_near: bool = racks != null and racks.view() != scene_name
	key_hints.show_place(KeyHints.NEAR if is_near else scene_name,
			settings.used_keys if settings.hints else "awds",
			settings.hints and state != null and state.has_office(),
			settings.hints and state != null and state.has_hall())


## Opens a path, such as `rack/12`.
func go(path: String) -> void:
	var fields: PackedStringArray = (home() if path == BACK else path).split("/", true, 1)
	show_scene(fields[0])
	if scene_name == fields[0] and fields.size() > 1:
		scenes[scene_name].open(fields[1])
	_clear_old_messages()
	_show_lines()


## True if the open scene shows this path now.
func is_at(path: String) -> bool:
	var fields: PackedStringArray = path.split("/", true, 1)
	return fields[0] == scene_name and scenes[scene_name].is_at(
			fields[1] if fields.size() > 1 else "")


## A short text for the player: on the screen of the computer, or on the small line of a
## different place. With `path`, it has a button on the screen that goes there. An important one
## also waits on the computer.
func tell(text: String, is_important: bool = false, action: String = "",
		path: String = "") -> void:
	if front.is_at_door():
		menu.use_light(PaperTheme.LAMP_LIGHT)
		menu.open_text("Your saves", text)
		return
	if not _is_at_screen():
		speed_sign.say(text)
	if _is_at_screen() or is_important:
		_post(text, is_important, action, path)


## Puts a message on the screen of the computer. In the room, the monitor shows that it waits.
func _post(text: String, is_important: bool, action: String, path: String) -> void:
	if path.is_empty() or is_at(path):
		notices.show_event(text, is_important)
	else:
		notices.show_event(text, is_important, action, path)
	_show_lines()


## Puts a few words on the note, until the player comes to the computer.
func _say(text: String, action: String, path: String) -> void:
	_message = {"text": text, "action": action, "path": path}
	_show_lines()


## True if the player can read the screen of the computer now.
func _is_at_screen() -> bool:
	return scene_name == "computer" and (state == null or state.has_light(site_id))


func _open_scene(name: String, has_move: bool) -> void:
	# The computer of the hall is in its control room, so the way back leads there.
	(scenes["hall"] as HallScene).starts_in_control = scene_name == "computer" and site_id == Site.HALL
	scene_name = name
	if name != "computer" and name != "workshop":
		_stand_in(name if name == Site.OFFICE or name == Site.HALL else Site.GARAGE)
	sound.place = name
	_use_size()
	# The room stood still behind the rack or the workshop, and now it shows again.
	scenes["garage"].enter()
	if name != "garage":
		scenes[name].enter()
	if name == "workshop":
		_slow_down()
	_show_hints()
	speed_sign.stand_at(name)
	# The new scene already works during the move. The stage tells when the player is there.
	# In a test with no tree, the stage has no size and no picture.
	if stage.size.x > 0.0:
		var racks: RackRoomScene = scenes[name] as RackRoomScene
		stage.go_to(name if racks == null else racks.view(), not has_move or not is_inside_tree(), _is_first_walk)
	_show_place()
	_clear_old_messages()
	_refresh()


## Shows the open scene, and stops the others. During a move, only the room shows. The
## computer is on the monitor of the room, so the room stays behind it.
func _show_place() -> void:
	for name: String in scenes:
		var scene: GameScene = scenes[name]
		scene.visible = name == scene_name and not stage.is_moving()
		if name == "garage":
			scene.visible = true
		scene.process_mode = Node.PROCESS_MODE_INHERIT if scene.visible \
				else Node.PROCESS_MODE_DISABLED


func _on_arrived(place: String) -> void:
	if place == "garage" and front.is_at_door():
		stage.go_to("door", not settings.has_motion())
		return
	if place == "garage" and _is_walking_in:
		_is_walking_in = false
	_show_signs()
	var racks: RackRoomScene = scenes.get(scene_name) as RackRoomScene
	if (place == scene_name or (racks != null and racks.has_view(place))) and not stage.is_moving():
		_show_place()
		_refresh()


# ---------------------------------------------------------------- the speed and the keys

## At 100x, ten days go by in each second. A person who builds or buys needs more time.
func _slow_down() -> void:
	if clock.index > NORMAL_SPEED:
		set_speed(NORMAL_SPEED)


func set_speed(index: int) -> void:
	clock.select(index)
	_sync_clock()


## Does the action of a key. False if the game does not use the key now.
func handle_key(event: InputEventKey, is_writing: bool) -> bool:
	if is_outside() or ending.is_open() or is_writing or not event.pressed or event.echo:
		return false
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return false
	for way: String in WAYS:
		if event.is_action("scene_" + way):
			if not _is_busy():
				take_way(way, true)
			return true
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
	return _is_scene_key() and scenes[scene_name].handle_key(event)


## False while the keyboard is on a control outside the open scene.
func _is_scene_key() -> bool:
	if menu.is_open():
		return false
	if not is_inside_tree():
		return true
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused == null or not focused.has_focus(true) \
			or scenes[scene_name].is_ancestor_of(focused)


## True while a key must not open a different scene.
func _is_busy() -> bool:
	return menu.is_open() or scenes[scene_name].is_busy() \
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


## Esc goes back one step: it closes the thing on top, then it goes from a place to the full room,
## and there it opens the menu. In front of the door, there is nothing behind the player.
func press_escape() -> void:
	if menu.is_open():
		menu.go_back()
	elif is_outside() or ending.is_open():
		return
	elif scene_name == home() and not scenes[scene_name].go_back():
		open_menu()
	elif scene_name != home():
		take_way("garage", true)


func open_menu() -> void:
	_see_window()
	menu.use_light(PaperTheme.room_light(float(state.hour % 24), state.has_light(site_id)))
	menu.open_pause(front.save_now())


## The system can also change the window, for example with its own key.
func _see_window() -> void:
	if game_window != null:
		game_window.adopt(get_window().mode)


func _process(delta: float) -> void:
	loading.advance(delta, stage.here.still().is_ready() and stage.is_warm())
	display.advance(delta)
	if game_window != null and game_window.follow(delta, get_window().mode, display.is_waiting()):
		display.changed.emit()
	advance(delta)


func _notification(what: int) -> void:
	# The player closes the window. With a save that fails, the same question comes as in the menu.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state != null:
		var problem: String = front.quit()
		if not problem.is_empty():
			menu.use_light(PaperTheme.room_light(float(state.hour % 24), state.has_light(site_id)))
			menu.ask_quit(problem)


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true
	ProgramEnd.empty_queue()
	# The engine crashes at its end if it still holds a translation with a script.
	Language.use(Language.ENGLISH)


## The keys come here before a button gets them, because Space also pushes a button.
func _input(event: InputEvent) -> void:
	if loading.is_waiting():
		if event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and GameWindow.is_swap_key(event):
		get_viewport().set_input_as_handled()
		# A new picture that waits for an answer stays until the answer comes.
		if game_window != null and not display.is_waiting():
			game_window.swap()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var field: LineEdit = focused as LineEdit
	if event is InputEventKey:
		var is_writing: bool = field != null and field.is_editing()
		if event.is_action_pressed("ui_cancel") and not is_writing:
			press_escape()
			get_viewport().set_input_as_handled()
		elif not menu.is_open() and handle_key(event, is_writing):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var at: Vector2 = make_input_local(event).position
		# A click next to a text field ends the writing.
		if field != null and not field.get_global_rect().has_point(at):
			field.release_focus()


# ---------------------------------------------------------------- the controls

func _make_screens() -> void:
	# It comes first, because it hears each button that enters the tree after it.
	sound = GameSound.new()
	sound.use_volumes(settings)
	add_child(sound)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Tone.NIGHT_1
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_place = Control.new()
	_place.clip_contents = true
	_place.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_place)
	var computer: ComputerScene = ComputerScene.new()
	computer.chat.book = ChatBook.from_text(DataFiles.text(CHAT_FILE))
	for problem: String in computer.chat.book.errors:
		push_warning(problem)
	var system: Dictionary = _read_texts(SYSTEM_FILE)
	var empty: Dictionary = system.get("empty", {})
	computer.store.lines = _read_texts(ITEM_FILE)
	computer.mail.texts = _read_texts(MAIL_FILE)
	computer.mail.hall_rented.connect(_on_hall_rented)
	computer.mail.empty_text = empty.get("mail", "")
	computer.news.entries.assign(_read_texts(NEWS_FILE, []))
	computer.news.rival_texts = _read_texts(RIVAL_FILE)
	computer.news.empty_text = empty.get("news", "")
	computer.jobs.texts = _read_texts(REPAIR_FILE)
	computer.jobs.empty_text = empty.get("jobs", "")
	computer.contracts.texts = _read_texts(CONTRACT_FILE)
	computer.people.texts = _read_texts(PEOPLE_FILE)
	computer.goals.texts = _goals
	computer.goals.empty_text = empty.get("goals", "")
	computer.goals.line_chosen.connect(_on_goal_line_chosen)
	computer.desktop.begin_menu.tips = Array(system.get("tips", []), TYPE_STRING, "", null)
	var boxes: Dictionary = system.get("boxes", {})
	for id: String in computer.programs:
		computer.programs[id].boxes = boxes.get(id, [])
		computer.programs[id].line = (computer.store.lines.get(id, {}) as Dictionary).get("line", "")
	computer.price_chosen.connect(_on_price_chosen)
	computer.shopping.connect(_slow_down)
	var workshop: WorkshopScene = WorkshopScene.new()
	computer.join_workshop(workshop)
	_add_scene("computer", computer)
	_add_scene("workshop", workshop)
	var rack: RackScene = RackScene.new()
	_add_scene("rack", rack)
	var office: OfficeScene = OfficeScene.new()
	office.idle = rack.idle
	office.overloaded.connect(_on_overload)
	office.view_changed.connect(_show_hints)
	_add_scene("office", office)
	var hall: HallScene = HallScene.new()
	hall.idle = rack.idle
	hall.overloaded.connect(_on_overload)
	hall.view_changed.connect(_show_hints)
	_add_scene("hall", hall)
	var garage: GarageScene = GarageScene.new()
	_add_scene("garage", garage)
	_place.move_child(garage, 0)
	stage = garage.stage
	stage.arrived.connect(_on_arrived)
	stage.door_sheet.chosen.connect(_on_door_choice)
	stage.door_started.connect(func(is_opening: bool) -> void:
		sound.play("door_open" if is_opening else "door_close"))
	stage.door_cut.connect(sound.cut_door)
	stage.lamps_lit.connect(sound.play.bind("breaker_reset"))
	stage.servers_lit.connect(sound.play.bind("button"))
	rack.stage = stage
	office.stage = stage
	hall.stage = stage
	workshop.stage = stage
	workshop.part_placed.connect(sound.play.bind("part_place"))
	workshop.part_refused.connect(sound.play.bind("part_refuse"))
	workshop.switch.pressed.connect(sound.play.bind("button"))
	stage.note_pressed.connect(_on_note_pressed)
	stage.note_hidden.connect(func() -> void:
		(scenes["computer"] as ComputerScene).goals.line_box.button_pressed = false
		tell("The goal is off the note. The program Goals can show it again."))
	guide = GuideLine.new()
	guide.goals = _goals
	notices = computer.desktop.notices
	status_bar = computer.bar
	status_bar.clock = clock
	computer.speed_chosen.connect(set_speed)
	computer.menu_wanted.connect(open_menu)
	key_hints = KeyHints.new()
	key_hints.pressed.connect(take_way)
	add_child(key_hints)
	speed_sign = SpeedSign.new()
	add_child(speed_sign)
	menu = MenuBoard.new(front, settings, display)
	menu.credits = _read_texts(CREDITS_FILE, [])
	menu.clicked.connect(sound.play.bind("button"))
	menu.opened_changed.connect(func() -> void:
		sound.is_menu_open = menu.is_open()
		stage.door_choices_on = not menu.is_open()
		_use_size())
	add_child(menu)
	ending = EndingPage.new()
	ending.go_on_pressed.connect(_on_go_on)
	ending.door_pressed.connect(front.to_door)
	add_child(ending)
	move_child(ending, menu.get_index())
	var caption: SoundCaption = SoundCaption.new()
	sound.played.connect(caption.hear)
	add_child(caption)
	loading = LoadingScreen.new()
	add_child(loading)
	resized.connect(func() -> void: speed_sign.stand_at(scene_name))


## A setting changed. It works at once, with no new start.
func _use_setting(key: String) -> void:
	match key:
		"window_mode":
			_use_display(settings.window_mode, settings.resolution)
			if game_window != null:
				game_window.remember()
		"vertical_sync":
			if is_inside_tree() and DisplayServer.get_name() != "headless":
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED
						if settings.vertical_sync else DisplayServer.VSYNC_DISABLED)
		"frame_limit":
			Engine.max_fps = settings.frame_limit
		"light_quality", "scene_move", "less_motion":
			scenes["garage"].refresh()
		"interface_size":
			_use_size()
		"large_text":
			_use_text()
		"hints":
			_show_hints()
			_show_lines()
		"keys":
			KeyMap.use(settings.keys)
			status_bar.refresh()
			_show_lines()
			key_hints.propagate_call("queue_redraw")
			speed_sign.propagate_call("queue_redraw")
		"volumes":
			sound.use_volumes(settings)
		"safe_colors", "no_flashes":
			stage.use_lamps()
		"temperature", "profit_time", "invented_names":
			_is_changed = true
		"language":
			_is_changed = true
			propagate_call("queue_redraw")


func _window_size() -> Vector2i:
	return game_window.size() if game_window != null else Vector2i.ZERO


## Shows a window mode and a size.
func _use_display(mode: String, window_size: Vector2i) -> void:
	if game_window != null:
		game_window.use(mode, window_size)


## The size of the interface at the open place.
func _use_size() -> void:
	if is_inside_tree():
		var place: String = "door" if front.is_at_door() else scene_name
		get_window().content_scale_factor = InterfaceSize.factor(
				settings.interface_size, "clipboard" if menu.is_open() else place)


func _use_text() -> void:
	TextSize.is_large = settings.large_text
	TextSize.fill(PaperTheme.build())
	TextSize.fill((scenes["computer"] as ComputerScene).desktop.theme)
	if is_inside_tree():
		TextSize.fill(get_tree().root.theme)
	propagate_call("queue_redraw")


## The texts of a file. With a damaged file, the game works with no text.
func _read_texts(file: String, empty: Variant = {}) -> Variant:
	var texts: Variant = JSON.parse_string(DataFiles.text(file))
	if typeof(texts) == typeof(empty):
		return texts
	push_warning("The game cannot read %s." % file)
	return empty


func _add_scene(name: String, scene: GameScene) -> void:
	scene.visible = false
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.go_wanted.connect(go)
	scene.told.connect(tell)
	scene.view_changed.connect(_show_lines)
	scene.memory_changed.connect(_remember_texts)
	_place.add_child(scene)
	scenes[name] = scene


## Writes the present step on the paper note on the monitor. It is the only place of the guide.
func _show_lines() -> void:
	if state == null or scene_name.is_empty():
		return
	var was_done: bool = _guide_memory.has("done")
	_is_back = _is_back and clock.index == 0
	guide.refresh(state, clock.index, _guide_memory, _is_back)
	if not settings.hints:
		guide.drop_hint()
	if _guide_memory.has("done") != was_done:
		_remember_texts()
	if not _message.is_empty() and not guide.step in ["breaker", "power", "paused"]:
		guide.say(_message["text"], _message["action"], _message["path"])
	stage.is_waiting = notices.card_count() > 0 and not _is_at_screen()
	var action: String = "" if not guide.path.is_empty() and is_at(guide.path) else guide.action()
	for name: String in ["office", "hall"]:
		(scenes[name] as RackRoomScene).note_text = guide.text()
	var note: Array = [guide.text(), action, guide.can_hide]
	if note != _note:
		_note = note
		stage.set_note(guide.text(), action, guide.can_hide)


func _refresh() -> void:
	_is_changed = false
	if state.breaker_on and not _had_power:
		_is_back = true
	_had_power = state.breaker_on
	scenes[scene_name].refresh()
	if scene_name != "garage":
		scenes["garage"].refresh()
	if scene_name != "workshop":
		# The player sees the bench from the garage too, so a part that is sold goes from it at once.
		scenes["workshop"].refresh()
	_show_lines()


## Each change of the speed ends here, so that the bar and the scenes agree with the clock.
func _sync_clock() -> void:
	status_bar.refresh()
	speed_sign.show_speed(clock.index)
	for scene: GameScene in scenes.values():
		scene.set_clock_speed(clock.speed())
	_show_lines()


## A player who leaves the computer saw the messages that were there for some time. A message
## that leads to the open scene is not necessary any more.
func _clear_old_messages() -> void:
	for index: int in range(notices.card_count() - 1, -1, -1):
		var card: OsNotices.Card = notices.card(index)
		var is_seen: bool = card.age > CARD_SEEN_SECONDS and scene_name != "computer"
		if is_seen or (not card.path.is_empty() and is_at(card.path)):
			notices.dismiss(card)
	if not _message.is_empty() and (_is_at_screen() or is_at(_message["path"])):
		_message = {}


# ---------------------------------------------------------------- what happens

func _on_changed() -> void:
	_is_changed = true
	is_unsaved = true
	_is_newer = true
	if state.breaker_on and not _had_power and clock.index > 0 \
			and state.power_watts() > state.power_limit():
		_on_overload()


## The breaker would trip again in the next hour, before the player can stop a PC.
func _on_overload() -> void:
	if clock.index == 0:
		return
	clock.select(0)
	_sync_clock()
	speed_sign.say("The PCs need too much power. Stop one, and then continue.")


func _on_happened(event: Dictionary) -> void:
	var type: String = event["type"]
	var is_important: bool = IMPORTANT.has(type) or type == "used_fault" or event.get("asks", false) or (type == "pc_fault" and _is_first_fault())
	var values: Dictionary = event
	if type == "copies_here":
		stage.add_servers(event["machine_ids"])
	if type == "goal_done":
		var goal: Dictionary = _goals.get(event["goal"], {})
		values = event.merged({"name": goal.get("name", event["goal"])})
	elif type == "record":
		front.records.add(event["records"], Time.get_date_string_from_system())
		values = event.merged({"name": RecordsPage.name_of(event["records"])})
	elif event.has("site"):
		var room: String = SiteKind.of(event["site"]).title
		values = event.merged({"room": room, "place": "The main breaker of the %s" % room if event.get("rack", 0) == 0
				else "The breaker of rack %d" % event["rack"]})
	elif type.begins_with("contract_"):
		var computer: ComputerScene = scenes["computer"] as ComputerScene
		values = event.merged({"company": computer.contracts.company_of(event["customer"])})
	elif event.has("person"):
		values = event.merged({"person": (scenes["computer"] as ComputerScene).people.person_name(event["person"])}, true)
	var text: String = deck.draw(HALL_TEXTS.get(type, type) if event.get("site") == Site.HALL else type, values, _text_rng)
	_remember_texts()
	if not text.is_empty():
		var note: Array = NOTES.get(type, ["", "", ""])
		var path: String = note[2]
		var action: String = note[1]
		if type == "training_done":
			path += "/%d" % event.get("model_id", 0)
		elif type.begins_with("person_") and not path.is_empty():
			path += "/%s" % Staff.TITLES.find_key(event["job"])
		elif type in ["pc_fault", "used_fault"]:
			path = PowerWords.path(state.find_machine(event["machine_id"]))
		elif event.has("site"):
			path = event["site"]
			action = PowerWords.go_to(path)
		_post(text, is_important, action, path)
		# After a trip, the dark room and the red light say it, and the guide says what to do.
		if not _is_at_screen() and not (note[0] as String).is_empty():
			var words: Dictionary = values.duplicate()
			for key: String in ["name", "machine"]:
				if words.has(key) and type not in ["goal_done", "record"]:
					words[key] = GuideLine.short(str(words[key]))
			_say((note[0] as String).format(words), action, path)
	_wants_save = _wants_save or is_important
	if is_important and clock.index > NORMAL_SPEED:
		clock.select(NORMAL_SPEED)
	if settings.pauses.has(type):
		# The game continues at 1x or slower, because `select` keeps the last speed.
		clock.select(0)
	_sync_clock()


## Counts the dead parts of this game up to `FIRST_FAULTS`. The save has the number.
func _is_first_fault() -> bool:
	var count: int = int(_guide_memory.get("faults", 0))
	if count >= FIRST_FAULTS:
		return false
	_guide_memory["faults"] = count + 1
	return true


## The state keeps the texts that the player saw, so that a save has them.
func _remember_texts() -> void:
	state.text_memory = deck.to_dict()
	for scene: GameScene in scenes.values():
		scene.remember(state.text_memory)
	state.text_memory["guide"] = _guide_memory.duplicate()


func _on_note_pressed() -> void:
	if guide.action().is_empty():
		return
	if guide.step in ["wait", "save"]:
		set_speed(GuideLine.FAST)
	elif not guide.path.is_empty():
		go(guide.path)
	elif clock.index == 0:
		clock.toggle_pause()
		_sync_clock()


## The player shows or hides the line with the present goal. The save has the choice.
func _on_goal_line_chosen(is_on: bool) -> void:
	if is_on:
		_guide_memory.erase("no_goals")
	else:
		_guide_memory["no_goals"] = true
	_remember_texts()
	_show_lines()


func _on_price_chosen() -> void:
	_guide_memory["price"] = true
	_remember_texts()
	_is_changed = true
