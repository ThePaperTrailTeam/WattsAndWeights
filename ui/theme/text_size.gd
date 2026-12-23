class_name TextSize
extends RefCounted
## The setting for large text. It raises each small size by two pixels, and a title keeps its
## size. A theme gets it with `fill`, and a text that a control draws itself uses `px`.

## Text above this size is large already.
const SMALL: int = 15
const MORE: int = 2
const META: String = "usual_sizes"

static var is_large: bool = false


## The size to draw for a size of the design.
static func px(size: int) -> int:
	return size + MORE if is_large and size <= SMALL else size


## Gives a theme the sizes of now. It can come many times for the same theme.
static func fill(theme: Theme) -> void:
	if theme == null:
		return
	if not theme.has_meta(META):
		var usual: Dictionary = {"": {"": theme.default_font_size}}
		for type: String in theme.get_font_size_type_list():
			usual[type] = {}
			for name: String in theme.get_font_size_list(type):
				usual[type][name] = theme.get_font_size(name, type)
		theme.set_meta(META, usual)
	var sizes: Dictionary = theme.get_meta(META)
	for type: String in sizes:
		for name: String in sizes[type]:
			if type.is_empty():
				theme.default_font_size = px(sizes[type][name])
			else:
				theme.set_font_size(name, type, px(sizes[type][name]))
