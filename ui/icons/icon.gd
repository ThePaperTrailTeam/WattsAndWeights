class_name Icon
extends Control
## One vector icon that the code draws. It stays sharp at each screen size.
##
## As a control: `var icon := Icon.new()`, then set `kind` and `color`.
## On a button: `button.icon = Icon.texture("check")`. The theme gives it the text color.

## The side of the grid on which each icon is drawn.
const GRID: int = 24

## The shape of each icon as SVG elements on a grid of 24 x 24. The lines are white.
const KINDS: Dictionary[String, String] = {
	"power": '<path d="M13 2.5 5.5 13.5H11l-1 8 7.5-11H12z"/>',
	"pause": '<rect x="7" y="5.5" width="3" height="13" rx=".5" fill="#fff"/><rect x="14" y="5.5" width="3" height="13" rx=".5" fill="#fff"/>',
	"warning": '<path d="M12 3.5 2.5 20h19z"/><path d="M12 10v4.5M12 17.2h.01"/>',
	"settings": '<path d="M10.1 4.9 L10.5 2.2 L13.5 2.2 L13.9 4.9 L15.7 5.7 L17.9 4.0 L20.0 6.1 L18.3 8.4 L19.1 10.1 L21.8 10.5 L21.8 13.5 L19.1 13.9 L18.3 15.6 L20.0 17.9 L17.9 20.0 L15.7 18.3 L13.9 19.1 L13.5 21.8 L10.5 21.8 L10.1 19.1 L8.4 18.3 L6.1 20.0 L4.0 17.9 L5.7 15.6 L4.9 13.9 L2.2 13.5 L2.2 10.5 L4.9 10.1 L5.7 8.3 L4.0 6.1 L6.1 4.0 L8.3 5.7z"/><circle cx="12" cy="12" r="3"/>',
	"check": '<path d="M5 12.5l4.5 4.5L19 7"/>',
	"info": '<circle cx="12" cy="12" r="9"/><path d="M12 11v5.5M12 7.6h.01"/>',
	"forward": '<path d="M9.5 5.5 16 12l-6.5 6.5"/>',
}

## The name of the icon. It is a key of `KINDS`.
@export var kind: String = "warning":
	set(value):
		kind = value
		queue_redraw()

@export var color: Color = Palette.TEXT:
	set(value):
		color = value
		queue_redraw()

## The smallest side of the control in pixels at 1280 x 720.
@export var side: int = 20:
	set(value):
		side = value
		update_minimum_size()

static var _textures: Dictionary[String, Texture2D] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	return Vector2(side, side)


func _draw() -> void:
	var length: float = minf(size.x, size.y)
	var picture: Texture2D = texture(kind, roundi(length))
	if picture != null:
		var square: Vector2 = Vector2(length, length)
		draw_texture_rect(picture, Rect2((size - square) / 2.0, square), false, color)


## The white picture of one icon, or null if no icon has this name.
## A control that shows it gives it a color.
static func texture(name: String, side_px: int = 20) -> Texture2D:
	if not KINDS.has(name) or side_px <= 0:
		return null
	var key: String = "%s %d" % [name, side_px]
	if not _textures.has(key):
		var source: String = (
				'<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
				+ '<g fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" '
				+ 'stroke-linejoin="round">%s</g></svg>'
		) % [side_px, side_px, GRID, GRID, KINDS[name]]
		_textures[key] = DPITexture.create_from_string(source)
	return _textures[key]
