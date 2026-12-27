extends TestCase
## The rules of the sound: the layers of the music, the fans, the trip, the effects, and the
## volumes. Each test makes its own state, and no test needs a tree.

const TYPES: Array[String] = ["case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu"]
const STEP: float = 0.1

var _heard: Array[String] = []


func _state(count: int) -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in TYPES:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	var state: GameState = GameState.create(catalog, 1)
	for index: int in count:
		_add(state)
	return state


func _add(state: GameState) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in TYPES:
		state.inventory.append(type)
		build.place(state.catalog.find(type))
	equal(state.assemble(build, "Rig"), "", "a PC")
	return state.machines[-1]


func _sound(state: GameState) -> GameSound:
	var sound: GameSound = GameSound.new()
	_heard = []
	sound.played.connect(func(effect: String) -> void: _heard.append(effect))
	sound.bind(state)
	return sound


func _wait(sound: GameSound, seconds: float) -> void:
	for step: int in roundi(seconds / STEP):
		sound.advance(STEP)


func _count(effect: String) -> int:
	return _heard.count(effect)


# ---------------------------------------------------------------- the music

func test_each_layer_comes_in_at_its_limit() -> void:
	var layers: MusicLayers = MusicLayers.new()
	for pair: Array in [[-9.0, ["pad"]], [0.49, ["pad"]], [0.5, ["pad", "bass"]],
			[1.99, ["pad", "bass"]], [2.0, ["pad", "bass", "keys"]], [4.99, ["pad", "bass", "keys"]],
			[5.0, ["pad", "bass", "keys", "drums"]], [900.0, ["pad", "bass", "keys", "drums"]]]:
		layers.choose(pair[0])
		var want: Array[String] = []
		want.assign(pair[1])
		equal(layers.names(), want, "%.2f dollars each second" % pair[0])


func test_a_small_swing_does_not_switch_a_layer() -> void:
	var layers: MusicLayers = MusicLayers.new()
	layers.choose(2.0)
	for rate: float in [1.9, 2.1, 1.5, 2.0, 1.21]:
		layers.choose(rate)
		check(layers.names().has("keys"), "the keys stay at %.2f" % rate)
	layers.choose(1.1)
	check(not layers.names().has("keys"), "they go out far below the limit")
	layers.choose(1.9)
	check(not layers.names().has("keys"), "and they stay out until the limit")
	check(layers.names().has("bass"), "the bass has its own limit")


func test_a_layer_fades_slowly() -> void:
	var layers: MusicLayers = MusicLayers.new()
	layers.choose(100.0)
	layers.advance(MusicLayers.FADE / 2.0)
	near(layers.levels[3], 0.5, 0.001, "half of the fade")
	layers.advance(MusicLayers.FADE)
	equal(layers.levels, [1.0, 1.0, 1.0, 1.0] as Array[float], "each layer has the level of its file")
	layers.choose(-1.0)
	layers.advance(MusicLayers.FADE / 2.0)
	equal([layers.levels[0], layers.levels[1]], [1.0, 0.5], "the pad stays, and the bass goes slowly")


func test_the_music_plays_in_a_pause_and_in_the_menu() -> void:
	var sound: GameSound = _sound(_state(0))
	_wait(sound, 7.0)
	equal(sound.layers.levels[0], 1.0, "the pad plays while no hour comes")
	near(sound._menu, 1.0, 0.001, "at its full level")
	sound.is_menu_open = true
	_wait(sound, 2.0)
	near(sound._menu, GameSound.MENU_MUSIC, 0.001, "the menu makes it quieter")
	equal(sound.layers.levels[0], 1.0, "but it goes on")
	sound.free()


# ---------------------------------------------------------------- the fans

func test_one_fan_for_each_pc_that_is_on() -> void:
	var state: GameState = _state(3)
	var sound: GameSound = _sound(state)
	_wait(sound, 2.0)
	var ids: Array[int] = []
	ids.assign(state.machines.map(func(machine: Machine) -> int: return machine.id))
	equal(sound.fan_ids(), ids, "three fans, and they start at once")
	equal(_count("pc_start"), 0, "a PC of a save is not new")
	state.machines[1].is_on = false
	_wait(sound, 2.0)
	equal(sound.fan_ids(), [ids[0], ids[2]] as Array[int], "a PC that is off is quiet")
	sound.free()


