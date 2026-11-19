extends SceneTree
## Optional v3 presentation/AI metadata must fail atomically when corrupted.

const WorldData = preload("res://game/core/world_state.gd")
const Generator = preload("res://game/core/world_generator.gd")
var failures: Array[String] = []
var checks: int = 0
var _world: WorldData
var _saved: Dictionary
var _live: WorldData
var _snapshot: String


func _initialize() -> void:
	_test_roundtrip_and_legacy()
	_test_surface_profile()
	_test_crates()
	_test_enemy_spawns()
	_test_landmarks()
	_test_waypoints()
	if failures.is_empty():
		print("PASS world metadata v3: %d checks; JSON roundtrip, legacy compatibility and atomic rejection" % checks)
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("FAIL world metadata v3: %d failures / %d checks" % [failures.size(), checks])
		quit(1)


func _test_roundtrip_and_legacy() -> void:
	for seed_text: String in ["MOARA-2026", "metadata-șță", "metadata-other-seed"]:
		_world = Generator.generate(seed_text)
		_saved = JSON.parse_string(JSON.stringify(_world.serialize()))
		_live = WorldData.new()
		_check(_live.restore(_saved), "Generated version2 metadata survives a real JSON roundtrip")
		_check(_live.metadata == _world.metadata, "Roundtrip preserves all typed terrain/AI metadata")
		_check(typeof(_live.metadata["surface_heights"][24]) == TYPE_INT, "Surface indices retain integer tags through JSON")
	_snapshot = JSON.stringify(_live.serialize())
	var legacy: WorldData = Generator.generate("legacy")
	legacy.metadata["version"] = 1
	for key: String in ["surface_heights", "crate_positions", "enemy_spawns", "landmarks", "upper_waypoint", "underground_waypoint", "decorations", "protected_rects", "mission"]:
		legacy.metadata.erase(key)
	legacy.metadata["future_extension"] = {"label": "keep unknown metadata", "point": Vector2(128, 128), "values": [1, true]}
	var restored: WorldData = WorldData.new()
	_check(restored.restore(JSON.parse_string(JSON.stringify(legacy.serialize()))), "Minimal legacy v1 metadata remains loadable without optional arrays")
	_check(restored.metadata == legacy.metadata, "Unknown legacy/extension fields remain intact")
	var optional: Dictionary = _saved.duplicate(true)
	optional["metadata"]["enemy_spawns"] = WorldData._encode_data([{"kind": "sword", "position": Vector2(136, 464)}])
	_check(restored.restore(optional), "Enemies may omit patrol overrides and use the existing AI defaults")
	optional = _saved.duplicate(true)
	optional["metadata"]["landmarks"] = WorldData._encode_data([
		{"kind": "ruin", "position": Vector2(128, 128), "rect": Rect2(112, 96, 32, 32)},
		{"kind": "bridge", "position": Vector2(160, 128), "rect": Rect2i(144, 112, 32, 16)}])
	_check(restored.restore(optional), "Optional landmark footprints support both Rect2 and Rect2i")


func _test_surface_profile() -> void:
	_reject_field("surface_heights", "broken", "Surface profile must be an array")
	var heights: Array = []
	heights.assign(_world.metadata["surface_heights"])
	heights.pop_back()
	_reject_field("surface_heights", heights, "Surface profile must match the world width")
	heights.append(30)
	for value: Variant in [-1, _world.height, 28.5, true, "30", null, INF]:
		heights[24] = value
		_reject_field("surface_heights", heights, "Surface heights reject invalid cell indices: %s" % str(value))


func _test_crates() -> void:
	_reject_field("crate_positions", 3, "Crate positions must be an array")
	_reject_field("crate_positions", _repeated(Vector2(136, 464), 4), "Only three collectible supply positions are supported")
	for point: Variant in [Vector2(-1, 0), Vector2(_world.width * 16, 128), Vector2(128, _world.height * 16), Vector2(INF, 0), Vector2(NAN, 0), Vector2i(128, 128), "broken", null]:
		_reject_field("crate_positions", [point], "Crates reject unbounded or invalid points: %s" % str(point))


