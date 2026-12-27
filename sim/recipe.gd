class_name Recipe
extends RefCounted
## How a model is made: its type, the sources of its text, the precision, and the model that it starts from. The
## usual one is a chat model from zero, with the open web crawl and 16 bits.

const MOST_SOURCES: int = 3
## With 8 bits, a run needs this part of the memory, and the model loses these points.
const SMALL_MEMORY: float = 0.6
const SMALL_COST: float = 3.0
## The text of a fine-tune, as a part of the text of the model that it starts from.
const TUNE_TEXT: float = 0.1
const LEAST_TUNE: float = 0.1

var type: String = ModelType.CHAT
## The parts of the text by the id of the source. They are 1 together.
var data: Dictionary[String, float] = {DataSource.USUAL: 1.0}
var bits: int = 16
## The number of the model that a fine-tune starts from, or 0 for a run from zero.
var base_id: int = 0
## The company whose open model is the start, or an empty text.
var base_rival: String = ""
## The score that a fine-tune makes better.
var focus: String = "knowledge"
## One of `ModelDesign.ALL`. A fine-tune keeps the one of its first model.
var design: String = ModelDesign.PLAIN
## The questions of the public test are in the text.
var has_test: bool = false


func is_tune() -> bool:
	return base_id > 0 or not base_rival.is_empty()


## True if the quality is exactly the one of `ModelMath`.
func is_usual() -> bool:
	return type == ModelType.CHAT and design == ModelDesign.PLAIN and bits == 16 and not is_tune() and data.size() == 1 and data.has(DataSource.USUAL)


## Each source gets the same part. No source gives the usual one.
func use_sources(ids: Array[String]) -> void:
	data = {}
	for id: String in (ids if not ids.is_empty() else [DataSource.USUAL] as Array[String]):
		data[id] = 1.0 / float(maxi(ids.size(), 1))


## The points of the sources and of the build for one score.
func points(score: String) -> float:
	var sum: float = ModelDesign.points(design, score)
	for id: String in data:
		sum += data[id] * DataSource.find(id).scores.get(score, 0.0)
	return sum


## The dollars for this much text.
func price(tokens_b: float) -> float:
	var sum: float = 0.0
	for id: String in data:
		sum += data[id] * DataSource.find(id).price
	return sum * tokens_b


func risk() -> float:
	var sum: float = 0.0
	for id: String in data:
		sum += data[id] * DataSource.find(id).risk
	return sum


## Gigabytes of memory for each card group that trains a model of this size.
func train_memory_gb(params_b: float) -> float:
	return ModelMath.train_memory_gb(params_b) * ModelType.of(type).memory * ModelDesign.MEMORY[design] * (SMALL_MEMORY if bits == 8 else 1.0)


func copy() -> Recipe:
	return Recipe.from_dict(to_dict())


func to_dict() -> Dictionary:
	return {
		"type": type, "data": data.duplicate(), "bits": bits, "base_id": base_id, "base_rival": base_rival,
		"focus": focus, "design": design, "has_test": has_test,
	}


## Reads a recipe. A model from before the recipes has none, and it is a usual one. The same is true for a
## damaged recipe, so a save always loads.
static func from_dict(entry: Dictionary) -> Recipe:
	var reader: SaveReader = SaveReader.new()
	var made: Recipe = Recipe.new()
	made.type = reader.text(entry, "type")
	made.bits = reader.integer(entry, "bits", 8, 16)
	made.base_id = reader.integer(entry, "base_id", 0, GameState.MAX_COUNT)
	made.base_rival = reader.text(entry, "base_rival")
	made.focus = reader.text(entry, "focus")
	made.has_test = reader.flag(entry, "has_test")
	# The first recipes had no build.
	if entry.has("design"):
		made.design = reader.text(entry, "design")
	made.data = {}
	var parts: Dictionary = reader.dictionary(entry, "data")
	var sum: float = 0.0
	for id: Variant in parts:
		if id is String and DataSource.find(id) != null:
			made.data[id] = reader.number(parts, id, 0.0, 1.0)
			sum += made.data[id]
	if not reader.ok or absf(sum - 1.0) > 0.001 or made.data.size() > MOST_SOURCES or not ModelType.exists(made.type) \
			or not ModelDesign.ALL.has(made.design) or not made.bits in [8, 16] or not Scores.LEARNED.has(made.focus):
		return Recipe.new()
	return made
