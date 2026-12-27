class_name GameSound
extends Node
## All sound of the game: the music, one fan for each PC, and the effects. No other class makes a
## player. It reads the state and listens to its signals, and it never changes the state.
##
## `advance` has all the rules, so a test can call it with no tree. Only a node in the tree has
## players that make a sound.

## An effect started. The name is a key of `EFFECTS`.
signal played(effect: String)

const MUSIC: Array[AudioStream] = [
	preload("res://assets/audio/music/garage_pad.ogg"),
	preload("res://assets/audio/music/garage_bass.ogg"),
	preload("res://assets/audio/music/garage_keys.ogg"),
	preload("res://assets/audio/music/garage_drums.ogg"),
]
const FAN: AudioStream = preload("res://assets/audio/sfx/fan_loop.wav")
## The quiet street in front of the garage door.
const NIGHT: AudioStream = preload("res://assets/audio/sfx/night_loop.ogg")
## The files of each effect. With more than one file, each start takes a different one.
const EFFECTS: Dictionary[String, Array] = {
	"part_place": [
		preload("res://assets/audio/sfx/part_place_1.wav"),
		preload("res://assets/audio/sfx/part_place_2.wav"),
		preload("res://assets/audio/sfx/part_place_3.wav"),
	],
	"part_refuse": [preload("res://assets/audio/sfx/part_refuse.wav")],
	"button": [
		preload("res://assets/audio/sfx/button_1.wav"),
		preload("res://assets/audio/sfx/button_2.wav"),
		preload("res://assets/audio/sfx/button_3.wav"),
	],
	"purchase": [preload("res://assets/audio/sfx/purchase.wav")],
	"pc_start": [preload("res://assets/audio/sfx/pc_start.wav")],
	"breaker_trip": [preload("res://assets/audio/sfx/breaker_trip.wav")],
	"breaker_reset": [preload("res://assets/audio/sfx/breaker_reset.wav")],
	"training_done": [preload("res://assets/audio/sfx/training_done.wav")],
	"money": [
		preload("res://assets/audio/sfx/money_1.wav"),
		preload("res://assets/audio/sfx/money_2.wav"),
		preload("res://assets/audio/sfx/money_3.wav"),
	],
	"door_open": [preload("res://assets/audio/sfx/door_open.wav")],
	"door_close": [preload("res://assets/audio/sfx/door_close.wav")],
}
## The shortest real time between two starts of an effect. The speed of the game changes nothing.
const GAPS: Dictionary[String, float] = {
	"part_place": 0.08, "part_refuse": 0.25, "button": 0.05, "purchase": 0.3, "pc_start": 1.0,
	"breaker_trip": 0.0, "breaker_reset": 0.0, "training_done": 3.0, "money": 0.25,
	"door_open": 0.0, "door_close": 0.0,
}
## The income of each day makes one sound. At a high speed, these sounds have this space.
const INCOME_GAP: float = 2.5
## The players for the effects. The oldest effect stops if all of them work.
const VOICES: int = 10

## The pitch of a fan. Each PC has its own one, and two neighbors are not almost equal.
const PITCHES: Array[float] = [1.0, 0.85, 1.1, 0.95, 1.2, 0.9, 1.15, 1.05]
## The fans in the file of a new PC go down after this time, and then its loop starts.
const START_SECONDS: float = 3.4
## The power is back after this part of the sound of the lever.
const RESET_SECONDS: float = 1.1
const FAN_FADE: float = 1.2
## The gain of the hum at each place.
const NEAR: Dictionary[String, float] = {
	"computer": 0.35, "workshop": 0.5, "garage": 0.75, "rack": 1.0, "office": 0.85, "hall": 0.85,
}
## The gain of the music while the menu is open.
const MENU_MUSIC: float = 0.4
const MOVE_SECONDS: float = 0.8
## The night comes and the garage goes, or back, in this time.
const DOOR_SECONDS: float = 1.2
## The end of the sound of the door after the player skips its move. A hard stop makes a click.
const CUT_SECONDS: float = 0.08

const BUSES: Dictionary[String, String] = {
	"master": "Master", "music": "Music", "effects": "Effects", "machines": "Machines",
}
const SILENT_DB: float = -80.0

