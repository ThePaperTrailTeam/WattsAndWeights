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


func test_a_choice_reaches_the_classes_at_once() -> void:
	var before: GameSettings = GameSettings.active
	var settings: GameSettings = GameSettings.new()
	settings.choose("temperature", "fahrenheit")
	check(Units.is_fahrenheit, "on")
	settings.choose("temperature", "celsius")
	check(not Units.is_fahrenheit, "off")
	GameSettings.active = before
