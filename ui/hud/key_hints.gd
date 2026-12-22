class_name KeyHints
extends Control
## The letters A, W, D, and S at the sides of the view to which they lead. A letter is faint,
## and it goes away for ever after the first use of its key. `GameSettings` remembers the used
## letters. A click on a letter does the same as its key, so a player with only a mouse keeps
## all letters.

signal pressed(scene: String)

const WORDS: Dictionary[String, String] = {
	"a": "PC", "w": "Rack", "d": "Workshop", "s": "Back"}
const SCENES: Dictionary[String, String] = {
	"computer": "a", "rack": "w", "workshop": "d", "garage": "s"}
const KEY: float = 34.0
const SIZE: Vector2 = Vector2(70.0, 54.0)
const FAINT: float = 0.72

## The letters that show now.
var letters: Array[String] = []
var keys: Dictionary[String, StatusBar.Item] = {}

var _place: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for scene: String in SCENES:
		var letter: String = SCENES[scene]
		var key: StatusBar.Item = StatusBar.Item.new()
		key.paint = _paint.bind(letter)
		key.focus_mode = Control.FOCUS_NONE
		key.size = SIZE
		key.visible = false
		key.pressed.connect(func() -> void: pressed.emit(scene))
		keys[letter] = key
		add_child(key)
	resized.connect(_layout)


## The garage shows the three ways out, and each other place shows only the way back.
func show_place(place: String, used: String) -> void:
	_place = place
	letters.clear()
	for letter: String in (["a", "w", "d"] if place == "garage" else ["s"]):
		if not used.contains(letter):
			letters.append(letter)
	for letter: String in keys:
		keys[letter].visible = letters.has(letter)
	_layout()


## The middle of a letter with its word.
func spot(letter: String) -> Vector2:
	match letter:
		"a":
			return Vector2(46.0, size.y / 2.0)
		"w":
			return Vector2(size.x / 2.0, 52.0)
		"d":
			return Vector2(size.x - 46.0, size.y / 2.0)
	match _place:
		"computer":
			# The screen fills the middle, so the letter stands beside it.
			return size - Vector2(56.0, 44.0)
		"workshop":
			# The free corner of the blueprint, beside the sign of the speed.
			return Vector2(200.0, 44.0)
		"rack":
			# The strip with the text of the guide is in the middle.
			return Vector2(62.0, size.y - 40.0)
	return Vector2(size.x / 2.0, size.y - 40.0)


func _layout() -> void:
	for letter: String in keys:
		keys[letter].position = (spot(letter) - SIZE / 2.0).round()


func _paint(ink: Ink, me: Button, letter: String) -> void:
	var middle: float = SIZE.x / 2.0
	var key: Rect2 = Rect2(middle - KEY / 2.0, 0.0, KEY, KEY)
	var ground: Color = Color(Tone.NIGHT_0, 1.0 if me.is_hovered() else FAINT)
	ink.box(key, ground)
	ink.frame(key, Color(Tone.BONE, 0.6), 1.5)
	ink.text_center(ArtFonts.sans_bold(), Vector2(middle, 23.5), letter.to_upper(), 18, Tone.BONE)
	var wide: float = Ink.width_of(ArtFonts.sans_medium(), WORDS[letter], 12) + 10.0
	ink.box(Rect2(middle - wide / 2.0, 37.0, wide, 17.0), ground)
	ink.text_center(ArtFonts.sans_medium(), Vector2(middle, 50.0), WORDS[letter], 12, Tone.BONE)
