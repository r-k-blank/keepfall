extends KFTestCase
## Structural integrity rules for placed blocks.

const W: int = 24
const H: int = 14
const GROUND: int = 11


func _setup(world: KFWorldGrid) -> KFStructure:
	var s: KFStructure = KFStructure.new()
	s.setup(world)
	return s


func test_pillar_on_ground_is_supported() -> void:
	var world: KFWorldGrid = flat_world(W, H, GROUND)
	fill(world, Rect2i(5, GROUND - 4, 1, 4), KFBlocks.WOOD_BLOCK)
	var s: KFStructure = _setup(world)
	eq(s.get_strength(Vector2i(5, GROUND - 1)), 5, "base gets the wood span")
	eq(s.get_strength(Vector2i(5, GROUND - 4)), 5, "vertical support is lossless")


func test_overhang_limited_by_span() -> void:
	var world: KFWorldGrid = flat_world(W, H, GROUND)
	fill(world, Rect2i(5, GROUND - 4, 1, 4), KFBlocks.WOOD_BLOCK)
	fill(world, Rect2i(6, GROUND - 4, 5, 1), KFBlocks.WOOD_BLOCK)
	var s: KFStructure = _setup(world)
	eq(s.get_strength(Vector2i(10, GROUND - 4)), 0, "fifth overhang cell is the last supported")
	check(s.strength_if_placed(Vector2i(11, GROUND - 4), KFBlocks.WOOD_BLOCK) < 0, "sixth wood overhang is unsupported")
	check(s.strength_if_placed(Vector2i(11, GROUND - 4), KFBlocks.STONE_BLOCK) < 0, "stone cannot extend from an exhausted wood arm")


func test_stone_spans_further_than_wood() -> void:
	var world: KFWorldGrid = flat_world(W, H, GROUND)
	fill(world, Rect2i(3, GROUND - 3, 1, 3), KFBlocks.STONE_BLOCK)
	fill(world, Rect2i(4, GROUND - 3, 7, 1), KFBlocks.STONE_BLOCK)
	var s: KFStructure = _setup(world)
	eq(s.get_strength(Vector2i(10, GROUND - 3)), 0, "seven stone cells overhang")
	check(s.strength_if_placed(Vector2i(11, GROUND - 3), KFBlocks.STONE_BLOCK) < 0, "eighth is unsupported")


func test_removing_the_base_drops_the_whole_tower() -> void:
	var world: KFWorldGrid = flat_world(W, H, GROUND)
	fill(world, Rect2i(5, GROUND - 4, 1, 4), KFBlocks.WOOD_BLOCK)
	fill(world, Rect2i(6, GROUND - 4, 3, 1), KFBlocks.WOOD_BLOCK)
	var s: KFStructure = _setup(world)
	var base: Vector2i = Vector2i(5, GROUND - 1)
	world.set_block(base.x, base.y, KFBlocks.AIR)
	var lost: Array = s.on_removed(base)
	eq(lost.size(), 1, "one connected chunk falls")
	if lost.size() == 1:
		eq((lost[0] as Array).size(), 6, "pillar remainder and arm fall together")


func test_bridge_keeps_side_that_is_still_anchored() -> void:
	var world: KFWorldGrid = flat_world(W, H, GROUND)
	fill(world, Rect2i(2, GROUND - 3, 1, 3), KFBlocks.WOOD_BLOCK)
	fill(world, Rect2i(8, GROUND - 3, 1, 3), KFBlocks.WOOD_BLOCK)
	fill(world, Rect2i(2, GROUND - 4, 7, 1), KFBlocks.WOOD_BLOCK)
	var s: KFStructure = _setup(world)
	var base: Vector2i = Vector2i(8, GROUND - 1)
	world.set_block(base.x, base.y, KFBlocks.AIR)
	var lost: Array = s.on_removed(base)
	eq(lost.size(), 1, "only the far end falls")
	if lost.size() == 1:
		var cells: Array = lost[0]
		eq(cells.size(), 3, "bridge end plus the hanging pillar remainder")
		check(cells.has(Vector2i(8, GROUND - 4)), "bridge end beyond the span falls")
	check(s.get_strength(Vector2i(7, GROUND - 4)) >= 0, "cells within the span stay")


func test_ladders_hold_ladders_but_not_walls() -> void:
	var world: KFWorldGrid = flat_world(W, H, GROUND)
	fill(world, Rect2i(4, GROUND - 5, 1, 5), KFBlocks.LADDER)
	var s: KFStructure = _setup(world)
	check(s.get_strength(Vector2i(4, GROUND - 5)) >= 0, "ladder column stands on the ground")
	check(s.strength_if_placed(Vector2i(5, GROUND - 5), KFBlocks.WOOD_BLOCK) < 0, "a wall cannot hang on a ladder")
	check(s.strength_if_placed(Vector2i(4, GROUND - 6), KFBlocks.LADDER) >= 0, "a ladder extends a ladder")


func test_hanging_costs_one_level() -> void:
	var world: KFWorldGrid = flat_world(W, H, GROUND)
	fill(world, Rect2i(3, GROUND - 5, 1, 5), KFBlocks.WOOD_BLOCK)
	fill(world, Rect2i(4, GROUND - 5, 2, 1), KFBlocks.WOOD_BLOCK)
	var s: KFStructure = _setup(world)
	eq(s.strength_if_placed(Vector2i(5, GROUND - 4), KFBlocks.WOOD_BLOCK), 2, "hanging below a strength-3 cell gives 2")
