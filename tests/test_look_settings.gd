extends TestCase
## The settings for units, invented names, colors, flashes, and captions.


func test_a_temperature_has_two_units() -> void:
	equal([Units.heat(84.0), Units.heat(20.5, 1), Units.heat_step(1.5)], ["84 °C", "20.5 °C", "1.5 °C"], "Celsius")
	Units.is_fahrenheit = true
	equal([Units.heat(100.0), Units.heat(20.0), Units.heat_step(10.0)], ["212 °F", "68 °F", "18.0 °F"], "Fahrenheit")
	Units.is_fahrenheit = false


func test_a_part_can_have_an_invented_name() -> void:
	var part: Part = TestParts.make("gpu", {"name": "GeForce RTX 3090 Triple Fan"})
	PartNames.is_invented = true
	var shown: String = part.name
	var copied: Part = part.copy("used")
	var text: String = PartNames.in_text("Your GeForce cards")
	PartNames.is_invented = false
	check(not shown.contains("GeForce") and shown.contains("3090"), shown)
	check(not text.contains("GeForce"), text)
	equal([part.name, copied.name, part.real_name], [part.real_name, part.real_name, part.real_name], "the real name is still there")


func test_the_steady_lights_do_not_flash() -> void:
	LampLook.is_steady = true
	for light: String in ["hot", "serve", "out", "rent"]:
		for step: int in 40:
			equal(GarageRoom.rhythm(light, float(step) * 0.07), 1.0, light)
	LampLook.is_steady = false
	var levels: Array = range(40).map(func(step: int) -> float: return GarageRoom.rhythm("hot", float(step) * 0.07))
	check(levels.min() < 0.5, "the usual light flashes")


func test_the_safe_lights_differ_with_no_red_and_green() -> void:
	LampLook.is_safe = true
	var found: Array[Color] = []
	for show: HallWorld.Show in [HallWorld.Show.SERVE, HallWorld.Show.TRAIN, HallWorld.Show.RENT, HallWorld.Show.BAD]:
		found.append(HallWorld.color_of(show))
	LampLook.is_safe = false
	for one: Color in found:
		check(one.b > 0.6 or one.r > 0.9, "no green light: %s" % one)
		for other: Color in found:
			check(one == other or absf(one.get_luminance() - other.get_luminance()) > 0.05, "%s and %s" % [one, other])


func test_a_caption_shows_for_an_important_sound() -> void:
	var settings: GameSettings = GameSettings.new()
	var before: GameSettings = GameSettings.active
	GameSettings.active = settings
	var caption: SoundCaption = SoundCaption.new()
	caption.hear("breaker_trip")
	check(not caption.visible, "the setting is off")
	settings.captions = true
	caption.hear("button")
	check(not caption.visible, "a click is not important")
	caption.hear("breaker_trip")
	check(caption.visible and caption.text.contains("breaker"), caption.text)
	caption._process(SoundCaption.SECONDS + 0.1)
	check(not caption.visible, "it goes away")
	for effect: String in SoundCaption.WORDS:
		check(GameSound.EFFECTS.has(effect), effect)
	caption.free()
	GameSettings.active = before


func test_a_choice_reaches_the_classes_at_once() -> void:
	var before: GameSettings = GameSettings.active
	var settings: GameSettings = GameSettings.new()
	settings.choose("temperature", "fahrenheit")
	settings.choose("safe_colors", true)
	check(Units.is_fahrenheit and LampLook.is_safe, "on")
	settings.choose("temperature", "celsius")
	settings.choose("safe_colors", false)
	check(not Units.is_fahrenheit and not LampLook.is_safe, "off")
	GameSettings.active = before
