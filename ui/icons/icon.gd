class_name Icon
extends Control
## One vector icon that the code draws. It stays sharp at each screen size.
##
## As a control: `var icon := Icon.new()`, then set `kind` and `color`.
## On a button: `button.icon = Icon.texture("shop")`. The theme gives it the text color.

## The side of the grid on which each icon is drawn.
const GRID: int = 24

## The shape of each icon as SVG elements on a grid of 24 x 24. The lines are white.
const KINDS: Dictionary[String, String] = {
	"cash": '<circle cx="12" cy="12" r="9"/><path d="M14.8 9.3c-.5-.9-1.5-1.4-2.8-1.4-1.7 0-2.9.8-2.9 2 0 1.3 1.2 1.8 2.9 2.1 1.7.3 2.9.9 2.9 2.2 0 1.2-1.2 2-2.9 2-1.3 0-2.4-.6-2.9-1.5M12 6v1.9M12 16.2V18"/>',
	"power": '<path d="M13 2.5 5.5 13.5H11l-1 8 7.5-11H12z"/>',
	"temperature": '<path d="M10 5a2 2 0 0 1 4 0v8.6a4.5 4.5 0 1 1-4 0z"/><path d="M12 9v6.5"/><circle cx="12" cy="17.2" r="1.4" fill="#fff"/>',
	"date": '<rect x="3.5" y="5" width="17" height="15.5" rx="2.5"/><path d="M3.5 10h17M8 3v4M16 3v4M8 14h.01M12 14h.01M16 14h.01M8 17.2h.01M12 17.2h.01"/>',
	"pause": '<rect x="7" y="5.5" width="3" height="13" rx=".5" fill="#fff"/><rect x="14" y="5.5" width="3" height="13" rx=".5" fill="#fff"/>',
	"play": '<path d="M8 5.5v13l10.5-6.5z" fill="#fff"/>',
	"fast": '<path d="M4.5 6.5v11l8-5.5zM13 6.5v11l8-5.5z" fill="#fff"/>',
	"shop": '<path d="M2.5 4h2.6l2.3 10.6h10.2l2.1-7.4H6.1"/><circle cx="9" cy="18.6" r="1.5"/><circle cx="16.6" cy="18.6" r="1.5"/>',
	"workbench": '<path d="M20.98 7.89A4.5 4.5 0 1 1 16.11 3.02L16.3 6.4 17.6 7.7z"/><path d="M13.2 10.8 5.6 18.4" stroke-width="3.2"/>',
	"pc": '<rect x="6.5" y="3" width="11" height="18" rx="2"/><path d="M9.5 6.8h5M9.5 17.5h.01"/><circle cx="12" cy="12.3" r="2.3"/>',
	"train": '<path d="M7 7v10M4 9.5v5M17 7v10M20 9.5v5M7 12h10"/>',
	"model": '<path d="M12 3.5 3 8.2l9 4.7 9-4.7zM3 12.4l9 4.7 9-4.7M3 16.4l9 4.7 9-4.7"/>',
	"chat": '<path d="M4 5h16v11H11l-4.5 4v-4H4z"/><path d="M8 9.2h8M8 12.2h5"/>',
	"warning": '<path d="M12 3.5 2.5 20h19z"/><path d="M12 10v4.5M12 17.2h.01"/>',
	"lock": '<rect x="5" y="10.5" width="14" height="10" rx="2"/><path d="M8 10.5V8a4 4 0 0 1 8 0v2.5M12 14.5v2"/>',
	"unlock": '<rect x="5" y="10.5" width="14" height="10" rx="2"/><path d="M8 10.5V8a4 4 0 0 1 7.7-1.5M12 14.5v2"/>',
	"close": '<path d="M6 6l12 12M18 6 6 18"/>',
	"search": '<circle cx="10.5" cy="10.5" r="6.5"/><path d="M15.5 15.5l5 5"/>',
	"settings": '<path d="M10.1 4.9 L10.5 2.2 L13.5 2.2 L13.9 4.9 L15.7 5.7 L17.9 4.0 L20.0 6.1 L18.3 8.4 L19.1 10.1 L21.8 10.5 L21.8 13.5 L19.1 13.9 L18.3 15.6 L20.0 17.9 L17.9 20.0 L15.7 18.3 L13.9 19.1 L13.5 21.8 L10.5 21.8 L10.1 19.1 L8.4 18.3 L6.1 20.0 L4.0 17.9 L5.7 15.6 L4.9 13.9 L2.2 13.5 L2.2 10.5 L4.9 10.1 L5.7 8.3 L4.0 6.1 L6.1 4.0 L8.3 5.7z"/><circle cx="12" cy="12" r="3"/>',
	"save": '<path d="M5.5 3.5h10.6l4.4 4.4v11.1a1.5 1.5 0 0 1-1.5 1.5H5.5A1.5 1.5 0 0 1 4 19V5a1.5 1.5 0 0 1 1.5-1.5z"/><path d="M8 3.5v5h7v-5M7.5 20.5v-7h9v7"/>',
	"check": '<path d="M5 12.5l4.5 4.5L19 7"/>',
	"plus": '<path d="M12 5v14M5 12h14"/>',
	"minus": '<path d="M5 12h14"/>',
	"info": '<circle cx="12" cy="12" r="9"/><path d="M12 11v5.5M12 7.6h.01"/>',
	"users": '<circle cx="9" cy="8.5" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0M16 5.3a3.5 3.5 0 0 1 0 6.4M18.5 14.6a6.5 6.5 0 0 1 3 5.4"/>',
	"chart": '<path d="M4 4v16h16M8 15.5l3.5-4.5 3.5 2.5L19.5 7"/>',
	"heat": '<path d="M12 3c.5 3.5 5.5 5.5 5.5 11a5.5 5.5 0 0 1-11 0c0-2 .8-3.6 2-5 .3 1.6 1 2.6 2 3 .2-3 .5-6 1.5-9z"/>',
	"room": '<path d="M3 10.5 12 4l9 6.5V20H3zM7 20v-6h10v6M7 17h10"/>',
	"chip": '<rect x="6.5" y="6.5" width="11" height="11" rx="1.5"/><path d="M9.5 3v3.5M14.5 3v3.5M9.5 17.5V21M14.5 17.5V21M3 9.5h3.5M3 14.5h3.5M17.5 9.5H21M17.5 14.5H21"/>',
	"star": '<path d="M12 3.5l2.6 5.4 5.9.8-4.3 4.1 1 5.9-5.2-2.8-5.2 2.8 1-5.9L3.5 9.7l5.9-.8z"/>',
	"sound": '<path d="M4 9.5v5h3.5l5 4v-13l-5 4zM16 9a4.2 4.2 0 0 1 0 6M18.6 6.5a7.8 7.8 0 0 1 0 11"/>',
	"music": '<path d="M9 18V5.5l10-2V16"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="16.5" cy="16" r="2.5"/>',
	"trash": '<path d="M4.5 6.5h15M9.5 6.5V4h5v2.5M6.5 6.5l.8 13.5h9.4l.8-13.5M10 10.5v6M14 10.5v6"/>',
	"back": '<path d="M14.5 5.5 8 12l6.5 6.5"/>',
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
