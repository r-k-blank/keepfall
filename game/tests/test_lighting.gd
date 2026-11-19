extends KFTestCase
## Sky light, decay underground, and windowed updates matching a full recompute.


func test_surface_lit_and_deep_ground_dark() -> void:
	var w: KFWorldGrid = flat_world(40, 40, 10)
	var light: KFLightMap = KFLightMap.new()
	light.setup(w)
	eq(light.level_at(5, 5), 15, "open sky is fully lit")
	eq(light.level_at(5, 10), 12, "first dirt row gets one natural-block decay")
	eq(light.level_at(5, 30), 0, "deep ground is dark")


func test_shaft_lets_sky_light_down() -> void:
	var w: KFWorldGrid = flat_world(40, 40, 10)
	var light: KFLightMap = KFLightMap.new()
	light.setup(w)
	for y: int in range(10, 25):
		w.set_block(20, y, KFBlocks.AIR)
	light.recompute(Rect2i(20, 10, 1, 15))
	eq(light.level_at(20, 24), 15, "shaft bottom sees the sky")
	eq(light.level_at(23, 24), 15 - 3 * 3, "light bleeds three cells into the shaft walls")


func test_buildings_do_not_shadow_the_soil() -> void:
	var w: KFWorldGrid = flat_world(40, 40, 10)
	fill(w, Rect2i(10, 2, 8, 8), KFBlocks.STONE_BLOCK)
	var light: KFLightMap = KFLightMap.new()
	light.setup(w)
	eq(light.level_at(14, 10), 12, "soil under a castle is lit like open ground")


func test_windowed_updates_match_full_recompute() -> void:
	var w: KFWorldGrid = KFWorldGrid.new()
	KFWorldGen.generate(w, "LIGHT")
	var light: KFLightMap = KFLightMap.new()
	light.setup(w)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1234
	var mismatches: int = 0
	for i: int in 25:
		var x: int = rng.randi_range(0, w.width - 1)
		var y: int = rng.randi_range(5, w.height - 3)
		var block: int = KFBlocks.AIR if w.get_block(x, y) != KFBlocks.AIR else (KFBlocks.DIRT if i % 2 == 0 else KFBlocks.WOOD_BLOCK)
		w.set_block(x, y, block)
		light.recompute(Rect2i(x, y, 1, 1))
		var fresh: KFLightMap = KFLightMap.new()
		fresh.setup(w)
		if fresh.levels != light.levels:
			mismatches += 1
	eq(mismatches, 0, "incremental light equals a full recompute after every edit")
