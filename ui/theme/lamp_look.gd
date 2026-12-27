class_name LampLook
extends RefCounted
## Two settings for all small lights and signals: colors that a color-blind player can tell apart, and no flashes.

## The safe colors: blue for good, yellow for a training, white for a rental, and orange for a problem. Red and
## green are never the only difference.
const GOOD: Color = Color(0.25, 0.55, 1.0)
const TRAIN: Color = Color(1.0, 0.86, 0.12)
const RENT: Color = Color(0.95, 0.95, 1.0)
const BAD: Color = Color(1.0, 0.36, 0.0)
const START: Color = Color(0.2, 0.95, 1.0)

static var is_safe: bool = false
static var is_steady: bool = false


static func of(usual: Color, safe: Color) -> Color:
	return safe if is_safe else usual
