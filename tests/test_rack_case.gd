extends TestCase
## A rack case: its data, the filter that hides it from the garage, and the rules for its
## parts. Each test builds its parts.


## The values of a rack case. `changes` replaces a field or a spec.
func _rack(changes: Dictionary = {}) -> Part:
	var values: Dictionary = {
		"id": "rack", "name": "Rack case", "kind": "rack", "rack_units": 4, "depth_mm": 470,
		"card_slots": 7, "drive_places": 3, "front_fans": 2, "front_bays": 2,
		"forms": ["ATX", "mATX"], "gpu_max_mm": 400, "cooler_max_mm": 148,
	}
	return TestParts.make("case", values.merged(changes, true))


func _catalog(parts: Array[Part]) -> Catalog:
	var catalog: Catalog = Catalog.new()
	for part: Part in parts:
		catalog.add(part)
	return catalog


func _ids(parts: Array[Part]) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in parts:
		ids.append(part.id)
	return ids


func test_a_case_is_a_tower_or_goes_in_a_rack() -> void:
	check(_rack().is_rack(), "a case of the kind rack")
	check(not TestParts.make("case").is_rack(), "a case with no kind is a tower")
	check(not TestParts.make("case", {"kind": "tower"}).is_rack(), "a case of the kind tower")
	equal(_catalog([_rack(), TestParts.make("case", {"kind": "tower"})]).errors, PackedStringArray(), "the two kinds are correct")


func test_the_catalog_refuses_a_bad_rack_case() -> void:
	equal(_catalog([_rack({"kind": "shelf"})]).errors.size(), 1, "an unknown kind")
	equal(_catalog([_rack({"kind": 4})]).errors.size(), 1, "a kind that is not a text")
	for key: String in ["rack_units", "depth_mm", "card_slots", "drive_places", "front_fans", "front_bays"]:
		equal(_catalog([_rack({key: -1})]).errors.size(), 1, "%s is less than zero" % key)
		var part: Part = _rack()
		part.specs.erase(key)
		equal(_catalog([part]).errors.size(), 1, "%s is absent" % key)
	equal(_catalog([_rack({"front_bays": 0})]).errors.size(), 0, "a front can have no bay")


func test_the_catalog_hides_a_rack_case_from_a_caller_that_does_not_ask() -> void:
	var catalog: Catalog = _catalog([_rack(), TestParts.make("case"), TestParts.make("gpu")])
	equal(_ids(catalog.of_type("case")), ["case"] as Array[String], "the garage")
	equal(_ids(catalog.of_type("case", true)), ["rack", "case"] as Array[String], "a caller that asks")
	equal(_ids(catalog.of_type("gpu", true)), ["gpu"] as Array[String], "the other types do not change")
	check(catalog.find("rack") != null, "a saved PC finds its case")


func test_the_shop_and_the_basket_of_the_garage_have_no_rack_case() -> void:
	var parts: Array[Part] = [_rack()]
	for type: String in PcBuild.SLOTS:
		parts.append(TestParts.make(type))
	var state: GameState = GameState.create(_catalog(parts), 1)
	state.hour = 24 * 40
	var basket: PartBasket = PartBasket.new(state, PcBuild.new(), func(_id: String) -> int: return 0)
	equal(_ids(basket.candidates("case")), ["case"] as Array[String], "the basket")
	var shop: ShopApp = ShopApp.new()
	shop.on_bench = func(_id: String) -> int: return 0
	shop.draft = func() -> PcBuild: return PcBuild.new()
	shop.draft_name = func() -> String: return "Rig 2"
	shop.bind(state)
	check(not _ids(shop._parts).has("rack"), "the shop")
	equal(shop._parts.size(), PcBuild.SLOTS.size(), "and it has all other parts")
	shop.free()
