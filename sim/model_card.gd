class_name ModelCard
extends RefCounted
## How a model looks and talks: its logo, its color, and its personality. The customers do not pay for any of it.

const LOGOS: int = 8
const COLORS: Array[Color] = [
	Color("c8553d"), Color("d9a441"), Color("5b8c5a"), Color("3a7ca5"), Color("6c5b9e"), Color("b05c86"), Color("4f5d6b"), Color("2b2b2b"),
]
## The ids of the personalities, and their names.
const MOODS: Dictionary[String, String] = {
	"plain": "Plain", "cheerful": "Cheerful", "grumpy": "Grumpy", "poet": "Poet", "careful": "Careful", "salesman": "Salesman",
}

## -1 is the one that the number of the model gives, so each new model looks different.
var logo: int = -1
var color: int = -1
var mood: String = "plain"


func logo_of(model_id: int) -> int:
	return logo if logo >= 0 else posmod(model_id, LOGOS)


func color_of(model_id: int) -> int:
	return color if color >= 0 else posmod(model_id * 3, COLORS.size())


func to_dict() -> Dictionary:
	return {"logo": logo, "color": color, "mood": mood}


## A model from before the cards has none. The same is true for a damaged card.
static func from_dict(entry: Dictionary) -> ModelCard:
	var read: SaveReader = SaveReader.new()
	var made: ModelCard = ModelCard.new()
	made.logo = read.integer(entry, "logo", -1, LOGOS - 1)
	made.color = read.integer(entry, "color", -1, COLORS.size() - 1)
	made.mood = read.text(entry, "mood")
	return made if read.ok and MOODS.has(made.mood) else ModelCard.new()
