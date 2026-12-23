extends TestCase
## The rules of the sound.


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


func test_the_buses_and_the_limiter_exist() -> void:
	for name: String in ["Music", "Effects", "Machines"]:
		var bus: int = AudioServer.get_bus_index(name)
		check(bus > 0, "the bus %s" % name)
		equal(String(AudioServer.get_bus_send(bus)), "Master", "it goes to the main one")
	check(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "the limiter")


func test_the_volumes_stay_after_a_restart() -> void:
	var folder: String = OS.get_user_data_dir().path_join("test_settings_sound")
	var settings: GameSettings = GameSettings.open(folder)
	equal(settings.volumes, {"music": 1.0, "effects": 1.0, "machines": 1.0} as Dictionary[String, float],
			"each one is full at the start")
	check(not settings.mute_in_background, "the sound goes on in the background")
	settings.volumes["music"] = 0.5
	settings.volumes["machines"] = 0.0
	settings.mute_in_background = true
	settings.save()
	settings = GameSettings.open(folder)
	equal(settings.volumes, {"music": 0.5, "effects": 1.0, "machines": 0.0} as Dictionary[String, float], "they stay")
	check(settings.mute_in_background, "this too")
	DirAccess.remove_absolute(folder.path_join(GameSettings.FILE))
	DirAccess.remove_absolute(folder)
	GameSettings.active = null
