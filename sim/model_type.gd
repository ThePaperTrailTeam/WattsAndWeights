class_name ModelType
extends RefCounted
## What a model makes: a chat, code, images, a voice, or video. Each type has its own customers. The chat is the
## first one, and its numbers are the usual ones. All functions are static.

const CHAT: String = "chat"

var id: String
var name: String
## What its customers do with it, for the player.
var about: String
## A model of the player must have this quality before the first run of this type.
var needs_quality: float
## The place that the company needs, or an empty text.
var needs_site: String
## The memory for training, and the work for each user, as a part of the ones of a chat.
var memory: float
var work: float
## The customers and the fair price, as a part of the ones of a chat.
var customers: float
var price: float
## How much each score counts in the quality. The parts are 1 together.
var weights: Dictionary[String, float]
## A chat model can become a code model, because both of them learn from text.
var family: String

static var _all: Array[ModelType] = []


static func all() -> Array[ModelType]:
	if _all.is_empty():
		_all = [
			_type("chat", "Chat", "People ask it questions and pay each month.", 0.0, "", [1.0, 1.0, 1.0, 1.0],
				{"knowledge": 0.35, "reasoning": 0.35, "code": 0.1, "safety": 0.2}, "text"),
			_type("code", "Code", "Programmers pay more, and they see each mistake.", 40.0, "", [1.0, 1.25, 0.5, 1.4],
				{"code": 0.6, "reasoning": 0.3, "safety": 0.1}, "text"),
			_type("image", "Image", "It draws pictures. Do not count the fingers.", 0.0, Site.OFFICE, [1.5, 2.0, 0.5, 2.2],
				{"knowledge": 0.6, "reasoning": 0.2, "safety": 0.2}, "image"),
			_type("voice", "Voice", "It reads and speaks. It has to be fast, or the call is over.", 0.0, Site.OFFICE, [0.7, 0.8, 0.6, 0.9],
				{"knowledge": 0.2, "reasoning": 0.3, "speed": 0.3, "safety": 0.2}, "voice"),
			_type("video", "Video", "It makes short films. Each second costs as much as a day of chat.", 0.0, Site.HALL, [3.0, 8.0, 0.2, 9.0],
				{"knowledge": 0.4, "reasoning": 0.4, "safety": 0.2}, "video"),
		]
	return _all


## The chat if no type has this id.
static func of(type_id: String) -> ModelType:
	for type: ModelType in all():
		if type.id == type_id:
			return type
	return all()[0]


static func exists(type_id: String) -> bool:
	return all().any(func(type: ModelType) -> bool: return type.id == type_id)


## `numbers` are the memory, the work, the customers, and the price.
static func _type(type_id: String, title: String, text: String, quality: float, site: String, numbers: Array,
		parts: Dictionary, kin: String) -> ModelType:
	var made: ModelType = ModelType.new()
	made.id = type_id
	made.name = title
	made.about = text
	made.needs_quality = quality
	made.needs_site = site
	made.memory = numbers[0]
	made.work = numbers[1]
	made.customers = numbers[2]
	made.price = numbers[3]
	made.weights.assign(parts)
	made.family = kin
	return made