func test_each_fan_keeps_its_own_pitch() -> void:
	var state: GameState = _state(GameState.MAX_MACHINES)
	var sound: GameSound = _sound(state)
	var pitches: Dictionary[int, float] = {}
	for machine: Machine in state.machines:
		var pitch: float = sound.pitch_of(machine.id)
		check(pitch >= 0.85 and pitch <= 1.2, "the pitch %.2f" % pitch)
		check(not pitches.values().has(pitch), "no other PC has the pitch %.2f" % pitch)
		pitches[machine.id] = pitch
	var gone: int = state.machines[2].id
	equal(state.sell_machine(gone), "", "one PC goes")
	_wait(sound, 2.0)
	check(not sound.fan_ids().has(gone), "its fan is quiet")
	for machine: Machine in state.machines:
		equal(sound.pitch_of(machine.id), pitches[machine.id], "the others keep their pitch")
	sound.free()


func test_the_hum_grows_but_not_too_much() -> void:
	var power: Array[float] = []
	for count: int in [1, 4, 8]:
		var state: GameState = _state(count)
		var sound: GameSound = _sound(state)
		sound.place = "rack"
		_wait(sound, 3.0)
		var sum: float = 0.0
		for id: int in sound.fan_ids():
			sum += pow(sound.fan_gain(id), 2.0)
		power.append(sum)
		if count == 8:
			var at_rack: float = sound.fan_gain(state.machines[0].id)
			sound.place = "computer"
			_wait(sound, 2.0)
			check(sound.fan_gain(state.machines[0].id) < at_rack * 0.5, "the PC is far from the rack")
		sound.free()
	check(power[0] < power[1] and power[1] < power[2], "more fans are louder")
	check(linear_to_db(sqrt(power[2] / power[0])) < 5.0, "eight fans are less than 5 dB louder than one")


func test_a_new_pc_starts_and_then_its_fan_goes_on() -> void:
	var state: GameState = _state(1)
	var sound: GameSound = _sound(state)
	_wait(sound, 2.0)
	var machine: Machine = _add(state)
	_wait(sound, 3.2)
	equal(_count("pc_start"), 1, "the sound of the start")
	check(not sound.fan_ids().has(machine.id), "the file has its fans for now")
	_wait(sound, 0.4)
	check(sound.fan_ids().has(machine.id), "the loop starts at 3.4 seconds")
	equal(state.serve(machine.id) == "", false, "there is no model")
	_wait(sound, 5.0)
	equal(_count("pc_start"), 1, "only one time")
	sound.free()


# ---------------------------------------------------------------- the breaker

func test_a_trip_is_silence_until_the_reset() -> void:
	var state: GameState = _state(2)
	for machine: Machine in state.machines:
		machine.load_watts = 5000.0
		machine.supply_watts = 9000.0
	var sound: GameSound = _sound(state)
	_wait(sound, 7.0)
	check(sound.has_music() and sound.fan_ids().size() == 2, "music and fans")
	for machine: Machine in state.machines:
		equal(state.rent_out(machine.id), "", "too much work")
	state.step_hour()
	check(not state.breaker_on, "the breaker trips")
	equal(_heard[-1], "breaker_trip", "the click")
	check(not sound.has_music() and sound.fan_ids().is_empty(), "all is quiet in the same moment")
	_wait(sound, 30.0)
	check(not sound.has_music() and sound.fan_ids().is_empty(), "and it stays quiet")
	equal(_count("breaker_trip"), 1, "one click")
	state.machines[1].job = Machine.Job.IDLE
	equal(state.reset_breaker(), "", "the reset")
	equal(_heard[-1], "breaker_reset", "the lever")
	check(sound.fan_ids().is_empty(), "the lever comes first")
	_wait(sound, 10.0)
	check(sound.has_music() and sound.fan_ids().size() == 2, "then all comes back")
	equal(_count("pc_start"), 0, "a reset is not the first start")
	sound.free()


func test_a_save_with_the_breaker_off_is_quiet() -> void:
	var state: GameState = _state(2)
	state.breaker_on = false
	var sound: GameSound = _sound(state)
	_wait(sound, 10.0)
	check(not sound.has_music() and sound.fan_ids().is_empty(), "no loop")
	equal(_heard, [] as Array[String], "and no click")
	sound.free()


func _office(count: int) -> GameState:
	var state: GameState = _state(1)
	state.catalog.add(TestParts.rack_case())
	state.open_office()
	for index: int in count:
		var build: PcBuild = PcBuild.new()
		for id: String in TestParts.ids(Site.OFFICE):
			state.inventory.append(id)
			build.place(state.catalog.find(id))
		equal(state.assemble(build, "Rack PC"), "", "a PC in the office")
	return state


