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


# ------------------------------------------------------------------- the papers on the door

func test_the_sheet_shows_only_the_choices_that_work() -> void:
	var all: Array[String] = []
	for choice: Array in DoorSheet.usual_choices(true):
		all.append(choice[0])
	equal(all, ["continue", "new", "load", "options", "credits", "quit"] as Array[String], "with a save, the sheet has six choices")
	var sheet: DoorSheet = DoorSheet.new()
	sheet.set_choices(DoorSheet.usual_choices(false))
	equal(sheet.choice_ids(), ["new", "options", "credits", "quit"] as Array[String], "with no save, Continue and Load do not show")
	equal(sheet.marked(), "new", "and New game is the first choice")
	sheet.set_choices(DoorSheet.usual_choices(true))
	equal(sheet.marked(), "continue", "with a save, Continue is the first choice")
	# The lines have no gap: each one starts one step below the line before.
	for count: int in [4, 6]:
		for index: int in count:
			var area: Rect2 = DoorSheet.line_rect(index)
			near(area.position.y, DoorSheet.line_rect(0).position.y + float(index) * DoorSheet.LINE_STEP, 0.001, "line %d of %d is one step below the line before" % [index, count])
			check(area.position.y >= 0.0 and area.end.y <= DoorSheet.SHEET.y and area.position.x >= 0.0 and area.end.x <= DoorSheet.SHEET.x, "line %d is on the sheet" % index)
			if index > 0:
				check(not area.intersects(DoorSheet.line_rect(index - 1)), "line %d does not cover the line before" % index)
	sheet.free()


func test_the_note_about_the_demo_says_the_version() -> void:
	equal(DoorSheet.version(), str(ProjectSettings.get_setting("application/config/version")), "the version comes from the project")
	check(not DoorSheet.version().is_empty(), "the project has a version")
	check(DoorSheet.NOTE_WORD == "DEMO", "the note says that this is a demo")
	var text: String = DoorSheet.NOTE_TEXT.to_lower()
	check(text.contains("garage stage") and text.contains("saves") and text.contains("later version"), "the note says what the demo holds, and what can occur with its saves")
	check(DoorSheet.NOTE.x < DoorSheet.SHEET.x and DoorSheet.NOTE.y < DoorSheet.SHEET.y, "the note is smaller than the sheet")
	equal(DoorSheet.NOTE, WorldDoor.NOTE * 1000.0, "one unit of the note is one millimeter of its paper")
	equal(DoorSheet.SHEET, WorldDoor.SHEET * 1000.0, "and of the sheet")
	var was_large: bool = TextSize.is_large
	for is_large: bool in [false, true]:
		TextSize.is_large = is_large
		var letter: float = DoorSheet.note_letter()
		var lines: PackedStringArray = DoorSheet.note_lines(letter)
		equal(" ".join(lines), DoorSheet.NOTE_TEXT, "the lines have each word of the text")
		for line: String in lines:
			check(DoorSheet._wide(ArtFonts.head_tight(), line, letter) <= DoorSheet.NOTE.x - 2.0 * DoorSheet.NOTE_MARGIN, "the line fits on the note (large text %s): %s" % [is_large, line])
		var low: float = 154.0 + float(lines.size() - 1) * letter * 1.24 + letter * 0.3
		check(low <= DoorSheet.NOTE.y - 12.0, "the last line is on the note (large text %s): %.0f of %.0f" % [is_large, low, DoorSheet.NOTE.y])
	TextSize.is_large = was_large
