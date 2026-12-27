class_name TrainingRun
extends RefCounted
## The work of one machine on one model, or of some machines of the office together.

var model: AiModel
var machine_ids: Array[int] = []
## The first machine of the run.
var machine_id: int:
	get:
		return 0 if machine_ids.is_empty() else machine_ids[0]
## The hours that the run needs with its machines of now, at full speed.
var total_hours: float
## The hours of work so far. A hot machine adds less than one hour of work in one hour.
var done_hours: float


## From 0 to 1.
func progress() -> float:
	return clampf(done_hours / total_hours, 0.0, 1.0)


## The run has other machines or a new network. The progress stays, and the hours change.
func set_hours(hours: float) -> void:
	var part: float = progress()
	total_hours = hours
	# A run that is not at its end must stay below the end, also after a small error of the numbers.
	done_hours = minf(part * hours, hours * (1.0 - 1e-9))


## The loss now, for the live curve.
func loss() -> float:
	return ModelMath.loss_at(progress(), final_loss())


func final_loss() -> float:
	# A fine-tune starts from a model that knows a lot, so its loss comes from its scores.
	if model.recipe.is_tune():
		return ModelMath.loss_for(Scores.mean(model.scores, model.recipe.type))
	return ModelMath.loss(model.params_b, model.tokens_b, model.text_quality)
