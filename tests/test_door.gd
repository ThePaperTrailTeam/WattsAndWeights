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


func test_the_door_is_a_place_of_the_stage() -> void:
	var stage: WorldStage = _stage(_state(2, 12))
	var still: StillView = stage.room.still()
	var came: Array[String] = []
	stage.arrived.connect(func(place: String) -> void: came.append(place))
	stage.set_door_save(true, 4)
	stage.go_to("door", true)
	equal(stage.place, "door", "the stage is at the door")
	equal(came, ["door"] as Array[String], "the stage tells the place")
	equal(still.shown_place(), "door", "the door shows its own still pictures")
	check(still.eye().origin.distance_to(WorldDoor.EYE_AT) < 0.0001, "the eye is in front of the door")
	near(still.eye().origin.y, 1.5, 0.0001, "at the height of the eyes of a person")
	check(not stage.room.is_active(), "the things of the room take no click from the outside")
	equal(stage.room.window(), Rect2(), "the wall hides the lights and the fans of the room")
	equal(stage.room.door_part(), 1.0, "the light is the light of the door")
	equal(still.weight("night"), Color.WHITE, "it is night at the door, also for a game at 12 h")
	equal(still.weight("day"), Color.BLACK, "the light of the day does not show")
	near(still.weight("power").r, WorldDoor.light_level(true, 4), 0.0001, "the light below the door is the light of the save")
	stage.set_door_save(false, 0)
	near(still.weight("power").r, WorldDoor.LEVEL_NO_SAVE, 0.0001, "a new level shows at once")
	check(stage.door_sheet.visible and stage.door_sheet.active, "the sheet on the door takes the choice of the player")
	stage.door_choices_on = false
	check(stage.door_sheet.visible and not stage.door_sheet.active, "below a page of the menu, the sheet shows and takes no click")
	stage.go_to("garage", true)
	check(not stage.door_sheet.visible and not stage.door_sheet.active, "in the garage, the sheet is not there")
	equal(stage.room.door_part(), 0.0, "the light is the light of the room")
	equal(stage.room.window(), Rect2(Vector2.ZERO, stage.size), "the lights and the fans show in the full view")
	near(still.weight("day").r, GarageLight.mix(12.0, true)["day"].r, 0.0001, "the game at 12 h has the light of the day")
	stage.free()


## The first frame makes the first picture of the camera, and then a short fade shows it. Only then
## the time of the door starts, with its sound.
func _wait_for_door(stage: WorldStage) -> void:
	var is_started: Array[bool] = []
	stage.door_started.connect(func(_opens: bool) -> void: is_started.append(true))
	for turn: int in 10:
		if is_started.is_empty():
			stage.advance(FRAME)
	check(not is_started.is_empty(), "the door starts after a short wait")


func test_the_door_rolls_up_and_the_player_walks_in() -> void:
	var stage: WorldStage = _stage(_state(3))
	var still: StillView = stage.room.still()
	stage.go_to("door", true)
	var came: Array[String] = []
	var starts: Array[bool] = []
	stage.arrived.connect(func(place: String) -> void: came.append(place))
	stage.door_started.connect(func(is_opening: bool) -> void: starts.append(is_opening))
	stage.go_to("garage")
	check(stage.is_moving() and stage.place == "garage" and still.is_live(), "the camera really moves through the door")
	check(not stage.door_sheet.active, "the sheet takes no click during the move")
	_wait_for_door(stage)
	equal(starts, [true] as Array[bool], "the stage tells the start of the opening one time")
	var spent: float = 0.0
	var last_open: float = 0.0
	var last_z: float = still.eye().origin.z
	var eye_at_start: Vector3 = still.eye().origin
	var half_time: float = -1.0
	var full_time: float = -1.0
	while stage.is_moving() and spent < 6.0:
		stage.advance(FRAME)
		spent += FRAME
		var open: float = stage.door_open()
		if spent < WorldStage.OPEN_DOOR.x - FRAME:
			equal(open, 0.0, "the door stays down during the latch, at %.2f s" % spent)
		if spent < WorldStage.OPEN_WALK.x - FRAME:
			check(still.eye().origin.distance_to(eye_at_start) < 0.0001, "the player stands still while the door starts, at %.2f s" % spent)
		if stage.is_moving() and spent <= WorldStage.OPEN_WALK.y:
			check(open >= last_open - 0.0001, "the door only goes up: %.3f after %.3f" % [open, last_open])
			check(still.eye().origin.z <= last_z + 0.0001, "the player only goes forward")
			last_open = open
			last_z = still.eye().origin.z
		if half_time < 0.0 and open >= 0.5:
			half_time = spent
		if full_time < 0.0 and open >= 1.0:
			full_time = spent
		if stage.is_moving() and still.eye().origin.z < WorldDoor.WALL_Z + 0.4 and still.eye().origin.z > WorldDoor.CREST_Z - 0.4:
			check(open * WorldDoor.HIGH > still.eye().origin.y + 0.3, "the door is above the head when the player goes through it: %.2f m" % (open * WorldDoor.HIGH))
	near(half_time, (WorldStage.OPEN_DOOR.x + WorldStage.OPEN_DOOR.y) / 2.0, 0.05, "the door is half open in the middle of its move")
	near(full_time, WorldStage.OPEN_DOOR.y, 0.05, "the door stops at 1.58 s, as its sound")
	near(spent, 2.5, 0.06, "the full opening takes 2.5 seconds")
	equal(came, ["garage"] as Array[String], "the stage tells the place at the end")
	equal(still.shown_place(), "garage", "the garage shows its still pictures")
	check(not still.is_live(), "the camera that moves is off")
	equal(stage.door_open(), 0.0, "the door is closed again for the next still picture")
	check(stage.room.is_active(), "the things of the room take a click")
	equal(stage.room.door_part(), 0.0, "the light is the light of the room")
	equal(stage.room.window(), Rect2(Vector2.ZERO, stage.size), "the lights and the fans show in the full view")
	stage.free()


