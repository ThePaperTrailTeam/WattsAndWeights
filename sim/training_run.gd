class_name TrainingRun
extends RefCounted
## The work of one machine on one model.

var model: AiModel
var machine_id: int
## The hours at full speed that the run needs.
var total_hours: float
## The hours of work so far. A hot machine adds less than one hour of work in one hour.
var done_hours: float


## From 0 to 1.
func progress() -> float:
	return clampf(done_hours / total_hours, 0.0, 1.0)


## The loss now, for the live curve.
func loss() -> float:
	return ModelMath.loss_at(progress(), final_loss())


func final_loss() -> float:
	return ModelMath.loss(model.params_b, model.tokens_b, 1.0)