func _test_enemy_spawns() -> void:
	_reject_field("enemy_spawns", "broken", "Enemy spawns must be an array")
	_reject_field("enemy_spawns", _repeated(_world.metadata["enemy_spawns"][0], 7), "Enemy spawn count has a bounded budget")
	_reject_field("enemy_spawns", [17], "Enemy entries must be dictionaries")
	var enemy: Dictionary = _world.metadata["enemy_spawns"][0].duplicate(true)
	for kind: Variant in ["guard", "dragon", 3, null]:
		enemy["kind"] = kind
		_reject_field("enemy_spawns", [enemy], "Enemy class must belong to the three implemented roles")
	enemy["kind"] = "sword"
	for point: Variant in ["broken", Vector2(-1, 128), Vector2(128, INF), Vector2i(128, 128), null]:
		enemy["position"] = point
		_reject_field("enemy_spawns", [enemy], "Enemy spawn position must be a bounded Vector2")
	enemy = _world.metadata["enemy_spawns"][0].duplicate(true)
	for key: String in ["patrol_left", "patrol_right"]:
		for value: Variant in [-1, _world.width * 16 + 1, INF, NAN, true, "1400", null]:
			var malformed: Dictionary = enemy.duplicate(true)
			malformed[key] = value
			_reject_field("enemy_spawns", [malformed], "Patrol boundary must be a finite bounded number: " + key)
	enemy["patrol_left"] = 1600.0
	enemy["patrol_right"] = 1400.0
	_reject_field("enemy_spawns", [enemy], "Reversed patrol boundaries cannot configure valid AI")


func _test_landmarks() -> void:
	_reject_field("landmarks", {}, "Landmarks must be an array")
	_reject_field("landmarks", _repeated(_world.metadata["landmarks"][0], 65), "Landmark count has a bounded draw budget")
	_reject_field("landmarks", [17], "Landmarks must be dictionaries")
	for kind: Variant in ["unknown", 4, null]:
		_reject_field("landmarks", [{"kind": kind, "position": Vector2(128, 128)}], "Landmark kind must belong to the supported scenery")
	for point: Variant in [Vector2(-1, 0), Vector2(0, INF), Vector2i(128, 128), null]:
		_reject_field("landmarks", [{"kind": "ruin", "position": point}], "Landmark anchor must be a bounded Vector2")
	for size: Variant in [Vector2.ZERO, Vector2(-1, 32), Vector2(INF, 32), Vector2(32, _world.height * 16 + 1), "broken"]:
		_reject_field("landmarks", [{"kind": "ruin", "position": Vector2(128, 128), "size": size}], "Landmark size must be finite positive art dimensions")
	for footprint: Variant in [Rect2(0, 0, -1, 32), Rect2(0, 0, 0, 32), Rect2(-1, 0, 32, 32), Rect2(0, 0, INF, 32), Rect2i(0, 0, 32, -1), Vector2(32, 32), null]:
		_reject_field("landmarks", [{"kind": "ruin", "position": Vector2(128, 128), "rect": footprint}], "Landmark footprint must be a bounded positive rect")


func _test_waypoints() -> void:
	for key: String in ["upper_waypoint", "underground_waypoint"]:
		for point: Variant in ["broken", Vector2(-1, 0), Vector2(0, INF), null]:
			_reject_field(key, point, "Optional route points retain valid Vector2 geometry: " + key)


func _reject_field(key: String, value: Variant, label: String) -> void:
	var malformed: Dictionary = _saved.duplicate(true)
	malformed["metadata"][key] = WorldData._encode_data(value)
	_check(not _live.restore(malformed), label)
	_check(JSON.stringify(_live.serialize()) == _snapshot, "Rejected optional metadata must leave the complete live world untouched")


func _repeated(value: Variant, count: int) -> Array:
	var result: Array = []
	for index: int in range(count):
		result.append(value)
	return result


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