func test_the_wall_hides_the_room_until_the_door_shows_it() -> void:
	var stage: WorldStage = _stage(_state(3))
	stage.go_to("door", true)
	stage.go_to("garage")
	stage.advance(FRAME)
	var spent: float = 0.0
	var last_high: float = 0.0
	while stage.is_moving() and spent < WorldStage.OPEN_WALK.x:
		stage.advance(FRAME)
		spent += FRAME
		var part: Rect2 = stage.room.window()
		if stage.door_open() < 0.02:
			equal(part, Rect2(), "below the closed door, no light of the room shows")
		else:
			check(part.size.y >= last_high - 0.01, "the opening grows with the door: %.1f after %.1f" % [part.size.y, last_high])
			check(part.size.x < stage.size.x * 0.9, "the wall at the sides of the door hides the room")
			last_high = part.size.y
	check(last_high > 100.0, "the open door shows the room: %.1f" % last_high)
	stage.free()


func test_the_light_changes_from_the_night_to_the_light_of_the_game() -> void:
	# A game at 12 h: the title is at night, and the garage has the light of the day.
	var stage: WorldStage = _stage(_state(2, 12))
	var still: StillView = stage.room.still()
	stage.set_door_save(true, 2)
	stage.go_to("door", true)
	stage.go_to("garage")
	var days: Array[float] = []
	var spent: float = 0.0
	while stage.is_moving() and spent < 6.0:
		stage.advance(FRAME)
		spent += FRAME
		days.append(still.weight("day").r)
	var want: Dictionary[String, Color] = GarageLight.mix(12.0, true)
	equal(days[0], 0.0, "the move starts in the night")
	var largest_step: float = 0.0
	for index: int in range(1, days.size()):
		check(days[index] >= days[index - 1] - 0.0001, "the light of the day only grows")
		largest_step = maxf(largest_step, days[index] - days[index - 1])
	check(largest_step < 0.04 * want["day"].r + 0.001, "the light changes in small steps: %.3f" % largest_step)
	for layer: String in GarageWorld.LAYERS:
		check(still.weight(layer).is_equal_approx(want[layer]), "at the end, the layer %s has the light of the garage, so the last frame is its still picture" % layer)
	stage.free()


func test_the_player_walks_out_and_the_door_closes() -> void:
	var stage: WorldStage = _stage(_state(2))
	var still: StillView = stage.room.still()
	var starts: Array[bool] = []
	stage.door_started.connect(func(is_opening: bool) -> void: starts.append(is_opening))
	stage.go_to("door")
	check(stage.is_moving() and still.is_live(), "the camera really moves out")
	_wait_for_door(stage)
	equal(starts, [false] as Array[bool], "the stage tells the start of the closing")
	equal(stage.door_open(), 1.0, "the door is up when the player starts")
	var spent: float = 0.0
	var down_time: float = -1.0
	while stage.is_moving() and spent < 6.0:
		stage.advance(FRAME)
		spent += FRAME
		if down_time < 0.0 and stage.door_open() <= 0.0:
			down_time = spent
		if still.is_live() and still.eye().origin.z < WorldDoor.WALL_Z + 0.4 and still.eye().origin.z > WorldDoor.CREST_Z - 0.4:
			check(stage.door_open() * WorldDoor.HIGH > still.eye().origin.y + 0.15, "the door is above the head when the player goes out: %.2f m" % (stage.door_open() * WorldDoor.HIGH))
	near(down_time, WorldStage.CLOSE_DOOR.y, 0.05, "the door is on the ground at 1.40 s, as its sound")
	check(spent <= 1.72, "the player is at the door before the latch at 1.72 s: %.2f" % spent)
	equal(stage.place, "door", "the stage is at the door")
	equal(still.shown_place(), "door", "the door shows its still pictures")
	check(stage.door_sheet.active, "the sheet takes the choice of the player again")
	equal(stage.room.door_part(), 1.0, "the light is the light of the door")
	stage.free()


