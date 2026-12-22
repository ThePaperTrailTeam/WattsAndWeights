class_name KeyHints
extends Control
## The letters A, W, D, and S at the sides of the view to which they lead. A letter is faint,
## and it goes away for ever after its first use. `GameSettings` remembers the used letters.

## The side of each letter: a share of the view, and the steps from there.
const PLACES: Dictionary[String, Array] = {
	"a": [Vector2(0.0, 0.5), Vector2(46.0, 0.0)], "w": [Vector2(0.5, 0.0), Vector2(0.0, 44.0)],
	"d": [Vector2(1.0, 0.5), Vector2(-46.0, 0.0)], "s": [Vector2(0.5, 1.0), Vector2(0.0, -50.0)],
}
const WORDS: Dictionary[String, String] = {
	"a": "PC", "w": "Rack", "d": "Workshop", "s": "Back"}
const SCENES: Dictionary[String, String] = {
	"computer": "a", "rack": "w", "workshop": "d", "garage": "s"}
const FAINT: float = 0.72

## The letters that show now.
var letters: Array[String] = []

var _place: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


## The garage shows the three ways out, and each other place shows only the way back.
func show_place(place: String, used: String) -> void:
	var wanted: Array[String] = []
	for letter: String in (["a", "w", "d"] if place == "garage" else ["s"]):
		if not used.contains(letter):
			wanted.append(letter)
	if wanted != letters or place != _place:
		letters = wanted
		_place = place
		queue_redraw()


## The middle of a letter.
func spot(letter: String) -> Vector2:
	if _place == "computer":
		# The screen of the computer fills the middle, so the letter stands on the desk.
		return size - Vector2(60.0, 50.0)
	return size * (PLACES[letter][0] as Vector2) + (PLACES[letter][1] as Vector2)


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	for letter: String in letters:
		var at: Vector2 = spot(letter)
		ink.box(Rect2(at - Vector2(17.0, 17.0), Vector2(34.0, 34.0)), Color(Tone.NIGHT_0, FAINT))
		ink.frame(Rect2(at - Vector2(17.0, 17.0), Vector2(34.0, 34.0)), Color(Tone.BONE, 0.6), 1.5)
		ink.text_center(ArtFonts.sans_bold(), at + Vector2(0.0, 6.5), letter.to_upper(), 18, Tone.BONE)
		var wide: float = Ink.width_of(ArtFonts.sans_medium(), WORDS[letter], 12) + 10.0
		ink.box(Rect2(at + Vector2(-wide / 2.0, 20.0), Vector2(wide, 17.0)), Color(Tone.NIGHT_0, FAINT))
		ink.text_center(ArtFonts.sans_medium(), at + Vector2(0.0, 33.0), WORDS[letter], 12, Tone.BONE)
