class_name AiModel
extends RefCounted
## One model. Sizes are in billions of parameters and tokens.

var id: int
var name: String
var params_b: float
var tokens_b: float
## From 0 to 100. It is 0 until the training ends.
var quality: float