var layers: MusicLayers = MusicLayers.new()
## The place of the player, a key of `NEAR`.
var place: String = "computer"
## The place of the company where the player is. Only its PCs and its breakers make a sound.
var site_id: String = Site.GARAGE:
	set(value):
		if site_id == value:
			return
		site_id = value
		if _state != null:
			_look_at_power()
			_wait = 0.0
			if not _had_power:
				_stop_loops()
var is_menu_open: bool = false
## True if the player stands in front of the garage door. The music and the fans are not there.
var is_outside: bool = false

var _state: GameState
var _had_power: bool = true
## True while the street gives the office no power, at the last look.
var _was_cut: bool = false
## The number of the racks whose own breaker is off, at the last look.
var _racks_off: int = 0
var _hour: int = 0
var _cash: float = 0.0
var _orders: int = 0
var _items: int = 0
## The number in `PITCHES` of each PC that the sound knows, by the id of the PC.
var _pitch_of: Dictionary[int, int] = {}
## The real seconds until the fan of a PC starts, by the id of the PC.
var _delays: Dictionary[int, float] = {}
## The gain of each fan that turns, by the id of the PC.
var _fans: Dictionary[int, float] = {}
var _near: float = 0.0
var _menu: float = 1.0
## 1 in front of the door, and 0 in the garage.
var _night: float = 0.0
## The real seconds until the sound of the door is quiet, or -1.
var _cut_left: float = -1.0
var _wait: float = 0.0
var _seconds: float = 0.0
## The time of the last start of each effect, and the file that it had.
var _last: Dictionary[String, float] = {}
var _last_file: Dictionary[String, int] = {}
var _last_income: float = -INF
var _has_income: bool = false

var _music: AudioStreamPlayer
var _mix: AudioStreamSynchronized
var _night_player: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _started: Array[float] = []
var _fan_players: Dictionary[int, AudioStreamPlayer] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	name = "Sound"
	# The player of the music has all layers, so they have the same time at each sample.
	_mix = AudioStreamSynchronized.new()
	_mix.stream_count = MUSIC.size()
	for index: int in MUSIC.size():
		_mix.set_sync_stream(index, MUSIC[index])
		_mix.set_sync_stream_volume(index, SILENT_DB)
	_music = _make_player("Music")
	_music.stream = _mix
	_night_player = _make_player("Effects")
	_night_player.stream = NIGHT
	for index: int in VOICES:
		_voices.append(_make_player("Effects"))
		_started.append(-INF)


func _make_player(bus: String) -> AudioStreamPlayer:
	var made: AudioStreamPlayer = AudioStreamPlayer.new()
	made.bus = bus
	add_child(made)
	return made


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node)
	_stop_all()
	_music.stop()
	_night_player.stop()


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			var settings: GameSettings = GameSettings.active
			AudioServer.set_bus_mute(0, settings != null and settings.mute_in_background)
		NOTIFICATION_APPLICATION_FOCUS_IN:
			AudioServer.set_bus_mute(0, false)


## Follows a game, a new one or one from a save. Nothing of the last game goes on.
func bind(state: GameState) -> void:
	if _state != null:
		_state.changed.disconnect(_on_changed)
		_state.happened.disconnect(_on_happened)
	_state = state
	_state.changed.connect(_on_changed)
	_state.happened.connect(_on_happened)
	_stop_all()
	_pitch_of.clear()
	for machine: Machine in _state.machines:
		_know(machine.id)
	_look_at_power()
	_has_income = false
	_wait = 0.0
	_look()


## Uses the volumes of the settings. 1 is the level of the files, and 0 is off.
func use_volumes(settings: GameSettings) -> void:
	for kind: String in BUSES:
		var bus: int = AudioServer.get_bus_index(BUSES[kind])
		if bus < 0:
			continue
		var volume: float = settings.volumes[kind]
		AudioServer.set_bus_mute(bus, volume <= 0.0)
		# The square follows the ear better than a straight line.
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume * volume, 0.0001)))


# ---------------------------------------------------------------- the effects

## Starts an effect, if the last one was not a moment ago. True if it started.
func play(effect: String) -> bool:
	if _seconds - _last.get(effect, -INF) < GAPS[effect]:
		return false
	_last[effect] = _seconds
	var files: Array = EFFECTS[effect]
	var file: int = _rng.randi_range(0, files.size() - 1)
	if file == _last_file.get(effect, -1):
		file = (file + 1) % files.size()
	_last_file[effect] = file
	if is_inside_tree():
		var voice: int = _free_voice()
		_started[voice] = _seconds
		_voices[voice].stream = files[file]
		_voices[voice].volume_db = 0.0
		_voices[voice].play()
	played.emit(effect)
	return true


