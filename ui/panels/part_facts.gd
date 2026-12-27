class_name PartFacts
extends RefCounted
## The values of a part as text for the player: the name, the value, and what it means.


## One value of a part.
class Fact:
	## The key in `Part.specs`, or an empty text for a value that is not a specification.
	var key: String
	var name: String
	var value: String
	var help: String

	static func make(new_key: String, new_name: String, new_value: String, new_help: String) -> Fact:
		var fact: Fact = Fact.new()
		fact.key = new_key
		fact.name = new_name
		fact.value = new_value
		fact.help = new_help
		return fact


const NAMES: Dictionary[String, String] = {
	"case": "Case", "motherboard": "Motherboard", "cpu": "Processor", "cooler": "Cooler",
	"memory": "Memory", "storage": "Drive", "gpu": "Graphics card", "psu": "Power supply",
}
const PLURALS: Dictionary[String, String] = {
	"case": "Cases", "motherboard": "Motherboards", "cpu": "Processors", "cooler": "Coolers",
	"memory": "Memory", "storage": "Drives", "gpu": "Graphics cards", "psu": "Power supplies",
}
## What a part does for the PC, for a person who never built one.
const PURPOSES: Dictionary[String, String] = {
	"case": "The case holds all other parts.",
	"motherboard": "The motherboard connects all parts.",
	"cpu": "The processor runs the PC and prepares the data.",
	"cooler": "The cooler keeps the processor cold.",
	"memory": "The memory holds the data that the processor uses.",
	"storage": "The drive keeps the system and the training data.",
	"gpu": "The graphics card trains and serves the models. Its memory limits their size.",
	"psu": "The power supply feeds all parts.",
}


## The three values that matter most for the type of the part.
static func main(part: Part) -> Array[Fact]:
	var facts: Array[Fact] = []
	match part.type:
		"case":
			facts = [
				_named(_forms(part), "Boards"), _named(_spec(part, "gpu_max_mm"), "Card up to"),
				_named(_spec(part, "cooler_max_mm"), "Cooler up to")]
		"motherboard":
			facts = [
				_spec(part, "socket"), _named(_spec(part, "ddr"), "Memory"),
				_named(_spec(part, "pcie_slots"), "Card slots")]
		"cpu":
			facts = [_spec(part, "socket"), _spec(part, "cores"), _power(part)]
		"cooler":
			facts = [_sockets(part), _spec(part, "height_mm"), _power(part)]
		"memory":
			facts = [_spec(part, "size_gb"), _spec(part, "ddr"), _spec(part, "sticks")]
		"storage":
			facts = [
				_spec(part, "size_gb"), _unit_price(part, part.num("size_gb"), 100, "GB"),
				_power(part)]
		"gpu":
			facts = [
				_named(_spec(part, "vram_gb"), "Memory"), _named(_spec(part, "tflops"), "Speed"),
				_power(part)]
		"psu":
			facts = [
				_spec(part, "capacity_w"), _unit_price(part, part.num("capacity_w"), 100, "W"),
				_year(part)]
	return facts


## All values of the part, with the specifications in the order of the data file.
static func all(part: Part) -> Array[Fact]:
	var facts: Array[Fact] = [
		Fact.make("", "Maker", part.maker, "The company that makes this part."),
		Fact.make("", "On sale since", _date(part.launch),
				"The real launch date of this part."),
	]
	for key: String in part.specs:
		facts.append(_spec(part, key))
	if part.type == "gpu":
		var speed: float = part.num("tflops") * part.num("efficiency")
		facts.append(Fact.make("", "Speed in training", "%s TFLOPS" % UiKit.number(speed),
				"%s TFLOPS x %s = %s TFLOPS" % [
					UiKit.number(part.num("tflops")), _percent(part.num("efficiency")),
					UiKit.number(speed)]))
		facts.append(Fact.make("", "Largest model to train", model_text(part.num("vram_gb")),
				model_help(part.num("vram_gb"))))
	facts.append(_power(part))
	facts.append(Fact.make("", "Data from", part.source.get_slice("/", 2),
			"The page of the maker has these values."))
	return facts