func test_only_the_room_of_the_player_makes_a_sound() -> void:
	var state: GameState = _office(3)
	var sound: GameSound = _sound(state)
	_wait(sound, 3.0)
	equal(sound.fan_ids(), [state.machines[0].id] as Array[int], "the PC of the garage")
	sound.site_id = Site.OFFICE
	_wait(sound, 3.0)
	equal(sound.fan_ids().size(), 3, "the PCs of the office")
	_heard = []
	state.breaker_on = false
	state.changed.emit()
	_wait(sound, 1.0)
	equal([_heard.size(), sound.fan_ids().size()], [0, 3], "the breaker of the garage is far away")
	sound.site_id = Site.GARAGE
	_wait(sound, 1.0)
	equal([sound.fan_ids().size(), sound.has_music()], [0, false], "and the garage is quiet")
	sound.free()


func test_each_breaker_of_the_office_has_its_click() -> void:
	var state: GameState = _office(2)
	var office: Site = state.find_site(Site.OFFICE)
	var sound: GameSound = _sound(state)
	sound.site_id = Site.OFFICE
	_wait(sound, 3.0)
	office.racks[0].breaker_on = false
	state.changed.emit()
	equal([_count("breaker_trip"), sound.has_music()], [1, true], "the breaker of a rack, and the music goes on")
	_wait(sound, 3.0)
	equal(state.reset_breaker(Site.OFFICE, 1), "", "the reset")
	equal(_count("breaker_reset"), 1, "its click")
	_wait(sound, 3.0)
	office.breaker_on = false
	state.changed.emit()
	equal([_count("breaker_trip"), sound.has_music()], [2, false], "the main breaker stops all")
	sound.free()


func test_a_ups_holds_the_fans_in_a_power_cut() -> void:
	var state: GameState = _office(2)
	var office: Site = state.find_site(Site.OFFICE)
	var sound: GameSound = _sound(state)
	sound.site_id = Site.OFFICE
	_wait(sound, 3.0)
	office.cut_until = 99
	office.racks[0].has_ups = true
	office.racks[0].ups_wh = Site.UPS_WH
	state.changed.emit()
	_wait(sound, 3.0)
	equal([sound.has_music(), sound.fan_ids().size()], [false, 2], "no music, but the PCs work")
	office.cut_until = 0
	state.changed.emit()
	_wait(sound, 1.0)
	equal([_count("breaker_reset"), sound.has_music()], [0, true], "the power comes back with no lever")
	sound.free()


func test_a_new_game_has_no_old_loop() -> void:
	var old: GameState = _state(4)
	var sound: GameSound = _sound(old)
	_wait(sound, 3.0)
	equal(sound.fan_ids().size(), 4, "four fans")
	var fresh: GameState = _state(0)
	sound.bind(fresh)
	equal(sound.fan_ids().size(), 0, "the fans of the old game stop at once")
	_wait(sound, 3.0)
	equal(sound.fan_ids().size(), 0, "and no new one starts")
	_heard.clear()
	old.breaker_on = false
	old.changed.emit()
	equal(_heard, [] as Array[String], "the old game makes no sound")
	check(sound.has_music(), "the music of the new game plays")
	sound.free()


# ---------------------------------------------------------------- the effects

func test_a_purchase_and_a_sale_have_their_sounds() -> void:
	var state: GameState = _state(0)
	var sound: GameSound = _sound(state)
	equal(state.buy("gpu"), "", "a part")
	equal(_heard, ["purchase"] as Array[String], "one purchase")
	_wait(sound, 1.0)
	while not state.orders.is_empty():
		state.step_hour()
	equal(_heard, ["purchase"] as Array[String], "a delivery is no purchase")
	equal(state.sell_part("gpu"), "", "a sale")
	equal(_heard, ["purchase", "money"] as Array[String], "the money")
	_wait(sound, 1.0)
	equal(state.buy_item(state.item_catalog.all()[0].id), "", "an item of the store")
	equal(_heard[-1], "purchase", "the same sound")
	sound.free()


func test_no_effect_repeats_too_fast() -> void:
	var sound: GameSound = _sound(_state(0))
	for step: int in 1000:
		sound.play("money")
		sound.play("button")
		sound.advance(0.01)
	check(_count("money") >= 30 and _count("money") <= 41, "four each second: %d in 10 s" % _count("money"))
	check(_count("button") <= 201, "the buttons: %d in 10 s" % _count("button"))
	sound.free()