## Ends the sound of the door in a very short time, after the player ended its move.
func cut_door() -> void:
	_cut_left = CUT_SECONDS


## The program starts at the door, so the night is there from the first moment.
func start_outside() -> void:
	is_outside = true
	_night = 1.0


## The level of the night, from 0 to 1.
func night_level() -> float:
	return _night


func _fade_door(delta: float) -> void:
	if _cut_left < 0.0:
		return
	_cut_left -= delta
	for voice: AudioStreamPlayer in _voices:
		if voice.playing and (EFFECTS["door_open"].has(voice.stream) or EFFECTS["door_close"].has(voice.stream)):
			voice.volume_db = _db(maxf(_cut_left, 0.0) / CUT_SECONDS)
			if _cut_left <= 0.0:
				voice.stop()


func _mix_night() -> void:
	if not is_inside_tree():
		return
	_night_player.volume_db = _db(_night)
	if _night > 0.0 and not _night_player.playing:
		_night_player.play()
	elif _night <= 0.0 and _night_player.playing:
		_night_player.stop()


func _free_voice() -> int:
	var oldest: int = 0
	for index: int in _voices.size():
		if not _voices[index].playing:
			return index
		if _started[index] < _started[oldest]:
			oldest = index
	return oldest


## Each button of the system and of the paper has the same click. A PC in the rack is no button.
func _on_node(node: Node) -> void:
	var button: BaseButton = node as BaseButton
	if button != null:
		if not node is RackScene.RackSpot and not button.pressed.is_connected(_click):
			button.pressed.connect(_click)
	elif node is TabBar and not (node as TabBar).tab_clicked.is_connected(_on_tab):
		(node as TabBar).tab_clicked.connect(_on_tab)


func _click() -> void:
	play("button")


func _on_tab(_tab: int) -> void:
	_click()


# ---------------------------------------------------------------- the state

## It comes up to 240 times in a second, so it only compares numbers.
func _on_changed() -> void:
	var had_power: bool = _had_power
	var was_cut: bool = _was_cut
	var racks_off: int = _racks_off
	_look_at_power()
	if _had_power and not had_power:
		if was_cut:
			_wait = 0.0
		else:
			_reset()
	elif had_power and not _had_power:
		_trip()
	elif _racks_off != racks_off:
		play("breaker_trip" if _racks_off > racks_off else "breaker_reset")
	if _state.orders.size() > _orders or _state.items.size() > _items:
		play("purchase")
	if _state.hour == _hour:
		if _state.cash > _cash:
			# The player sold something, or a customer paid.
			play("money")
	elif _state.hour % 24 == 0 and _state.income_per_hour + _state.rent_per_hour() + _state.api_money_per_hour() > 0.0:
		_has_income = true
	_look()


func _look_at_power() -> void:
	_had_power = _state.has_light(site_id)
	var site: Site = _state.find_site(site_id)
	_was_cut = site != null and site.is_cut()
	_racks_off = 0 if site == null else site.racks.filter(
			func(rack: Site.Rack) -> bool: return not rack.breaker_on).size()


func _look() -> void:
	_hour = _state.hour
	_cash = _state.cash
	_orders = _state.orders.size()
	_items = _state.items.size()


func _on_happened(event: Dictionary) -> void:
	if event["type"] == "training_done":
		play("training_done")


## The music and each fan stop at the same moment as the click.
func _trip() -> void:
	_stop_all()
	_has_income = false
	play("breaker_trip")


func _reset() -> void:
	_wait = RESET_SECONDS
	play("breaker_reset")


## No loop and no effect goes on.
func _stop_all() -> void:
	_stop_loops()
	for voice: AudioStreamPlayer in _voices:
		voice.stop()


## The music keeps its place in the piece.
func _stop_loops() -> void:
	layers.silence()
	_mix_layers()
	_music.stream_paused = true
	_fans.clear()
	_delays.clear()
	for id: int in _fan_players:
		_fan_players[id].stop()
		_fan_players[id].queue_free()
	_fan_players.clear()


# ---------------------------------------------------------------- each frame

