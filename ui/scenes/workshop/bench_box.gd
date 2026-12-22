class_name BenchBox
extends Control
## The test bench: one switch and three lamps. It turns the PC on at full load before the PC
## goes to the rack. `BenchTest` gives the result, so the rack gives the same one.

## The PC gets power, or its power goes off.
signal powered(is_on: bool)

const SIZE: Vector2 = Vector2(420.0, 176.0)
const LAMPS: Array[String] = ["POWER SUPPLY", "HEAT", "ALL PARTS"]
## The second at which each lamp comes on.
const LAMP_SECONDS: Array[float] = [0.7, 1.35, 2.0]
const NOTE: Rect2 = Rect2(16.0, 38.0, 186.0, 122.0)

enum Lamp { OFF, GOOD, BAD }
enum Step { WAIT, RUN, DONE }

var switch: StatusBar.Item
var lamps: Array[Lamp] = [Lamp.OFF, Lamp.OFF, Lamp.OFF]
var step: Step = Step.WAIT
## The result in plain words, or what the player can do.
var note: String = ""
## The short text below the lamps.
var status: String = ""

var _seconds: float = 0.0
var _issue: BuildIssue
var _has_card: bool = true
var _build: PcBuild
var _room_c: float = 20.0
var _heat_buff: float = 0.0


func _init() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	switch = StatusBar.Item.new()
	switch.position = Vector2(226.0, 40.0)
	switch.size = Vector2(70.0, 110.0)
	switch.paint = _paint_switch
	switch.pressed.connect(_on_switch)
	add_child(switch)


## Shows what the bench can do with this PC. `room_c` is the temperature of the garage without
## the PC. `problem` says why the bench has no power, or is empty. `heat_buff` is the buff of
## the items on the heat of the PC.
func show_build(build: PcBuild, room_c: float, problem: String, heat_buff: float = 0.0) -> void:
	_heat_buff = heat_buff
	_build = build
	_room_c = room_c
	if step != Step.WAIT:
		return
	var missing: int = 0
	for slot: String in PcBuild.REQUIRED:
		missing += 1 if build.parts_in(slot).is_empty() else 0
	switch.disabled = missing > 0 or not problem.is_empty()
	if missing > 0:
		_say("The test finds a weak power supply or a hot card before the rack does.",
				"1 PART TO GO" if missing == 1 else "%d PARTS TO GO" % missing)
		switch.tooltip_text = "The PC needs all of its parts before a test."
	elif not problem.is_empty():
		_say(problem, "NO POWER")
		switch.tooltip_text = problem
	else:
		_say("The PC is ready. Push the switch to test it at full load.", "READY")
		switch.tooltip_text = "Test the PC. It takes two seconds."


## A part changed, so the old result is not correct any more.
func reset() -> void:
	if step == Step.WAIT:
		return
	step = Step.WAIT
	lamps = [Lamp.OFF, Lamp.OFF, Lamp.OFF]
	_issue = null
	set_process(false)
	powered.emit(false)
	queue_redraw()
	switch.queue_redraw()


func start() -> void:
	reset()
	step = Step.RUN
	_seconds = 0.0
	_has_card = not _build.parts_in("gpu").is_empty()
	var issues: Array[BuildIssue] = BenchTest.run(_build, _room_c, _heat_buff)
	_issue = null if issues.is_empty() else issues[0]
	switch.tooltip_text = "Turn the PC off."
	_say("The PC works at full load now.", "TESTING")
	powered.emit(true)
	set_process(true)
	switch.queue_redraw()


## Moves the test by some seconds.
func advance(delta: float) -> void:
	if step != Step.RUN:
		return
	_seconds += delta
	for index: int in LAMPS.size():
		if lamps[index] != Lamp.OFF or _seconds < LAMP_SECONDS[index]:
			continue
		var is_bad: bool = _issue != null and _issue.code == ["supply_too_small", "too_hot", ""][index]
		lamps[index] = Lamp.BAD if is_bad else Lamp.GOOD
		queue_redraw()
		if is_bad and index == 0:
			# The power supply gives up, so the PC turns off and the test ends.
			powered.emit(false)
			_end()
			return
	if _seconds >= LAMP_SECONDS[-1]:
		_end()


