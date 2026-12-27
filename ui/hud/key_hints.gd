class_name KeyHints
extends Control
## The letters A, W, D, and S at the sides of the view to which they lead. A letter is faint,
## and it goes away for ever after the first use of its key. `GameSettings` remembers the used
## letters. A click on a letter does the same as its key, so a player with only a mouse keeps
## all letters. A company with an office also has G, for the way between the garage and the office, and one
## with a hall has H, for the way between the garage and the hall. In each full room, the words of G and H are
## the two other places. These letters always stay, because the garage shows no other way out.

signal pressed(action: String)

const WORDS: Dictionary[String, String] = {
	"a": "PC", "w": "Rack", "d": "Workshop", "s": "Back", "g": "Office", "h": "Hall"}
const SCENES: Dictionary[String, String] = {
	"computer": "a", "rack": "w", "workshop": "d", "garage": "s", "office": "g", "hall": "h"}
## The full rooms. They have all ways, and each other place has only the way back.
const ROOMS: Array[String] = ["garage", "office", "hall"]
## The place of the near view of a rack in the office or in the hall, and of the control room.
const NEAR: String = "office_rack"
const KEY: float = 34.0
const SIZE: Vector2 = Vector2(70.0, 54.0)
const FAINT: float = 0.72
## From the middle of G to the middle of H.
const STEP: float = 84.0

## The letters that show now.
var letters: Array[String] = []
var keys: Dictionary[String, StatusBar.Item] = {}

var _place: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for scene: String in SCENES:
		var letter: String = SCENES[scene]
		var key: StatusBar.Item = StatusBar.Item.new()
		key.paint = _paint.bind(letter)
		key.focus_mode = Control.FOCUS_NONE
		key.size = SIZE
		key.visible = false
		key.pressed.connect(func() -> void: pressed.emit(scene))
		keys[letter] = key
		add_child(key)
	resized.connect(_layout)


## A full room shows the ways out, and each other place shows only the way back.
func show_place(place: String, used: String, has_office: bool = false, has_hall: bool = false) -> void:
	_place = place
	letters.clear()
	for letter: String in (["a", "w", "d"] if ROOMS.has(place) else ["s"]):
		if not used.contains(letter):
			letters.append(letter)
	if has_office and ROOMS.has(place):
		letters.append("g")
	if has_hall and ROOMS.has(place):
		letters.append("h")
	for letter: String in keys:
		keys[letter].visible = letters.has(letter)
		keys[letter].queue_redraw()
	_layout()


## The word of a letter.
func word(letter: String) -> String:
	var is_home: bool = (letter == "g" and _place == "office") or (letter == "h" and _place == "hall")
	return "Garage" if is_home else WORDS[letter]


## The middle of a letter with its word.
func spot(letter: String) -> Vector2:
	match letter:
		"a":
			return Vector2(46.0, size.y / 2.0)
		"w":
			if _place == "office":
				# Above the first rack.
				return Vector2(OfficeLayout.spot_rect("rack_1", size).get_center().x, 150.0)
			if _place == "hall":
				return Vector2(HallLayout.spot_rect("hall_1", size).get_center().x, 150.0)
			# On the top shelf of the rack, below the name of the shop on the wall.
			return Vector2(size.x / 2.0, 150.0)
		"d":
			return Vector2(size.x - 46.0, size.y / 2.0)
		"g":
			# On the mat of the office or of the hall, or on the floor of the garage.
			if _place == "office":
				return OfficeLayout.spot_rect("garage", size).get_center()
			if _place == "hall":
				return HallLayout.spot_rect("office", size).get_center()
			return Vector2(size.x / 2.0, size.y - 40.0)
		"h":
			# Beside G, on the side with more space.
			return spot("g") + Vector2(-STEP if _place == "hall" else STEP, 0.0)
	match _place:
		"computer":
			# The screen fills the middle, so the letter stands beside it.
			return size - Vector2(56.0, 44.0)
		"workshop":
			# The free corner below the sign of the speed.
			return Vector2(200.0, 44.0)
	return Vector2(size.x / 2.0, size.y - 40.0)


func _layout() -> void:
	for letter: String in keys:
		keys[letter].position = (spot(letter) - SIZE / 2.0).round()


func _paint(ink: Ink, me: Button, letter: String) -> void:
	var middle: float = SIZE.x / 2.0
	var key: Rect2 = Rect2(middle - KEY / 2.0, 0.0, KEY, KEY)
	var ground: Color = Color(Tone.NIGHT_0, 1.0 if me.is_hovered() else FAINT)
	ink.box(key, ground)
	ink.frame(key, Color(Tone.BONE, 0.6), 1.5)
	ink.text_center(ArtFonts.sans_bold(), Vector2(middle, 23.5), KeyMap.label("scene_" + SCENES.find_key(letter)), 18, Tone.BONE)
	var wide: float = Ink.width_of(ArtFonts.sans_medium(), word(letter), 12) + 10.0
	ink.box(Rect2(middle - wide / 2.0, 37.0, wide, 17.0), ground)
	ink.text_center(ArtFonts.sans_medium(), Vector2(middle, 50.0), word(letter), 12, Tone.BONE)
