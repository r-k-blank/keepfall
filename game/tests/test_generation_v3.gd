extends SceneTree
## Geometry, seeded variation and route contracts for the third prototype.

const WorldData = preload("res://game/core/world_state.gd")
const Generator = preload("res://game/core/world_generator.gd")
var failures: Array[String] = []
var checks: int = 0


func _initialize() -> void:
	var profiles: Dictionary = {}
	for seed_index: int in range(128):
		var world: WorldData = Generator.generate("terrain-v3-%d" % seed_index)
		var heights: Array = world.metadata["surface_heights"]
		profiles[str(heights)] = true
		_check(heights.size() == 144, "Surface profile matches map width")
		_check(heights.slice(17, 34).min() <= 27, "The seeded ridge changes the playable silhouette")
		_check(world.get_cell(Vector2i(29, 34)) == WorldData.Cell.AIR, "Dry cache has body clearance")
		_check(world.get_cell(Vector2i(29, 35)) == WorldData.Cell.STONE, "Cache sits beside accessible continuous ore")
		for x: int in range(43, 86):
			_check(heights[x] == 30, "Hydraulic equipment has a stable foundation")
		for detail: Dictionary in world.metadata["decorations"]:
			var cell: Vector2i = Vector2i(detail["position"] / 16.0)
			_check(world.get_cell(cell) == WorldData.Cell.DIRT, "Scenery follows the real terrain, never the old flat baseline")
		for spawn: Dictionary in world.metadata["enemy_spawns"]:
			_check(Generator._standing_clear(world, spawn["position"]), "Every enemy starts with a clear body on a real support")
		for crate: Vector2 in world.metadata["crate_positions"]:
			var floor_cell: Vector2i = Vector2i(floori(crate.x / 16.0), floori((crate.y + 12.1) / 16.0))
			_check(world.is_solid(floor_cell), "Supply caches rest on ground")
	_check(profiles.size() >= 60, "Seeds must vary the visible foreground, not only underground resources")
	_test_route_rejections()
	if failures.is_empty():
		print("PASS terrain v3: %d checks; %d distinct foreground profiles / 128 seeds" % [checks, profiles.size()])
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("FAIL terrain v3: %d failures / %d checks" % [failures.size(), checks])
		quit(1)


func _test_route_rejections() -> void:
	var world: WorldData = Generator.generate("route-check")
	var valid: Dictionary = Generator.validate(world)
	_check(valid["valid"], "Authored upper and cave routes are physically reachable: %s" % [valid["errors"]])
	# A one-tile opening looks open in a grid flood fill but rejects a 32px body.
	for x: int in range(86, 88):
		for y: int in range(0, 28):
			world.set_cell(Vector2i(x, y), WorldData.Cell.BEDROCK)
	var blocked: Dictionary = Generator.validate(world)
	_check(not blocked["valid"], "Route validator rejects a body-sized obstruction")
	world = Generator.generate("route-check")
	# Seal the underground cache on both sides without touching the upper path.
	for x: int in [26, 27, 31, 32]:
		for y: int in range(29, 35):
			world.set_cell(Vector2i(x, y), WorldData.Cell.BEDROCK)
	blocked = Generator.validate(world)
	_check(not blocked["valid"], "Route validator detects an unreachable cave supply cache")
	world = Generator.generate("route-check")
	_check(not Generator._can_traverse(world, Vector2(136, 464), Vector2(168, 416)), "A 48px rise exceeds the real jump height")
	_check(not Generator._clear_body(world, Vector2(432, 564), false, 580), "Body collision accounts for feet penetrating the cave floor")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
