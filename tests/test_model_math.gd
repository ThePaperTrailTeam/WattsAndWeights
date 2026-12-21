extends TestCase
## Tests for `ModelMath`. Sizes are in billions of parameters and tokens.


func test_training_hours() -> void:
	near(ModelMath.train_hours(0.1, 2.0, 1.32), 252.5, 0.1, "small model on a GTX 1060 class card")
	near(ModelMath.train_hours(1.0, 20.0, 33.04), 1008.9, 0.1, "larger model on an RTX 2060 class card")


func test_memory_for_training_and_serving() -> void:
	near(ModelMath.train_memory_gb(1.0), 19.2, 0.001, "training memory")
	near(ModelMath.serve_memory_gb(1.0), 2.0, 0.001, "serving memory")


func test_quality_of_each_size() -> void:
	near(ModelMath.quality(ModelMath.loss(0.1, 2.0, 1.0)), 10.0, 0.2, "0.1 and 2")
	near(ModelMath.quality(ModelMath.loss(1.0, 20.0, 1.0)), 54.9, 0.2, "1 and 20")
	near(ModelMath.quality(ModelMath.loss(7.0, 140.0, 1.0)), 74.8, 0.2, "7 and 140")
	near(ModelMath.quality(ModelMath.loss(70.0, 1400.0, 1.0)), 87.4, 0.2, "70 and 1400")


func test_quality_stays_between_zero_and_hundred() -> void:
	equal(ModelMath.quality(0.0), 100.0, "very low loss is 100")
	equal(ModelMath.quality(100.0), 0.0, "very high loss is 0")


func test_zero_size_gives_infinite_hours() -> void:
	check(is_inf(ModelMath.train_hours(0.0, 2.0, 1.32)), "zero parameters")
	check(is_inf(ModelMath.train_hours(0.1, 0.0, 1.32)), "zero tokens")
	check(is_inf(ModelMath.train_hours(0.1, 2.0, 0.0)), "zero speed")
	check(is_inf(ModelMath.train_hours(-1.0, 2.0, 1.32)), "negative parameters")


func test_zero_size_gives_infinite_loss_and_zero_quality() -> void:
	var loss_value: float = ModelMath.loss(0.0, 2.0, 1.0)
	check(is_inf(loss_value), "zero parameters give infinite loss")
	equal(ModelMath.quality(loss_value), 0.0, "infinite loss gives quality 0")
	check(is_inf(ModelMath.loss(0.1, 0.0, 1.0)), "zero tokens give infinite loss")
	check(is_inf(ModelMath.loss(-1.0, 2.0, 1.0)), "negative parameters give infinite loss")


func test_bad_input_is_never_not_a_number() -> void:
	check(not is_nan(ModelMath.train_hours(0.0, 0.0, 0.0)), "hours")
	check(not is_nan(ModelMath.loss(0.0, 0.0, 0.0)), "loss")
	equal(ModelMath.quality(NAN), 0.0, "NaN loss gives quality 0")


func test_loss_curve_starts_at_ten_and_ends_at_final() -> void:
	near(ModelMath.loss_at(0.0, 3.3), 10.0, 0.0001, "start")
	near(ModelMath.loss_at(1.0, 3.3), 3.3, 0.0001, "end")


func test_loss_curve_limits_progress() -> void:
	near(ModelMath.loss_at(-1.0, 3.3), 10.0, 0.0001, "progress below 0")
	near(ModelMath.loss_at(2.0, 3.3), 3.3, 0.0001, "progress above 1")


func test_loss_curve_always_falls() -> void:
	var previous: float = ModelMath.loss_at(0.0, 3.3)
	var first_drop: float = 0.0
	var last_drop: float = 0.0
	for step: int in range(1, 11):
		var value: float = ModelMath.loss_at(step / 10.0, 3.3)
		check(value < previous, "falls at step %d" % step)
		if step == 1:
			first_drop = previous - value
		last_drop = previous - value
		previous = value
	check(first_drop > last_drop, "falls quickly first, then slowly")