func test_the_player_ends_the_move_of_the_door_at_once() -> void:
	var stage: WorldStage = _stage(_state(1))
	stage.go_to("door", true)
	var cuts: Array[int] = [0]
	stage.door_cut.connect(func() -> void: cuts[0] += 1)
	stage.go_to("garage")
	for frame: int in 40:
		stage.advance(FRAME)
	check(stage.is_moving() and stage.door_open() > 0.0, "the door is on its way")
	stage.skip()
	check(not stage.is_moving(), "the move is over at once")
	equal(cuts[0], 1, "the stage tells that the player ended the move, so that the sound can stop")
	equal(stage.place, "garage", "the player is in the garage")
	equal(stage.room.still().shown_place(), "garage", "the garage shows")
	equal(stage.door_open(), 0.0, "the door is closed for the next still picture")
	stage.skip()
	equal(cuts[0], 1, "with no move, a key does nothing")
	stage.free()


func test_less_motion_replaces_the_walk_with_a_short_fade() -> void:
	var stage: WorldStage = _stage(_state(2))
	var still: StillView = stage.room.still()
	stage.room.motion = false
	stage.go_to("door", true)
	var starts: Array[bool] = []
	stage.door_started.connect(func(is_opening: bool) -> void: starts.append(is_opening))
	for goal: String in ["garage", "door"]:
		stage.go_to(goal)
		var spent: float = 0.0
		while stage.is_moving() and spent < 6.0:
			check(not still.is_live(), "the camera does not move")
			equal(stage.door_open(), 0.0, "the door does not move")
			stage.advance(FRAME)
			spent += FRAME
		check(spent <= 0.5, "the change to %s is short: %.2f s" % [goal, spent])
		equal(stage.place, goal, "the player is at the place %s" % goal)
		equal(still.shown_place(), goal, "the place %s shows" % goal)
	equal(starts.size(), 0, "no door starts to move, so no sound of the door plays")
	equal(still.live_frames, 0, "the world drew no frame for a camera that moves")
	stage.free()


func test_the_door_gives_its_pictures_back_after_the_walk() -> void:
	var stage: WorldStage = _stage(_state(2))
	var still: StillView = stage.room.still()
	check(GarageWorld.STILLS.has("door") and StillView.BRIEF.has("door"), "the door has still pictures for a short time only")
	stage.go_to("door", true)
	check(still.kept_places().has("door"), "the door keeps its pictures while it shows")
	stage.go_to("garage")
	_run(stage)
	check(not still.kept_places().has("door"), "after the walk, the door gives its pictures back: %s" % [still.kept_places()])
	stage.go_to("door", true)
	stage.go_to("garage", true)
	check(not still.kept_places().has("door"), "after a change at once, also")
	check(still.kept_places().size() <= StillView.most_places(), "the view keeps five places at the most")
	stage.free()


# ------------------------------------------------------------------- the papers on the door

func test_the_sheet_shows_only_the_choices_that_work() -> void:
	var all: Array[String] = []
	for choice: Array in DoorSheet.usual_choices(true):
		all.append(choice[0])
	equal(all, ["continue", "new", "load", "options", "records", "credits", "quit"] as Array[String], "with a save, the sheet has seven choices")
	var sheet: DoorSheet = DoorSheet.new()
	sheet.set_choices(DoorSheet.usual_choices(false))
	equal(sheet.choice_ids(), ["new", "options", "records", "credits", "quit"] as Array[String], "with no save, Continue and Load do not show")
	equal(sheet.marked(), "new", "and New game is the first choice")
	sheet.set_choices(DoorSheet.usual_choices(true))
	equal(sheet.marked(), "continue", "with a save, Continue is the first choice")
	# The lines have no gap: each one starts one step below the line before.
	for count: int in [5, 7]:
		for index: int in count:
			var area: Rect2 = DoorSheet.line_rect(index)
			near(area.position.y, DoorSheet.line_rect(0).position.y + float(index) * DoorSheet.LINE_STEP, 0.001, "line %d of %d is one step below the line before" % [index, count])
			check(area.position.y >= 0.0 and area.end.y <= DoorSheet.SHEET.y and area.position.x >= 0.0 and area.end.x <= DoorSheet.SHEET.x, "line %d is on the sheet" % index)
			if index > 0:
				check(not area.intersects(DoorSheet.line_rect(index - 1)), "line %d does not cover the line before" % index)
	sheet.free()


