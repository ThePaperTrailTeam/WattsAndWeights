class_name Palette
extends RefCounted
## The colors and the sizes of `ThemeBuilder`, and the spacing steps of each screen. The
## pictures take their colors from `Tone`.

# Surfaces, from the darkest to the lightest. Text goes on these.
const BG: Color = Color("14110e")
const PANEL_LOW: Color = Color("0f0d0b")
const PANEL: Color = Color("1c1814")
const PANEL_HIGH: Color = Color("27211b")
const PANEL_TOP: Color = Color("332b23")
const PANELS: Array[Color] = [BG, PANEL_LOW, PANEL, PANEL_HIGH, PANEL_TOP]

## The dark behind the room. No text goes on it.
const NIGHT: Color = Color("090807")
const SHADOW: Color = Color("000000")

# Lines around and between surfaces.
const LINE: Color = Color("3b3128")
const LINE_HIGH: Color = Color("5e4e3e")

# Text.
const TEXT: Color = Color("f4ebdc")
const TEXT_DIM: Color = Color("c6b7a2")
## Only for a control that is off. It is not easy to read, and that is the purpose.
const TEXT_OFF: Color = Color("7c6f60")
## Text on an amber surface.
const TEXT_DARK: Color = Color("1b130a")

# The lamp. Amber shows a selection, a focus, and the primary action.
const AMBER: Color = Color("ffb443")
const AMBER_HIGH: Color = Color("ffd68c")
const AMBER_DEEP: Color = Color("dd922c")
const AMBER_LOW: Color = Color("a8651b")
## A dark surface with the lamp on it.
const AMBER_SHADE: Color = Color("3a2812")

# Signals.
const WARN: Color = Color("ffd04f")
const BAD: Color = Color("ff6654")
const BAD_LOW: Color = Color("5a211a")
const BAD_SHADE: Color = Color("3a1612")

## One trim color for each part. The id of the part selects it.
## No trim is red, because red means full load or a refused part.
const TRIMS: Array[Color] = [
	Color("e98f3a"), Color("d9c24a"), Color("6fc46a"), Color("48b9c9"),
	Color("5b86e0"), Color("a674dc"), Color("d86aa5"),
]

# Spacing steps in pixels at 1280 x 720. Use no other distance between controls.
const SPACE: Array[int] = [4, 8, 12, 16, 24, 32]
const S4: int = 4
const S8: int = 8
const S12: int = 12
const S16: int = 16

# Corner sizes.
const CORNER_SMALL: int = 4
const CORNER: int = 6
const CORNER_LARGE: int = 10

# Text sizes.
const FONT_SMALL: int = 12
const FONT_BODY: int = 14
const FONT_TITLE: int = 28

## The smallest side of a control that a person clicks.
const CLICK_SIZE: int = 32


## The same color with a new opacity.
static func fade(color: Color, opacity: float) -> Color:
	return Color(color.r, color.g, color.b, opacity)


## The trim color of a part. The same id always gives the same color.
static func trim(id: String) -> Color:
	var sum: int = 0
	for index: int in id.length():
		sum = (sum * 31 + id.unicode_at(index)) % 1000003
	return TRIMS[sum % TRIMS.size()]
