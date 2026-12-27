class_name AiModel
extends RefCounted
## One model. Sizes are in billions of parameters and tokens.

var id: int
var name: String
var params_b: float
var tokens_b: float
## From 0 to 100. It is 0 until the training ends. It is the mean of the scores with the parts of the type.
var quality: float
var recipe: Recipe = Recipe.new()
## The scores by their ids. A fine-tune has them from its start, and a run from zero gets them at its end.
var scores: Dictionary[String, float] = {}
## The data quality of its text, for `ModelMath.loss`.
var text_quality: float = 1.0
## The number of fine-tunes from the first model to this one.
var tuned: int = 0
## The number of models that learned from each other before this one. Each copy of a copy is worse.
var copies: int = 0
var card: ModelCard = ModelCard.new()


## The work for each user, as a part of the work of a plain chat model of this size.
func work() -> float:
	return ModelDesign.WORK[recipe.design] * ModelType.of(recipe.type).work


## The size that counts for its users.
func work_b() -> float:
	return params_b * work()


## One score. A model from before the scores has the ones of the usual text.
func score(score_id: String) -> float:
	return all_scores().get(score_id, 0.0)


func all_scores() -> Dictionary[String, float]:
	return Scores.of(quality, Recipe.new(), params_b) if scores.is_empty() else scores
