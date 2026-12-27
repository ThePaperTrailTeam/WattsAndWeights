class_name ModelMath
extends RefCounted
## Pure formulas for training, memory, and quality. All functions are static.
## Sizes are in billions of parameters and tokens.
## A size, token count, or speed that is zero or less gives INF, never NaN.

## The loss of a model that has not learned yet. A training curve starts here.
const START_LOSS: float = 10.0
## The speed in training that one core of the processor feeds with data.
const TFLOPS_FOR_CORE: float = 1.25
## A card for a server reads the text directly from the drives. Its processor prepares only this many TFLOPS, or
## all of a slower card.
const SERVER_CARD_TFLOPS: float = 25.0
## The PCs of one run send their results to each other. This is the part of the work that waits, for
## each TFLOPS of a PC and each Gbit/s of the network.
const NETWORK_WAIT: float = 0.146
## The gigabytes of PC memory for each gigabyte of card memory that a model uses.
const PC_GB_FOR_CARD_GB: float = 2.0
## The gigabytes of the drives for the system, and for each billion tokens of raw text.
const SYSTEM_GB: float = 60.0
const GB_FOR_TOKENS: float = 20.0
## The loss that a small model has, and the loss that little data has. Each one falls with more.
const SIZE_LOSS: float = 0.84
const DATA_LOSS: float = 0.84


## Hours to train, from the parameters, the tokens, and the speed of the card.
static func train_hours(params_b: float, tokens_b: float, effective_tflops: float) -> float:
	if not (params_b > 0.0 and tokens_b > 0.0 and effective_tflops > 0.0):
		return INF
	# Each parameter and each token takes six operations. Each billion is 1e9.
	var operations: float = 6.0 * params_b * 1e9 * tokens_b * 1e9
	return operations / (effective_tflops * 1e12) / 3600.0


## The part of its speed that a PC keeps when it trains one model together with others.
static func network_share(tflops: float, gbit: float) -> float:
	return 1.0 / (1.0 + NETWORK_WAIT * tflops / gbit) if gbit > 0.0 else 0.0


## The speed of some PCs that train one model together. One PC alone needs no network.
static func joint_tflops(each: Array[float], gbit: float) -> float:
	if each.size() == 1:
		return each[0]
	var total: float = 0.0
	for tflops: float in each:
		total += tflops * network_share(tflops, gbit)
	return total


## The speed in training that a processor feeds. More speed of the cards gives nothing.
static func fed_tflops(cores: float) -> float:
	return cores * TFLOPS_FOR_CORE


## The part of the speed of one card that needs cores.
static func asked_tflops(tflops: float, is_server: bool) -> float:
	return minf(tflops, SERVER_CARD_TFLOPS) if is_server else tflops


## The cores that feed cards with this speed.
static func cores_for(tflops: float) -> int:
	return ceili(tflops / TFLOPS_FOR_CORE - 0.0001)


## The largest number of tokens that drives of this size hold.
static func most_tokens(drive_gb: float) -> float:
	return maxf(drive_gb - SYSTEM_GB, 0.0) / GB_FOR_TOKENS


## Gigabytes of the drives for the system and this many tokens.
static func drive_gb_for(tokens_b: float) -> float:
	return SYSTEM_GB + GB_FOR_TOKENS * tokens_b


## Gigabytes of memory to train a model.
static func train_memory_gb(params_b: float) -> float:
	return 19.2 * params_b


## Gigabytes of memory to serve a model.
static func serve_memory_gb(params_b: float) -> float:
	return 2.0 * params_b


## The loss of a model. Lower is better. INF if a size or the data quality is zero or less.
static func loss(params_b: float, tokens_b: float, data_quality: float) -> float:
	if not (params_b > 0.0 and tokens_b > 0.0 and data_quality > 0.0):
		return INF
	return 1.5 + SIZE_LOSS * pow(params_b / 0.1, -0.3) + DATA_LOSS * pow(tokens_b * data_quality / 2.0, -0.3)


## The quality from 0 to 100 of a model with this loss. INF and NaN give 0.
static func quality(loss_value: float) -> float:
	if is_nan(loss_value):
		return 0.0
	return clampf(100.0 * (1.0 - (loss_value - 1.5) / 2.0), 0.0, 100.0)


## The loss of a model with this quality.
static func loss_for(quality_value: float) -> float:
	return 1.5 + 2.0 * (1.0 - quality_value / 100.0)


## The loss on a training curve. `progress` is 0 at the start and 1 at the end.
## The curve falls fast at first and slowly at the end.
## A `final_loss` that is not finite or is above START_LOSS gives a flat curve at START_LOSS.
static func loss_at(progress: float, final_loss: float) -> float:
	var done: float = 0.0 if is_nan(progress) else clampf(progress, 0.0, 1.0)
	var end: float = START_LOSS if not is_finite(final_loss) else minf(final_loss, START_LOSS)
	var left: float = 1.0 - done
	return end + (START_LOSS - end) * left * left