## Moves the fades by real time. The speed of the game changes nothing here.
func advance(delta: float) -> void:
	_seconds += delta
	_night = move_toward(_night, 1.0 if is_outside else 0.0, delta / DOOR_SECONDS)
	_mix_night()
	_fade_door(delta)
	if _state == null:
		return
	if _night >= 1.0:
		if has_music() or not _fans.is_empty():
			_stop_loops()
		return
	_near = move_toward(_near, NEAR[place], delta / MOVE_SECONDS)
	_menu = move_toward(_menu, MENU_MUSIC if is_menu_open else 1.0, delta / MOVE_SECONDS)
	if _has_income and _seconds - _last_income >= INCOME_GAP:
		_last_income = _seconds
		play("money")
	_has_income = false
	if not _had_power:
		if site_id != Site.GARAGE:
			# A UPS holds the PCs of its rack.
			_turn_fans(delta)
		return
	_wait -= delta
	if _wait > 0.0:
		return
	layers.choose(_state.net_per_second())
	layers.advance(delta)
	_mix_layers()
	_turn_fans(delta)


## True while the music plays.
func has_music() -> bool:
	return layers.levels[0] > 0.0


## The ids of the PCs whose fan makes a sound.
func fan_ids() -> Array[int]:
	var ids: Array[int] = _fans.keys()
	ids.sort()
	return ids


func pitch_of(id: int) -> float:
	return PITCHES[_pitch_of[id]]


## The gain of one fan. More fans are louder together, but each one gets weaker, so that eight
## fans are 4.5 dB above one fan and not 9 dB.
func fan_gain(id: int) -> float:
	return _fans[id] * _near * (1.0 - _night) / pow(maxf(float(_fans.size()), 1.0), 0.25)


## The number of players that play a loop now, for a test.
func loop_count() -> int:
	return _fan_players.values().filter(
			func(player: AudioStreamPlayer) -> bool: return player.playing).size()


func _mix_layers() -> void:
	for index: int in layers.levels.size():
		_mix.set_sync_stream_volume(index, _db(layers.levels[index]))
	_music.volume_db = _db(_menu * (1.0 - _night))
	if not is_inside_tree() or not has_music():
		return
	_music.stream_paused = false
	if not _music.playing:
		_music.play()


func _turn_fans(delta: float) -> void:
	var on: Dictionary[int, bool] = {}
	for machine: Machine in _state.machines_in(site_id):
		if not _pitch_of.has(machine.id):
			# The player assembled it a moment ago.
			_know(machine.id)
			_delays[machine.id] = START_SECONDS
			play("pc_start")
		if _delays.has(machine.id):
			_delays[machine.id] -= delta
			if _delays[machine.id] > 0.0:
				continue
			_delays.erase(machine.id)
		if machine.is_on:
			on[machine.id] = true
			_fans[machine.id] = move_toward(_fans.get(machine.id, 0.0), 1.0, delta / FAN_FADE)
	for id: int in _fans.keys():
		if not on.has(id):
			_fans[id] = move_toward(_fans[id], 0.0, delta / FAN_FADE)
			if _fans[id] <= 0.0:
				_fans.erase(id)
	for id: int in _pitch_of.keys():
		if not _fans.has(id) and _state.find_machine(id) == null:
			_pitch_of.erase(id)
			_delays.erase(id)
	if is_inside_tree():
		_play_fans()


func _play_fans() -> void:
	for id: int in _fan_players.keys():
		if not _fans.has(id):
			_fan_players[id].stop()
			_fan_players[id].queue_free()
			_fan_players.erase(id)
	for id: int in _fans:
		if not _fan_players.has(id):
			var made: AudioStreamPlayer = _make_player("Machines")
			made.stream = FAN
			made.pitch_scale = pitch_of(id)
			made.volume_db = SILENT_DB
			_fan_players[id] = made
			# Each fan starts at a different place of the file, so that two fans are not one.
			made.play(_rng.randf_range(0.0, FAN.get_length() * 0.9))
		_fan_players[id].volume_db = _db(fan_gain(id))


## Gives a PC the first pitch that no other PC has.
func _know(id: int) -> void:
	for index: int in PITCHES.size():
		if not _pitch_of.values().has(index):
			_pitch_of[id] = index
			return
	_pitch_of[id] = id % PITCHES.size()


static func _db(gain: float) -> float:
	return linear_to_db(gain) if gain > 0.0001 else SILENT_DB
