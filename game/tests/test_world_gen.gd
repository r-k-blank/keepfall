extends KFTestCase
## Deterministic map generation and a safe spawn.


func test_same_seed_same_map_different_seed_different_map() -> void:
	var a: KFWorldGrid = KFWorldGrid.new()
	var b: KFWorldGrid = KFWorldGrid.new()
	var c: KFWorldGrid = KFWorldGrid.new()
	KFWorldGen.generate(a, "keep-1")
	KFWorldGen.generate(b, "  KEEP-1 ")
	KFWorldGen.generate(c, "KEEP-2")
	eq(a.checksum(), b.checksum(), "seed is normalised and reproducible")
	check(a.checksum() != c.checksum(), "different seeds differ")


func test_hash_is_stable_across_engine_versions() -> void:
	eq(KFWorldGen.stable_hash("KEEPFALL"), 1069022001, "FNV-1a of a fixed string (matches Python)")


func test_bedrock_floor_and_walls_below_ground() -> void:
	var w: KFWorldGrid = KFWorldGrid.new()
	KFWorldGen.generate(w, "FLOOR")
	for x: int in w.width:
		eq(w.get_block(x, w.height - 1), KFBlocks.BEDROCK, "bedrock at column %d" % x)
		check(w.get_wall(x, w.surface[x] + 2) != KFBlocks.Wall.NONE, "back wall under the surface at %d" % x)


func test_spawn_is_clear_and_standing_for_many_seeds() -> void:
	for i: int in 40:
		var w: KFWorldGrid = KFWorldGrid.new()
		var meta: Dictionary = KFWorldGen.generate(w, "SPAWN-%d" % i)
		var spawn: Vector2 = meta["spawn"]
		var box: Rect2 = KFBody.rect_at(spawn, KFPlayerSim.SIZE)
		check(not KFBody.blocked(w, box, INF, -1), "seed %d: spawn box is free" % i)
		check(KFBody.blocked(w, KFBody.rect_at(spawn + Vector2(0, 1), KFPlayerSim.SIZE), spawn.y, -1), "seed %d: spawn stands on ground" % i)


func test_generated_structures_are_supported() -> void:
	var w: KFWorldGrid = KFWorldGrid.new()
	KFWorldGen.generate(w, "STRUCT")
	var s: KFStructure = KFStructure.new()
	eq(s.setup(w).size(), 0, "no unsupported chunk at start")
