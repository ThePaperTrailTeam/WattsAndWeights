class_name OsScheme
extends RefCounted
## One color scheme of Shutters 99. The windows, the old controls, and the status bar of the
## computer take their colors from it. A scheme changes no size and no place.

const STANDARD: String = "scheme_slat"

var id: String = STANDARD
var name: String = "Slat Gray"
## The surface of a window and of a button, and the same surface below the pointer.
var face: Color = Color("c6c3b8")
var face_high: Color = Color("d8d5ca")
## The bevel: the light side, the soft shadow, and the hard outer shadow.
var light: Color = Color("f6f3e8")
var shadow: Color = Color("8a877d")
var dark: Color = Color("22231f")
var text: Color = Color("14151a")
## The ground of a list, a text field, and a number.
var field: Color = Color("fbf9f1")
## The title bar of the front window, and of each other window.
var title: Color = Color("1f4f70")
var title_off: Color = Color("6d685f")
var title_text: Color = Color("f6f3e8")
var select: Color = Color("1f4f70")
var select_text: Color = Color("f6f3e8")
## The color of the wallpaper, and the names of the icons on it.
var wall: Color = Color("35706f")
var wall_text: Color = Color("ffffff")
## The text of a warning on `face` and on `field`. It is red in each scheme.
var bad: Color = Color("930f07")

static var _all: Array[OsScheme] = []


static func standard() -> OsScheme:
	return all()[0]


static func all() -> Array[OsScheme]:
	if _all.is_empty():
		_all = [OsScheme.new()]
	return _all


## The scheme with this id, or the standard one.
static func find(scheme_id: String) -> OsScheme:
	for scheme: OsScheme in all():
		if scheme.id == scheme_id:
			return scheme
	return standard()


## The color of text that is less important, or of a control that is off. It is still easy
## to read on `face`, on `face_high`, and on `field`.
func quiet() -> Color:
	var step: float = 0.5
	while step > 0.0 and minf(Tone.contrast(text.lerp(face, step), face),
			Tone.contrast(text.lerp(face, step), face_high)) < 4.6:
		step -= 0.02
	return text.lerp(face, maxf(step, 0.0))
