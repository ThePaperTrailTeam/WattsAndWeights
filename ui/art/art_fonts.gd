class_name ArtFonts
extends RefCounted
## The type of the art style of version 0.2. All files have the SIL Open Font License 1.1,
## and the license texts are beside them.
## Barlow: the plain sans of the text, and its narrow cut for the heads.
## Caladea: the serif of the printed page. Courier Prime: the typewriter of numbers,
## plates, and receipts. Kalam: the handwriting of the owner.

const DIR: String = "res://ui/art/fonts/"

static var _cache: Dictionary[String, Font] = {}


## The narrow head type, for capital letters, with a small space between them.
static func head() -> Font:
	var key: String = "head"
	if not _cache.has(key):
		var font: FontVariation = FontVariation.new()
		font.base_font = _file("BarlowCondensed-SemiBold")
		font.spacing_glyph = 1
		_cache[key] = font
	return _cache[key]


## The narrow head type with no added space, for large sizes.
static func head_tight() -> Font:
	return _file("BarlowCondensed-SemiBold")


static func sans() -> Font:
	return _file("Barlow-Regular")


static func sans_medium() -> Font:
	return _file("Barlow-Medium")


static func sans_bold() -> Font:
	return _file("Barlow-Bold")


static func serif() -> Font:
	return _file("Caladea-Regular")


static func serif_bold() -> Font:
	return _file("Caladea-Bold")


static func serif_italic() -> Font:
	return _file("Caladea-Italic")


static func typed() -> Font:
	return _file("CourierPrime-Regular")


static func typed_bold() -> Font:
	return _file("CourierPrime-Bold")


static func hand() -> Font:
	return _file("Kalam-Regular")


static func _file(name: String) -> Font:
	if not _cache.has(name):
		_cache[name] = load(DIR + name + ".ttf") as Font
	return _cache[name]