func test_no_ink_on_the_papers_of_the_door_touches_the_tape() -> void:
	for pair: Array in [[WorldDoor.SHEET_TAPES, WorldDoor.SHEET, DoorSheet.sheet_ink(DoorSheet.usual_choices(true))],
			[WorldDoor.NOTE_TAPES, WorldDoor.NOTE, DoorSheet.note_ink()]]:
		var ink: Array[Rect2] = pair[2]
		check(ink.size() >= 3, "the paper has ink")
		for tape: Vector3 in pair[0]:
			# One unit of the ink is one millimeter from the top left corner of the paper.
			var strip: PackedVector2Array = PackedVector2Array()
			for corner: Vector2 in WorldDoor.tape_corners(tape, pair[1]):
				strip.append(corner * 1000.0)
			for area: Rect2 in ink:
				check(Geometry2D.intersect_polygons(strip, Ink.corners(area)).is_empty(), "the ink %s is beside the tape %s" % [area, strip])


func test_the_papers_hold_the_words_of_each_language() -> void:
	var was_large: bool = TextSize.is_large
	for code: String in Language.codes():
		Language.use(code)
		for area: Rect2 in DoorSheet.sheet_ink(DoorSheet.usual_choices(true)):
			check(area.end.x <= DoorSheet.SHEET.x - 20.0, "the choice is on the sheet (%s): %.0f of %.0f" % [code, area.end.x, DoorSheet.SHEET.x])
		check(DoorSheet.note_ink()[1].end.x <= DoorSheet.NOTE.x - 12.0, "the version is on the note (%s)" % code)
		for is_large: bool in [false, true]:
			TextSize.is_large = is_large
			var letter: float = DoorSheet.note_letter()
			var low: float = 154.0 + float(DoorSheet.note_lines(letter).size() - 1) * letter * 1.24 + letter * 0.3
			check(low <= DoorSheet.NOTE.y - 12.0, "the last line is on the note (%s, large text %s)" % [code, is_large])
	TextSize.is_large = was_large
	Language.use(Language.ENGLISH)


func test_the_note_about_the_game_says_the_version() -> void:
	equal(DoorSheet.version(), str(ProjectSettings.get_setting("application/config/version")), "the version comes from the project")
	check(not DoorSheet.version().is_empty(), "the project has a version")
	check(DoorSheet.NOTE_WORD == "FREE", "the note says that the game is free")
	check(DoorSheet.NOTE_TEXT.to_lower().contains("no account"), "the note says that the game has no account")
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


func test_the_note_covers_no_choice() -> void:
	# In the world, the two papers do not touch.
	for window: Vector2 in [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1706.67, 720.0)]:
		var stage: WorldStage = _stage(_state(1), window)
		stage.go_to("door", true)
		stage.door_sheet.set_choices(DoorSheet.usual_choices(true))
		var note: Rect2 = stage.door_sheet.note_rect()
		check(note.size.x > 60.0 and Rect2(Vector2.ZERO, window).encloses(note), "the note is in the view of %s: %s" % [window, note])
		for id: String in stage.door_sheet.choice_ids():
			var area: Rect2 = stage.door_sheet.choice_rect(id)
			check(area.size.y > 10.0 and Rect2(Vector2.ZERO, window).encloses(area), "the choice %s is in the view of %s" % [id, window])
			check(not area.intersects(note), "the note does not cover the choice %s" % id)
		stage.free()