func _process(delta: float) -> void:
	advance(delta)


func _end() -> void:
	step = Step.DONE
	set_process(false)
	if _issue != null:
		_say(_issue.message + " It can still go to the rack.", "FAILED")
	elif not _has_card:
		_say("The PC works. With no graphics card, it cannot train or serve.", "PASSED")
	else:
		_say("The PC works at full load, and it stays cool.", "PASSED")
	switch.queue_redraw()


func _on_switch() -> void:
	if step == Step.WAIT:
		start()
	else:
		reset()
		show_build(_build, _room_c, "")


func _say(new_note: String, new_status: String) -> void:
	if note != new_note or status != new_status:
		note = new_note
		status = new_status
		queue_redraw()


func _draw() -> void:
	paint(Ink.new(self))


func paint(ink: Ink) -> void:
	ink.box(Rect2(Vector2.ZERO, SIZE), Tone.BLUE)
	ink.frame(Rect2(Vector2.ZERO, SIZE), Tone.PAPER, 1.6)
	ink.box(Rect2(0.0, 0.0, 124.0, 24.0), Tone.PAPER)
	ink.text(ArtFonts.head(), Vector2(10.0, 18.0), "TEST BENCH", 16, Tone.PRINT)
	var line: PackedVector2Array = Ink.corners(NOTE)
	line.append(line[0])
	ink.dashes(line, Tone.PAPER, 1.4, 6.0, 4.0)
	ink.text_block(ArtFonts.sans_medium(), NOTE.position + Vector2(10.0, 20.0), note, 13, Tone.PAPER,
			NOTE.size.x - 18.0, 16.5)
	ink.text_center(ArtFonts.head(), Vector2(258.0, 164.0), "POWER", 14, Tone.PAPER)
	for index: int in LAMPS.size():
		var at: Vector2 = Vector2(318.0, 54.0 + float(index) * 26.0)
		match lamps[index]:
			Lamp.GOOD:
				ink.disc(at, 7.0, Tone.SPOT)
			Lamp.BAD:
				ink.disc(at, 7.0, Tone.RED)
		ink.ring(at, 7.0, Tone.PAPER, 1.6)
		ink.text(ArtFonts.head(), at + Vector2(14.0, 5.0), LAMPS[index], 13, Tone.PAPER)
	ink.text(ArtFonts.typed_bold(), Vector2(311.0, 152.0), status, 12, Tone.PAPER)


## The switch is a real thing on the paper, with its hard shadow.
func _paint_switch(ink: Ink, me: Button) -> void:
	var is_on: bool = step == Step.RUN or (step == Step.DONE and lamps[0] == Lamp.GOOD)
	var bezel: Rect2 = Rect2(0.0, 0.0, 64.0, 104.0)
	ink.box(Rect2(Vector2(6.0, 6.0), bezel.size), Tone.PRINT)
	ink.box(bezel, Metal.STEEL)
	ink.frame(bezel, Tone.SPOT if me.has_focus(true) or (me.is_hovered() and not me.disabled)
			else Tone.PRINT, 2.5)
	var top: Rect2 = Rect2(10.0, 10.0, 44.0, 40.0)
	var low: Rect2 = Rect2(10.0, 54.0, 44.0, 40.0)
	var face: Color = Tone.SPOT if is_on else Metal.KEY_SIDE
	if not is_on and not me.disabled:
		face = Metal.KEY
	ink.box(top, face)
	ink.box(low, Metal.KEY_SIDE if is_on or not me.disabled else Metal.KEY)
	ink.text_center(ArtFonts.head_tight(), Vector2(32.0, 39.0), "I", 24, Tone.PRINT)
	ink.ring(Vector2(32.0, 74.0), 9.0, Tone.PRINT, 3.0)
