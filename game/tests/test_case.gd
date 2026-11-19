class_name KFTestCase
extends RefCounted
## Base class for rule tests. Every method named test_* is run by run_all.gd.

var checks: int = 0
var failures: int = 0
var current: String = ""


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("%s: %s" % [current, message])


func eq(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])


## Small flat test world: dirt from `ground` down, air above.
static func flat_world(w: int, h: int, ground: int) -> KFWorldGrid:
	var world: KFWorldGrid = KFWorldGrid.new()
	world.setup(w, h)
	for x: int in w:
		world.surface[x] = ground
		for y: int in range(ground, h):
			world.cells[y * w + x] = KFBlocks.DIRT
	world.take_dirty()
	return world


static func fill(world: KFWorldGrid, rect: Rect2i, block: int) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			world.set_block(x, y, block)