## The largest model that trains in this memory, rounded down so that it always fits.
static func model_text(memory_gb: float) -> String:
	var size: float = floorf(memory_gb / ModelMath.train_memory_gb(1.0) * 100.0) / 100.0
	return "%s billion" % UiKit.number(size) if size > 0.0 else "None"


static func model_help(memory_gb: float) -> String:
	var each: float = ModelMath.train_memory_gb(1.0)
	return "Training needs %s GB for each billion parameters.\n%s GB / %s GB = %s billion parameters" % [
		UiKit.number(each), UiKit.number(memory_gb), UiKit.number(each),
		UiKit.number(memory_gb / each)]


static func _spec(part: Part, key: String) -> Fact:
	var value: float = part.num(key)
	match key:
		"socket":
			return Fact.make(key, "Socket", part.text(key),
					"The processor, the motherboard, and the cooler need the same socket.")
		"cores":
			return Fact.make(key, "Cores", UiKit.number(value),
					"The cores prepare the data for the cards in training and rental.\n"
					+ "%s cores feed cards with %s TFLOPS in training. More than the cards need gives nothing." % [
						UiKit.number(value), UiKit.number(ModelMath.fed_tflops(value))])
		"ddr":
			return Fact.make(key, "Type", "DDR%d" % int(value),
					"The memory and the motherboard need the same type.")
		"form":
			return Fact.make(key, "Size", part.text(key), "The case must hold a board of this size.")
		"pcie_slots":
			return Fact.make(key, "Slots for cards", UiKit.number(value),
					"The number of graphics cards that the board holds.")
		"memory_slots":
			return Fact.make(key, "Slots for memory", UiKit.number(value),
					"The number of memory sticks that the board holds.")
		"forms":
			return _forms(part, true)
		"gpu_max_mm":
			return Fact.make(key, "Longest card", _mm(value),
					"A longer graphics card does not fit in this case.")
		"cooler_max_mm":
			return Fact.make(key, "Tallest cooler", _mm(value),
					"A taller cooler does not fit in this case.")
		"kind":
			return Fact.make(key, "Kind", part.text(key).capitalize(),
					"A server case goes in a rack of 19 inches. It blows air through cards with no fan."
					if part.is_server() else "A rack case goes in a rack of 19 inches.")
		"rack_units":
			return Fact.make(key, "Height in the rack", "%s units" % UiKit.number(value), "One unit is 44.45 mm high.")
		"depth_mm":
			return Fact.make(key, "Depth", _mm(value), "The size of the case from its front to its rear.")
		"card_slots":
			return Fact.make(key, "Slots for cards", UiKit.number(value),
					"The cards can use this number of slots together.")
		"drive_places":
			return Fact.make(key, "Places for drives", UiKit.number(value),
					"The number of 2.5-inch drives that the case holds." if value > 0.0
					else "This case has no holder for a drive. Two 2.5-inch drives lie on its bottom sheet.")
		"front_fans":
			return Fact.make(key, "Fans in the front", UiKit.number(value), "The places for fans of 120 mm.")
		"supply_places":
			return Fact.make(key, "Places for power supplies", UiKit.number(value),
					"The watts of all power supplies add up.")
		"front_bays":
			return Fact.make(key, "Front bays", UiKit.number(value), "The places for 5.25-inch devices.")
		"sockets":
			return _sockets(part, true)
		"height_mm":
			return Fact.make(key, "Height", _mm(value), "The case must have space for this height.")
		"size_gb":
			return Fact.make(key, "Size", "%s GB" % UiKit.count(int(value)),
					_memory_help(value) if part.type == "memory" else _drive_help(value))
		"sticks":
			return Fact.make(key, "Sticks", UiKit.number(value),
					"Each stick uses one memory slot of the motherboard.")
		"vram_gb":
			return Fact.make(key, "Card memory", "%s GB" % UiKit.number(value),
					"The memory of the card limits the size of a model.\n" + model_help(value)
					+ "\nThe PC needs %s GB of memory to use all of it." % UiKit.number(
							value * ModelMath.PC_GB_FOR_CARD_GB))
		"tflops":
			return Fact.make(key, "Peak speed", "%s TFLOPS" % UiKit.number(value),
					"The largest speed on paper. In training, this card reaches %s of it."
					% _percent(part.num("efficiency")))
		"bandwidth_gbs":
			return Fact.make(key, "Memory speed", "%s GB/s" % UiKit.number(value),
					"A card with faster memory serves more users.")
		"length_mm":
			return Fact.make(key, "Length", _mm(value), "The case must have space for this length.")
		"slots":
			return Fact.make(key, "Width", "%s slots" % UiKit.number(value),
					"The space that the card uses at the back of the case.")
		"efficiency":
			return Fact.make(key, "Efficiency", _percent(value),
					"The share of the peak speed that training uses.")
		"fans":
			return Fact.make(key, "Fans", UiKit.number(value), "The number of fans on the card." if value > 0.0
					else "This card has no fan. It needs the air of a server case.")
		"capacity_w":
			return Fact.make(key, "Capacity", "%s W" % UiKit.count(int(value)),
					"The PC turns off if its parts need more watts under load.")
	return Fact.make(key, key.capitalize(), str(part.specs[key]), "A value from the maker.")


