class_name Scores
extends RefCounted
## The five scores of a model, from 0 to 100. The text of the run decides which ones are high, and the size decides
## the speed. The quality, which the money reads, is their mean with the parts of the type. A chat model from the
## open web crawl has exactly the quality of `ModelMath`. All functions are static.

const LEARNED: Array[String] = ["knowledge", "reasoning", "code", "safety"]
const ALL: Array[String] = ["knowledge", "reasoning", "code", "safety", "speed"]
const NAMES: Dictionary[String, String] = {
	"knowledge": "Knowledge", "reasoning": "Reasoning", "code": "Code", "safety": "Safety", "speed": "Speed",
}
## The speed of a model with 0.1 billion parameters, and what it loses with ten times the size.
const FAST: float = 92.0
const SLOWER: float = 22.0
## The points of safety that the red-team tests of the research give to a model from zero.
const RED_TEAM: float = 6.0
## A fine-tune adds this many points to one score, times the quality of its text. The next one on the same model
## adds half.
const TUNED: float = 9.0
const TUNED_AGAIN: float = 0.5
## The same part after the research about careful fine-tunes.
const TUNED_CAREFULLY: float = 0.8
## The other scores that a model learned lose this.
const FORGETS: float = 1.0
## What the test questions in the training text add to a public test. They add nothing to the model.
const CHEAT: float = 16.0


static func speed(params_b: float) -> float:
	return clampf(FAST - SLOWER * log(maxf(params_b, 0.0001) / 0.1) / log(10.0), 0.0, 100.0)


## The scores of a new model. `core` is the quality from the size and the text.
static func of(core: float, recipe: Recipe, params_b: float) -> Dictionary[String, float]:
	var made: Dictionary[String, float] = {}
	for score: String in LEARNED:
		made[score] = clampf(core + recipe.points(score), 0.0, 100.0)
	made["speed"] = speed(params_b)
	return made


## The scores after a fine-tune. `before` is the number of times that this model was tuned already.
static func tuned(from: Dictionary[String, float], recipe: Recipe, text_quality: float, before: int,
		again: float = TUNED_AGAIN) -> Dictionary[String, float]:
	var made: Dictionary[String, float] = from.duplicate()
	for score: String in LEARNED:
		var more: float = TUNED * text_quality * pow(again, before) if score == recipe.focus else -FORGETS
		made[score] = clampf(from.get(score, 0.0) + more, 0.0, 100.0)
	return made


## The quality of these scores for a type.
static func mean(scores: Dictionary[String, float], type_id: String) -> float:
	var weights: Dictionary[String, float] = ModelType.of(type_id).weights
	var sum: float = 0.0
	for score: String in weights:
		sum += weights[score] * scores.get(score, 0.0)
	return clampf(sum, 0.0, 100.0)


## The result of a public test: the mean of the first three scores. The safety and the speed are not in it.
static func test_result(scores: Dictionary[String, float], has_test: bool) -> float:
	var sum: float = scores.get("knowledge", 0.0) + scores.get("reasoning", 0.0) + scores.get("code", 0.0)
	return clampf(sum / 3.0 + (CHEAT if has_test else 0.0), 0.0, 100.0)
