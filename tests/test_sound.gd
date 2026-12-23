extends TestCase
## The rules of the sound.


func test_the_buses_and_the_limiter_exist() -> void:
	for name: String in ["Music", "Effects", "Machines"]:
		var bus: int = AudioServer.get_bus_index(name)
		check(bus > 0, "the bus %s" % name)
		equal(String(AudioServer.get_bus_send(bus)), "Master", "it goes to the main one")
	check(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "the limiter")