func test_the_income_makes_few_sounds_at_100x() -> void:
	var state: GameState = _state(1)
	state.machines[0].job = Machine.Job.RENT
	var sound: GameSound = _sound(state)
	for frame: int in 600:
		for hour: int in 4:
			state.step_hour()
		sound.advance(1.0 / 60.0)
	check(state.rent_per_hour() > 0.0, "the card earns money")
	check(_count("money") >= 3 and _count("money") <= 5, "10 s with 100 days: %d sounds" % _count("money"))
	sound.free()


func test_one_effect_takes_a_different_file_each_time() -> void:
	var sound: GameSound = _sound(_state(0))
	var last: int = -1
	for time: int in 20:
		sound.advance(1.0)
		sound.play("button")
		check(sound._last_file["button"] != last, "not the same click again")
		last = sound._last_file["button"]
	sound.free()


func test_a_training_ends_with_one_sound() -> void:
	var state: GameState = _state(1)
	var sound: GameSound = _sound(state)
	state.happened.emit({"type": "training_done", "name": "Kevin", "quality": 10, "model_id": 1, "hour": 1})
	equal(_count("training_done"), 1, "the four notes")
	sound.free()


# ---------------------------------------------------------------- the volumes

func test_the_buses_and_the_limiter_exist() -> void:
	for kind: String in GameSound.BUSES:
		var bus: int = AudioServer.get_bus_index(GameSound.BUSES[kind])
		if kind == "master":
			equal(bus, 0, "the main one")
			continue
		check(bus > 0, "the bus of %s" % kind)
		equal(String(AudioServer.get_bus_send(bus)), "Master", "it goes to the main one")
	check(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "the limiter")


func test_the_volumes_stay_after_a_restart() -> void:
	var folder: String = OS.get_user_data_dir().path_join("test_settings_sound")
	var settings: GameSettings = GameSettings.open(folder)
	equal(settings.volumes, {"master": 1.0, "music": 1.0, "effects": 1.0, "machines": 1.0} as Dictionary[String, float],
			"each one is full at the start")
	check(not settings.mute_in_background, "the sound goes on in the background")
	settings.volumes["music"] = 0.5
	settings.volumes["machines"] = 0.0
	settings.mute_in_background = true
	settings.save()
	settings = GameSettings.open(folder)
	equal(settings.volumes, {"master": 1.0, "music": 0.5, "effects": 1.0, "machines": 0.0} as Dictionary[String, float], "they stay")
	check(settings.mute_in_background, "this too")
	var sound: GameSound = GameSound.new()
	sound.use_volumes(settings)
	near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.25), 0.01, "the bus of the music")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Machines")), "0 is off")
	settings.volumes["machines"] = 1.0
	settings.volumes["music"] = 1.0
	sound.use_volumes(settings)
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Machines")), "and on again")
	sound.free()
	DirAccess.remove_absolute(folder.path_join(GameSettings.FILE))
	DirAccess.remove_absolute(folder)
	GameSettings.active = null


func test_the_window_in_the_background_can_be_quiet() -> void:
	var settings: GameSettings = GameSettings.new()
	GameSettings.active = settings
	var sound: GameSound = GameSound.new()
	sound.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not AudioServer.is_bus_mute(0), "the sound goes on")
	settings.mute_in_background = true
	sound.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(AudioServer.is_bus_mute(0), "no sound")
	sound.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not AudioServer.is_bus_mute(0), "the player is back")
	sound.free()
	GameSettings.active = null


# ---------------------------------------------------------------- the door

func test_the_garage_is_quiet_in_front_of_the_door() -> void:
	var sound: GameSound = _sound(_state(2))
	_wait(sound, 6.0)
	check(sound.has_music() and sound.fan_ids().size() == 2, "the garage has its sounds")
	equal(sound.night_level(), 0.0, "and no night")
	sound.is_outside = true
	var gain: float = sound.fan_gain(sound.fan_ids()[0])
	_wait(sound, 0.4)
	check(sound.night_level() > 0.0 and sound.night_level() < 1.0, "the night fades in")
	check(sound.fan_gain(sound.fan_ids()[0]) < gain, "while the fans go")
	_wait(sound, 1.2)
	equal([sound.night_level(), sound.has_music(), sound.fan_ids().size()], [1.0, false, 0], "only the night")
	sound.is_outside = false
	_wait(sound, 6.0)
	equal([sound.night_level(), sound.has_music(), sound.fan_ids().size()], [0.0, true, 2], "the garage is back")
	sound.free()


func test_a_start_at_the_door_has_the_night_at_once() -> void:
	var sound: GameSound = _sound(_state(1))
	sound.start_outside()
	sound.advance(STEP)
	equal([sound.night_level(), sound.has_music(), sound.fan_ids().size()], [1.0, false, 0], "no part of the garage")
	sound.free()
