extends TestCase
## The garage door of the main menu: the place in front of it, the roll-up, the walk into
## the garage and out of it, the light below the door, and the papers on it. Each test
## builds its own state.

const TYPES: Array[String] = ["case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu"]
const FRAME: float = 1.0 / 60.0


func _state(count: int, hour: int = 22) -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1)
	for index: int in count:
		var build: PcBuild = PcBuild.new()
		for type: String in TYPES:
			build.place(TestParts.make(type))
		var machine: Machine = Machine.new()
		machine.id = index + 1
		machine.name = "PC %d" % machine.id
		machine.build = build
		machine.is_on = true
		state.machines.append(machine)
	state.hour = hour
	return state


func _stage(state: GameState, window: Vector2 = Vector2(1280.0, 720.0)) -> WorldStage:
	var stage: WorldStage = WorldStage.new()
	stage.size = window
	stage.bind(state)
	stage.refresh()
	return stage


## Runs the move to its end. Returns the seconds that it took.
func _run(stage: WorldStage, most: float = 6.0) -> float:
	var spent: float = 0.0
	while stage.is_moving() and spent < most:
		stage.advance(FRAME)
		spent += FRAME
	return spent


func test_the_light_below_the_door_grows_with_the_pcs_of_the_last_save() -> void:
	var none: float = WorldDoor.light_level(false, 0)
	check(none > 0.0 and none < 0.1, "with no save, the light is weak: %.2f" % none)
	equal(WorldDoor.light_level(false, 8), none, "with no save, the number of PCs changes nothing")
	var last: float = none
	for pcs: int in [0, 1, 2, 4, 6, 8]:
		var level: float = WorldDoor.light_level(true, pcs)
		check(level > last, "%d PCs give more light than the step before: %.2f" % [pcs, level])
		last = level
	equal(WorldDoor.light_level(true, 8), 1.0, "a full rack gives the full light")
	equal(WorldDoor.light_level(true, 30), 1.0, "more PCs give no more light")
	var mix: Dictionary[String, Color] = WorldDoor.mix(0.5)
	equal(mix["night"], Color.WHITE, "outside the door, it is night")
	equal(mix["day"], Color.BLACK, "and never day")
	near(mix["power"].r, 0.5, 0.0001, "the lamps of the garage show with the level")
