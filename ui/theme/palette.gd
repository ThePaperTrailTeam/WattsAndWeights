class_name Palette
extends RefCounted
## The only place with color values, spacing steps, corner sizes, and text sizes.
## The mood is a dark, warm garage at night. The machines give the strong light.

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

# The machines. Cyan is the light of a part that has power.
const CYAN: Color = Color("56e6d4")
const CYAN_LOW: Color = Color("1f7f78")

# Signals.
const GOOD: Color = Color("8adf6e")
const WARN: Color = Color("ffd04f")
const BAD: Color = Color("ff6654")
const BAD_LOW: Color = Color("5a211a")
const BAD_SHADE: Color = Color("3a1612")
const INFO: Color = Color("74bdff")

# Materials of the parts.
const STEEL_DARK: Color = Color("1b1d21")
const STEEL: Color = Color("2c2f35")
const STEEL_HIGH: Color = Color("454952")
const STEEL_EDGE: Color = Color("646a76")
const ALU: Color = Color("9a9fa8")
const ALU_HIGH: Color = Color("d5d9df")
const ALU_LOW: Color = Color("5d626b")
const COPPER: Color = Color("cf7f45")
const COPPER_LOW: Color = Color("8a4c25")
const GOLD: Color = Color("eabf55")
const GOLD_LOW: Color = Color("9a742a")
const BOARD: Color = Color("14231f")
const BOARD_HIGH: Color = Color("1e3a32")
const BOARD_LINE: Color = Color("2d5648")
const PLASTIC: Color = Color("0c0d0f")
const PLASTIC_HIGH: Color = Color("3a3d44")
const PAPER: Color = Color("e9e1d0")
const PAPER_LOW: Color = Color("b9ae98")
const INK: Color = Color("23201c")
const GLASS: Color = Color("9fd8ff")

# The room, in full light. The light of the room makes these colors darker.
const BRICK: Color = Color("a85c45")
const BRICK_HIGH: Color = Color("bd7153")
const BRICK_LOW: Color = Color("8c4937")
const MORTAR: Color = Color("5e4c42")
const CONCRETE: Color = Color("a29b92")
const CONCRETE_LOW: Color = Color("7b756d")
const CONCRETE_LINE: Color = Color("5f5a54")
const WOOD: Color = Color("b98654")
const WOOD_HIGH: Color = Color("d8a972")
const WOOD_LOW: Color = Color("86592f")
const BOARD_WALL: Color = Color("a8855a")
const DOOR: Color = Color("93a097")
const DOOR_LOW: Color = Color("6c7a72")
const CARTON: Color = Color("be9a6c")
const CARTON_LOW: Color = Color("94744c")
const RUBBER: Color = Color("262320")
const MOWER: Color = Color("66a44f")
const MOWER_LOW: Color = Color("3f6f33")
const ENAMEL: Color = Color("2f5d50")

# The sky in the window.
const SKY_NIGHT_TOP: Color = Color("080c26")
const SKY_NIGHT_LOW: Color = Color("1b2750")
const SKY_DAY_TOP: Color = Color("4c98de")
const SKY_DAY_LOW: Color = Color("c4e6f6")
const SKY_DUSK_TOP: Color = Color("3d3a7a")
const SKY_DUSK_LOW: Color = Color("f59c5c")
const MOON: Color = Color("f3f1dd")
const SUN: Color = Color("fff4c8")

# The light of the room. A surface in full light shows its own color.
const LIGHT_LAMP: Color = Color("ffd49a")
const LIGHT_MOON: Color = Color("6f8ad6")
const LIGHT_SUN: Color = Color("fff0d2")
const LIGHT_SCREEN: Color = Color("7fe0c8")
## The light in the room at night, by day, and at night with the breaker off.
const SHADE_NIGHT: Color = Color("2d3246")
const SHADE_DAY: Color = Color("9c9a92")
const SHADE_OFF: Color = Color("0d0f18")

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
const S24: int = 24
const S32: int = 32

# Corner sizes.
const CORNER_SMALL: int = 4
const CORNER: int = 6
const CORNER_LARGE: int = 10

# Text sizes.
const FONT_SMALL: int = 12
const FONT_BODY: int = 14
const FONT_HEAD: int = 18
const FONT_TITLE: int = 28
const FONT_HUGE: int = 44

## The smallest side of a control that a person clicks.
const CLICK_SIZE: int = 32


## The same color with a new opacity.
static func fade(color: Color, opacity: float) -> Color:
	return Color(color.r, color.g, color.b, opacity)


## A color between two colors. A `share` of 0 gives `from`.
static func mix(from: Color, to: Color, share: float) -> Color:
	return from.lerp(to, clampf(share, 0.0, 1.0))


## The color of a light for a load from 0 to 1: cyan, then amber, then red.
static func load_color(load_share: float) -> Color:
	var share: float = clampf(load_share, 0.0, 1.0)
	if share < 0.6:
		return mix(CYAN, AMBER, share / 0.6)
	return mix(AMBER, BAD, (share - 0.6) / 0.4)


## The trim color of a part. The same id always gives the same color.
static func trim(id: String) -> Color:
	var sum: int = 0
	for index: int in id.length():
		sum = (sum * 31 + id.unicode_at(index)) % 1000003
	return TRIMS[sum % TRIMS.size()]
