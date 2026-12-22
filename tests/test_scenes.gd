extends TestCase
## Tests of the status bar, the four scenes, the keys, and the alerts. The runner has no
## tree, so a test calls `start` and `advance` of the main scene itself.

const SCENE: String = "res://ui/main.tscn"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]},"training_done":{"fact":"{name} is ready.","dry":["Oh."],"absurd":["Moths."]}}'
const ORDER: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu",
]


## Writes down where a text stands, and draws nothing.
class Recorder:
	extends Ink
	var places: Dictionary[String, Vector2] = {}

	func _init() -> void:
		super(null)

	func text(_font: Font, at: Vector2, value: String, _size: int, _color: Color) -> void:
		calls += 1
		places[value] = at


# ---------------------------------------------------------------- the status bar

func _bar(state: GameState = null) -> StatusBar:
	var bar: StatusBar = StatusBar.new()
	bar.clock = SimClock.new()
	bar.size = Vector2(1280.0, StatusBar.HIGH)
	bar.bind(GameState.create(Catalog.new(), 1) if state == null else state)
	return bar


func test_each_number_stays_at_its_place_in_each_look() -> void:
	var bar: StatusBar = _bar()
	var want: Dictionary[String, Vector2] = {}
	for kind: StatusSkin.Kind in StatusSkin.Kind.values():
		bar.set_skin(kind)
		for name: String in StatusBar.VALUES:
			var ink: Recorder = Recorder.new()
			bar.draw_value(ink, name)
			var number: String = bar.number(name)
			check(ink.places.has(number), "%s shows %s in look %d" % [name, number, kind])
			var at: Vector2 = bar.value_rect(name).position + ink.places.get(number, Vector2.ZERO)
			if want.has(name):
				equal(at, want[name], "%s in look %d" % [name, kind])
			want[name] = at
	bar.free()


func test_the_parts_of_the_bar_do_not_overlap() -> void:
	for wide: float in [1280.0, 1600.0]:
		var bar: StatusBar = _bar()
		bar.size.x = wide
		var rects: Array[Rect2] = bar.item_rects()
		for index: int in rects.size():
			check(rects[index].position.x >= 34.0 and rects[index].end.x <= wide - 34.0,
					"item %d is on the screen of the computer: %s" % [index, rects[index]])
			if index > 0:
				check(rects[index].position.x >= rects[index - 1].end.x,
						"item %d is after item %d at %d" % [index, index - 1, wide])
		bar.free()


func test_large_numbers_fit() -> void:
	equal(StatusBar.short_money(1284.5, 10), "$1,284.50", "small")
	equal(StatusBar.short_money(123456.78, 10), "$123,456", "no cents")
	equal(StatusBar.short_money(-12345.6, 10), "-$12,345", "below zero")
	equal(StatusBar.short_money(1234567890.0, 10), "$1234.5M", "millions")
	var state: GameState = GameState.create(Catalog.new(), 1)
	state.cash = 98765432.1
	var bar: StatusBar = _bar(state)
	var room: float = bar.value_rect("cash").size.x - StatusSkin.NUMBER_X
	check(Ink.width_of(ArtFonts.typed_bold(), bar.number("cash"), StatusSkin.NUMBER_SIZE) <= room,
			bar.number("cash"))
	bar.free()


func test_bar_shows_the_state() -> void:
	var state: GameState = GameState.create(Catalog.new(), 1)
	state.hour = 31 * 24 + 22
	var bar: StatusBar = _bar(state)
	equal(bar.number("cash"), "$1,000.00", "cash")
	equal(bar.number("rate"), "$0.00", "rate")
	equal(bar.number("power"), "0 / 3,680 W", "power")
	equal(bar.number("time"), "22:00", "hour")
	equal(bar.head("time"), "SAT 1 FEB 2020", "date")
	state.cash = -12.5
	bar.refresh()
	bar.advance(10.0)
	equal(bar.number("cash"), "-$12.50", "the cash moves to its new value")
	for name: String in StatusBar.VALUES:
		check(not bar.value_tip(name).is_empty(), "%s has a tooltip" % name)
	bar.free()


func test_bar_sends_what_the_player_chose() -> void:
	var bar: StatusBar = _bar()
	var got: Array = []
	bar.scene_chosen.connect(func(name: String) -> void: got.append(name))
	bar.speed_chosen.connect(func(index: int) -> void: got.append(index))
	bar.alerts_pressed.connect(func() -> void: got.append("alerts"))
	bar.menu_pressed.connect(func() -> void: got.append("menu"))
	bar.scene_buttons["rack"].pressed.emit()
	bar.speed_buttons[4].pressed.emit()
	bar.alert_button.pressed.emit()
	bar.menu_button.pressed.emit()
	equal(got, ["rack", 4, "alerts", "menu"], "the signals")
	equal(bar.speed_buttons.size(), SimClock.SPEEDS.size(), "one button for each speed")
	bar.free()


func test_text_of_the_bar_is_easy_to_read() -> void:
	for pair: Array in [
		[StatusSkin.K0, Metal.PLATE], [StatusSkin.K0, Metal.KEY], [StatusSkin.K0, Metal.KEY_DOWN],
		[StatusSkin.K0, Tone.SPOT], [Metal.TAPE_TEXT, Tone.NIGHT_2], [Tone.PRINT, Tone.PAPER],
		[Tone.PAPER, Tone.RED_PRINT], [StatusSkin.K0, Tone.RED], [Tone.RED_PRINT, Metal.PLATE],
		[Shutters.TEXT, Shutters.GRAY], [Tone.RED_PRINT, Shutters.FIELD],
		[StatusSkin.OFF_TEXT, Shutters.GLASS_OFF], [Tone.BONE, Metal.STEEL_HIGH],
	]:
		check(Tone.contrast(pair[0], pair[1]) >= 4.5, "%s on %s: %.1f" % [
			pair[0], pair[1], Tone.contrast(pair[0], pair[1])])
