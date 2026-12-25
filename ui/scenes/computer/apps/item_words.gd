class_name ItemWords
extends RefCounted
## The items of the store in plain words: their kind, and what they do in the game.

const KINDS: Dictionary[String, String] = {
	"scheme": "Colors", "wallpaper": "Wallpaper", "cursor": "Pointer", "saver": "Screen saver",
	"desk": "For the desk", "program": "Program", "joke": "Program",
	"garage": "For the garage",
}
## The looks that each player has from the start.
const STANDARD: Dictionary[String, String] = {
	"scheme_slat": "Slat Gray", "wall_shutter": "Closed Shutter", "cursor_arrow": "Small Arrow",
	"saver_none": "No screen saver",
}
## The effect of a value with more of it, and with less of it.
const EFFECTS: Dictionary[String, Array] = {
	"user_growth": ["New users arrive %s percent faster.", "New users arrive %s percent slower."],
	"training_speed": ["Each training goes %s percent faster.",
		"Each training goes %s percent slower."],
	"idle_watts": ["A PC with no job draws %s percent more power.",
		"A PC with no job draws %s percent less power."],
	"room_heat": ["Your PCs make the garage %s percent warmer.",
		"Your PCs heat the garage %s percent less."],
	"sell_share": ["You get %s percent more money for a part that you sell.",
		"You get %s percent less money for a part that you sell."],
}
const NO_EFFECT: String = "It has no effect on the game."
const LOOKS: Dictionary[String, String] = {
	"scheme": "It changes the colors of the windows.",
	"wallpaper": "It changes the picture behind the windows.",
	"cursor": "It changes the pointer at this computer.",
	"saver": "It starts after one minute with no input.",
}


## What the item does, with its number.
static func effect(item: StoreItem) -> String:
	if LOOKS.has(item.kind):
		return "%s Only for the look. %s" % [LOOKS[item.kind], NO_EFFECT]
	if item.id == "desk_monitor":
		return "Three windows can be on the screen at the same time, and not only two."
	if item.kind == "garage":
		return _garage_effect(item)
	if EFFECTS.has(item.value):
		return EFFECTS[item.value][0 if item.amount > 0.0 else 1] % \
				UiKit.number(absf(item.amount) * 100.0, 1)
	return "Only for fun. " + NO_EFFECT


static func _garage_effect(item: StoreItem) -> String:
	var texts: PackedStringArray = PackedStringArray()
	if item.room_cut > 0.0:
		texts.append("Your PCs heat the garage %s percent less." % \
				UiKit.number(item.room_cut * 100.0, 1))
	if item.machine_cut > 0.0:
		texts.append("Each PC heats itself %s percent less." % \
				UiKit.number(item.machine_cut * 100.0, 1))
	if item.limit_w > 0.0:
		texts.append("The breaker holds %s W more." % UiKit.count(roundi(item.limit_w)))
	if item.ports > 0:
		texts.append("The router gets %d ports more. Each PC that serves needs one." % item.ports)
	if item.watts > 0.0:
		texts.append("It draws %s W." % UiKit.count(roundi(item.watts)))
	return " ".join(texts)


static func is_look(item: StoreItem) -> bool:
	return LOOKS.has(item.kind)


## The name of a look, also of one that is not in the store.
static func look_name(catalog: ItemCatalog, id: String) -> String:
	var item: StoreItem = catalog.find(id)
	return STANDARD.get(id, id) if item == null else item.name