static func _memory_help(size_gb: float) -> String:
	return "A model goes through this memory to the cards.\n" \
			+ "%s GB feed %s GB of card memory. More than the cards have gives nothing." % [
				UiKit.number(size_gb), UiKit.number(size_gb / ModelMath.PC_GB_FOR_CARD_GB)]


static func _drive_help(size_gb: float) -> String:
	return "The training text must fit on the drives.\n%s GB hold the system and %s billion tokens." % [
		UiKit.number(size_gb), tokens_text(ModelMath.most_tokens(size_gb))]


## Tokens in billions, rounded down so that they always fit.
static func tokens_text(tokens_b: float) -> String:
	return UiKit.number(floorf(tokens_b * 10.0 + 0.0001) / 10.0, 1)


static func _named(fact: Fact, name: String) -> Fact:
	fact.name = name
	return fact


static func _power(part: Part) -> Fact:
	return Fact.make("", "Power", "%s W" % UiKit.number(part.watts, 1),
			"The watts that this part draws under load.")


static func _year(part: Part) -> Fact:
	return Fact.make("", "From", part.launch.left(4), "The year of the launch.")


static func _unit_price(part: Part, size: float, step: int, unit: String) -> Fact:
	var each: float = part.price / size * float(step)
	return Fact.make("", "Per %d %s" % [step, unit], UiKit.money(each),
			"%s / %s %s x %d %s = %s" % [
				UiKit.money(part.price), UiKit.number(size), unit, step, unit, UiKit.money(each)])


## A short list has the first name and the number of the others.
static func _list(names: PackedStringArray, is_long: bool) -> String:
	if is_long or names.size() <= 1:
		return ", ".join(names)
	return "%s +%d" % [names[0], names.size() - 1]


static func _forms(part: Part, is_long: bool = false) -> Fact:
	var names: PackedStringArray = PackedStringArray(part.specs["forms"])
	return Fact.make("forms", "Sizes of boards", _list(names, is_long),
			"This case holds these boards: %s." % ", ".join(names))


static func _sockets(part: Part, is_long: bool = false) -> Fact:
	var names: PackedStringArray = PackedStringArray(part.specs["sockets"])
	return Fact.make("sockets", "Sockets", _list(names, is_long),
			"This cooler fits these sockets:\n%s" % _wrapped(names))


## A tooltip does not wrap its text, so a long list gets its own lines.
static func _wrapped(names: PackedStringArray) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for start: int in range(0, names.size(), 6):
		lines.append(", ".join(names.slice(start, start + 6)))
	return ",\n".join(lines)


## `2019-07-07` becomes `7 July 2019`.
static func _date(iso: String) -> String:
	var fields: PackedStringArray = iso.split("-")
	return "%d %s %s" % [fields[2].to_int(), GameState.MONTHS[fields[1].to_int() - 1], fields[0]]


static func _mm(value: float) -> String:
	return "%s mm" % UiKit.number(value, 1)


static func _percent(share: float) -> String:
	return "%d percent" % roundi(share * 100.0)
