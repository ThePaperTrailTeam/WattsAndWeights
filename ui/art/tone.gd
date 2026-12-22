class_name Tone
extends RefCounted
## The flat colors of the art style of version 0.2. A picture uses no other color and no
## soft change between two colors.

## The dark room: three inks, the bone color of light, and a tint for small heads.
const NIGHT_0: Color = Color("0b0f14")
const NIGHT_1: Color = Color("18222d")
const NIGHT_2: Color = Color("34495b")
const BONE: Color = Color("e9dfc6")
const TINT: Color = Color("9fb0bd")
## The spot color of all scenes, and its dark side.
const SPOT: Color = Color("f4b223")
const SPOT_LOW: Color = Color("9a6d12")
## A warning or full load, and no other thing.
const RED: Color = Color("e5483a")

## The printed page: paper, one dark ink, blue, and yellow.
const PAPER: Color = Color("e9e1cc")
const PAPER_OLD: Color = Color("d9cfb4")
const PRINT: Color = Color("1a1c22")
const BLUE: Color = Color("1f4f70")
const BLUE_HIGH: Color = Color("2b5d80")
const YELLOW: Color = Color("f0b93a")
const RED_PRINT: Color = Color("b3261a")
const PEN: Color = Color("1d3f8f")

## The materials of the parts.
const GRAPHITE: Color = Color("2a2e35")
const GRAPHITE_HIGH: Color = Color("404650")
const BLADE: Color = Color("6a727d")
const STEEL: Color = Color("b4bac0")
const STEEL_LOW: Color = Color("848b93")
const GOLD: Color = Color("d9aa3e")
const COPPER: Color = Color("c97c40")
const BOARD_GREEN: Color = Color("1f5a45")
const BOARD_DARK: Color = Color("20262b")
const TRACE: Color = Color("3a454d")
const SLOT: Color = Color("101216")
const SHELL: Color = Color("3d434b")
const INSIDE: Color = Color("15181c")
const BAY: Color = Color("1d2126")
## A light that is off.
const UNLIT: Color = Color("3a3f46")
## The one hard shadow of a raised shape.
const SHADE: Color = Color(0.02, 0.03, 0.05, 0.34)


## The contrast of two colors, from 1 to 21. Text needs 4.5 or more.
static func contrast(a: Color, b: Color) -> float:
	var light: float = maxf(_luminance(a), _luminance(b))
	var dark: float = minf(_luminance(a), _luminance(b))
	return (light + 0.05) / (dark + 0.05)


static func _luminance(color: Color) -> float:
	var sum: float = 0.0
	var weights: Array[float] = [0.2126, 0.7152, 0.0722]
	var parts: Array[float] = [color.r, color.g, color.b]
	for index: int in 3:
		var value: float = parts[index]
		sum += weights[index] * (value / 12.92 if value <= 0.03928 else pow((value + 0.055) / 1.055, 2.4))
	return sum
