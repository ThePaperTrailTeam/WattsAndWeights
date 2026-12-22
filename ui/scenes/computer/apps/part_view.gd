class_name PartView
extends TextureRect
## The picture of one part in a program of the computer. It comes from the 3D shape of the
## part, so the part looks the same in the shop, in the inventory, and on the bench.

## Two times the size of the largest place, so that the picture is sharp on a large screen. All
## places use one size, so each part draws one time only.
const PIXELS: Vector2i = Vector2i(448, 320)

var part: Part:
	set(value):
		if value != part:
			part = value
			texture = null if part == null else PartPictures.picture(part, PIXELS)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
