class_name ProgramApp
extends OsApp
## A program from the store. A useful one works all the time, and its window only says what
## it does. A joke program runs: it has a progress bar and a message box, and it changes
## nothing in the game.

## The seconds of one run.
const SECONDS: float = 4.0
## What a joke program says while its bar moves.
const STEPS: Dictionary[String, Array] = {
	"joke_memory": ["Looking for memory...", "Downloading 0 MB...", "Counting the memory..."],
	"joke_registry": ["Looking for problems...", "Making more problems...", "Polishing..."],
	"joke_toolbar": ["Adding buttons...", "Adding a button for the buttons...", "Being helpful..."],
}

## The texts of the message boxes: `title`, `text`, and `buttons`. `Main` reads them.
var boxes: Array = []
## One dry line about the program.
var line: String = "":
	set(value):
		line = value
		line_label.text = value

var line_label: Label
var step_label: Label
var bar: ProgressBar
var run_button: Button
var is_running: bool = false

var _state: GameState
var _seconds: float = 0.0
var _next_box: int = 0


func _init(item: StoreItem) -> void:
	app_id = item.id
	title = item.name
	var is_joke: bool = STEPS.has(item.id)
	first_size = Vector2(430.0, 262.0 if is_joke else 176.0)
	smallest = Vector2(380.0, first_size.y)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(10)
	margin.add_child(body)
	var head: HBoxContainer = UiKit.row(14)
	body.add_child(head)
	var picture: OsDesktop.Picture = OsDesktop.Picture.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2(48.0, 48.0)
	picture.paint = func(ink: Ink) -> void:
		OsIcons.draw(ink, app_id, Rect2(0.0, 0.0, 48.0, 48.0),
				OsScheme.find(_state.active["scheme"]))
	head.add_child(picture)
	var texts: VBoxContainer = UiKit.column(4)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(texts)
	texts.add_child(UiKit.label(item.name, "HeadLabel"))
	texts.add_child(UiKit.paragraph(ItemWords.effect(item)))
	line_label = UiKit.paragraph("", "DimLabel")
	texts.add_child(line_label)
	step_label = UiKit.label("")
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 20.0
	run_button = UiKit.button("Run", "", "PrimaryButton")
	run_button.custom_minimum_size.x = 110.0
	run_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	run_button.pressed.connect(func() -> void:
		if is_running:
			stop()
		else:
			run())
	if is_joke:
		body.add_child(UiKit.spring())
	else:
		body.add_child(UiKit.paragraph("It works all the time, also with this window closed."))
	for control: Control in [step_label, bar, run_button]:
		control.visible = is_joke
		body.add_child(control)
	stop()


func bind(state: GameState) -> void:
	_state = state
	_next_box = 0
	stop()


func leave_screen() -> void:
	stop()


func run() -> void:
	_seconds = 0.0
	is_running = true
	run_button.text = "Stop"
	advance(0.0)


## Ends a run with no message.
func stop() -> void:
	is_running = false
	bar.value = 0.0
	step_label.text = "Ready."
	run_button.text = "Run"


## Lets the time of a run go on. The engine calls it for each frame.
func advance(delta: float) -> void:
	if not is_running:
		return
	_seconds += delta
	var share: float = minf(_seconds / SECONDS, 1.0)
	bar.value = share * 100.0
	if share < 1.0:
		var steps: Array = STEPS[app_id]
		step_label.text = steps[floori(share * float(steps.size()))]
		return
	stop()
	if not boxes.is_empty():
		var box: Dictionary = boxes[_next_box % boxes.size()]
		_next_box += 1
		ask(box["title"], box["text"], PackedStringArray(box["buttons"]))


func _process(delta: float) -> void:
	advance(delta)
