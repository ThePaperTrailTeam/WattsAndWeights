class_name OsCursor
extends RefCounted
## The pointers of Shutters 99: small pictures of hard pixels, as on a PC from about 2000.
## The big arrow is the same arrow with two times the size.

const STANDARD: String = "cursor_arrow"
const IDS: Array[String] = ["cursor_arrow", "cursor_big", "cursor_screwdriver"]
const DARK: Color = Tone.NIGHT_0
const LIGHT: Color = Color("f6f3e8")
## The arrow: `#` is the dark line, `.` is the light part, and `y` is the yellow band. The
## tail hangs a little, as the loose slat of the system.
const ARROW: Array[String] = [
	"#",
	"##",
	"#.#",
	"#..#",
	"#...#",
	"#....#",
	"#.....#",
	"#......#",
	"#.......#",
	"#........#",
	"#.........#",
	"#..........#",
	"#......######",
	"#...#..#",
	"#..# #..#",
	"#.#  #yy#",
	"##    #..#",
	"#     #..#",
	"       #..#",
	"       ####",
]
const SCREWDRIVER_SIDE: int = 24

static var _made: Dictionary[String, ImageTexture] = {}


## The picture of a pointer. `zoom` is the number of real pixels for one pixel of the
## picture. An unknown id gives the arrow.
static func image(id: String, zoom: int = 1) -> Texture2D:
	var known: String = id if IDS.has(id) else STANDARD
	var real: int = maxi(zoom, 1)
	var key: String = "%s %d" % [known, real]
	if not _made.has(key):
		var picture: Image = _screwdriver() if known == "cursor_screwdriver" else _arrow()
		var times: int = real * (2 if known == "cursor_big" else 1)
		if times > 1:
			picture.resize(picture.get_width() * times, picture.get_height() * times,
					Image.INTERPOLATE_NEAREST)
		_made[key] = ImageTexture.create_from_image(picture)
	return _made[key]


## The pixel of the picture that points. For each pointer, this is its top left corner.
static func hot_spot(_id: String, _zoom: int = 1) -> Vector2:
	return Vector2.ZERO


## The zoom that fits the screen: one pixel of the picture is one pixel of the game at
## 1280 x 720. A screen with small pixels makes the picture larger itself.
static func zoom_now() -> int:
	return maxi(roundi(1.0 / (Shutters.pixel * maxf(DisplayServer.screen_get_scale(), 1.0))), 1)


## Makes this pointer the arrow of the game. Call it when the player comes to the computer.
static func use(id: String) -> void:
	var zoom: int = zoom_now()
	Input.set_custom_mouse_cursor(image(id, zoom), Input.CURSOR_ARROW, hot_spot(id, zoom))


## Gives the arrow of the player back. Call it when the player leaves the computer.
static func release() -> void:
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)


static func _arrow() -> Image:
	var wide: int = 0
	for row: String in ARROW:
		wide = maxi(wide, row.length())
	var picture: Image = Image.create_empty(wide, ARROW.size(), false, Image.FORMAT_RGBA8)
	var inks: Dictionary[String, Color] = {"#": DARK, ".": LIGHT, "y": Tone.SPOT}
	for y: int in ARROW.size():
		for x: int in ARROW[y].length():
			var letter: String = ARROW[y][x]
			if inks.has(letter):
				picture.set_pixel(x, y, inks[letter])
	return picture


## A screwdriver that points with its blade. Each pixel is in a part or it is not.
static func _screwdriver() -> Image:
	var picture: Image = Image.create_empty(SCREWDRIVER_SIDE, SCREWDRIVER_SIDE, false,
			Image.FORMAT_RGBA8)
	var blade: Vector2 = Vector2(2.0, 2.0)
	var neck: Vector2 = Vector2(12.0, 12.0)
	var grip: Vector2 = Vector2(13.5, 13.5)
	var end: Vector2 = Vector2(19.5, 19.5)
	for y: int in SCREWDRIVER_SIDE:
		for x: int in SCREWDRIVER_SIDE:
			var at: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var to_shaft: float = at.distance_to(Geometry2D.get_closest_point_to_segment(at, blade, neck))
			var to_grip: float = at.distance_to(Geometry2D.get_closest_point_to_segment(at, grip, end))
			if to_grip < 3.2:
				# A groove goes across the grip at each third pixel of its length.
				var along: int = floori((at - grip).dot(Vector2(1.0, 1.0).normalized()))
				picture.set_pixel(x, y, Tone.SPOT_LOW if posmod(along, 3) == 1 else Tone.SPOT)
			elif to_shaft < 1.2:
				picture.set_pixel(x, y, Tone.STEEL)
			elif to_grip < 4.4 or to_shaft < 2.4:
				picture.set_pixel(x, y, DARK)
	return picture