func test_a_person_reads_the_papers_at_1280_x_720() -> void:
	var stage: WorldStage = _stage(_state(1))
	stage.go_to("door", true)
	stage.door_sheet.set_choices(DoorSheet.usual_choices(true))
	# The height of one unit of the sheet in pixels, from the area of a line.
	var unit: float = stage.door_sheet.choice_rect("quit").size.y / DoorSheet.line_rect(0).size.y
	check(DoorSheet.LETTER * unit >= 18.0, "a choice has letters of 18 pixels or more: %.1f" % (DoorSheet.LETTER * unit))
	var note_unit: float = stage.door_sheet.note_rect().size.x / DoorSheet.NOTE.x
	check(DoorSheet.NOTE_LETTER * note_unit >= 12.5, "the text of the note has letters of 13 pixels or more: %.1f" % (DoorSheet.NOTE_LETTER * note_unit))
	var was_large: bool = TextSize.is_large
	TextSize.is_large = true
	check(DoorSheet.note_letter() * note_unit >= 14.5, "with large text, 15 pixels or more: %.1f" % (DoorSheet.note_letter() * note_unit))
	TextSize.is_large = was_large
	stage.free()


func test_a_click_on_a_line_selects_its_choice() -> void:
	var stage: WorldStage = _stage(_state(1))
	stage.go_to("door", true)
	var sheet: DoorSheet = stage.door_sheet
	sheet.set_choices(DoorSheet.usual_choices(true))
	var got: Array[String] = []
	sheet.chosen.connect(func(id: String) -> void: got.append(id))
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = sheet.choice_rect("options").get_center()
	sheet._gui_input(move)
	equal(sheet.marked(), "options", "the stroke of the marker follows the pointer")
	var push: InputEventMouseButton = InputEventMouseButton.new()
	push.button_index = MOUSE_BUTTON_LEFT
	push.pressed = true
	push.position = sheet.choice_rect("credits").get_center()
	sheet._gui_input(push)
	equal(got, ["credits"] as Array[String], "a click selects the line below the pointer")
	push.position = sheet.note_rect().get_center()
	sheet._gui_input(push)
	equal(got.size(), 1, "a click on the note selects nothing")
	stage.door_choices_on = false
	push.position = sheet.choice_rect("quit").get_center()
	sheet._gui_input(push)
	equal(got.size(), 1, "below a page of the menu, a click selects nothing")
	stage.free()


func test_the_ink_goes_up_with_the_door() -> void:
	var stage: WorldStage = _stage(_state(1))
	stage.go_to("door", true)
	var sheet: DoorSheet = stage.door_sheet
	var closed: Rect2 = sheet.choice_rect("new")
	stage.go_to("garage")
	stage.advance(FRAME)
	var spent: float = 0.0
	while stage.door_open() < 0.2 and spent < 3.0:
		stage.advance(FRAME)
		spent += FRAME
	var up: Rect2 = sheet.choice_rect("new")
	check(up.position.y < closed.position.y - 20.0, "the text is higher when the door is up: %.0f after %.0f" % [up.position.y, closed.position.y])
	near(up.position.x, closed.position.x, 4.0, "and not to the side")
	near(sheet.open, stage.door_open(), 0.0001, "the sheet knows how far the door is up")
	stage.free()


func test_the_door_stands_while_the_engine_draws_nothing() -> void:
	var drawn: Array[int] = [10]
	DrawnFrame.counter = func() -> int: return drawn[0]
	var stage: WorldStage = _stage(_state(1))
	stage.go_to("door", true)
	_run(stage)
	stage.go_to("garage")
	while stage.door_open() < 0.3 and drawn[0] < 500:
		stage._process(FRAME)
		drawn[0] += 1
	stage._process(FRAME)
	var part: float = stage.door_open()
	for turn: int in 400:
		stage._process(FRAME)
	equal([stage.door_open(), stage.is_moving()], [part, true], "the door waits for the player")
	drawn[0] += 1
	stage._process(FRAME)
	check(stage.door_open() > part, "and then it goes on")
	DrawnFrame.counter = Callable()
	stage.free()


## The copy of the old picture shows for one drawn frame. In the change to the full screen, this
## frame can be long, and the player can press a key or go to a different place in it.
func test_a_key_during_the_short_fade_does_not_leave_the_old_picture() -> void:
	for way: String in ["skip", "go", "back"]:
		var stage: WorldStage = _stage(_state(1))
		stage.go_to("door", true)
		_run(stage)
		var still: StillView = stage.room.still()
		stage.place = "garage"
		stage._move = WorldStage.Move.SOFT
		stage._is_door_move = true
		still._cover_up()
		stage._is_held = true
		match way:
			"skip":
				stage.skip()
			"go":
				stage.go_to("rack", true)
			"back":
				stage.go_to("door", true)
		_run(stage)
		still.advance(1.0)
		check(not stage.is_moving() and not still.is_covered(), "the old picture goes away after: " + way)
		equal(still.live.modulate.a, 1.0, "and the things in 2D are back after: " + way)
		stage.free()
