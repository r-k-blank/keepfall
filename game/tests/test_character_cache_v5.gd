extends SceneTree
## Native cache must preserve authored frames while avoiding mobile pixel scans.
const Visual = preload("res://game/render/character_visual.gd")
const SheetCache = preload("res://game/render/character_sheet_cache.gd")
const Assets = preload("res://game/render/character_assets.gd")

class ProbeVisual extends PACharacterVisual:
	var analyses: int = 0

	func _measure_body(image: Image, source: Rect2) -> Rect2:
		analyses += 1
		return super._measure_body(image, source)

	func _prepare_attack_upper(image: Image) -> void:
		analyses += 1
		super._prepare_attack_upper(image)

	func _prepare_motion_parts(image: Image) -> void:
		analyses += 1
		super._prepare_motion_parts(image)

var checks: int = 0
var failures: int = 0
var fixtures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _run() -> void:
	check(Visual.bake_schema_version() == Visual.BAKE_SCHEMA_VERSION, "The offline writer and loader expose the same cache schema")
	for role: String in ["builder", "sword", "archer"]:
		_test_role(role)
	for path: String in fixtures:
		var absolute: String = ProjectSettings.globalize_path(path)
		check(not FileAccess.file_exists(path) or DirAccess.remove_absolute(absolute) == OK, "The test removes only its own temporary cache: " + path)
	print("Character cache v0.6: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _test_role(role: String) -> void:
	var spec: Dictionary = Assets.sources(role)
	var base: Texture2D = load(spec["base"])
	var motion: Texture2D = load(spec["motion"]) if not spec["motion"].is_empty() else null
	var run: Texture2D = load(spec["run"]) if not spec["run"].is_empty() else null
	check(base != null and (role == "builder" or motion != null), "The class has the expected source artwork: " + role)
	if base == null or (role != "builder" and motion == null):
		return
	var reference = Visual.new()
	reference.configure(base, 8, 3, role)
	if motion != null:
		reference.configure_motion(motion, 8, 3, spec["row_facing"])
	if run != null:
		reference.configure_run(run)
	var cache: Resource = reference.create_cache()
	var path: String = "user://character-cache-v06-test-%s.res" % role
	fixtures.append(path)
	var saved: Error = ResourceSaver.save(cache, path, ResourceSaver.FLAG_COMPRESS)
	check(saved == OK, "The native binary cache saves successfully: " + role)
	if saved != OK:
		return
	var loaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(loaded != null and loaded != cache, "Reloading bypasses the in-memory resource and reads the saved cache: " + role)
	if loaded == null:
		return
	var restored = ProbeVisual.new()
	check(restored.configure_cached(base, motion, loaded, run), "A saved cache restores the class without rebuilding it: " + role)
	check(restored.analyses == 0, "Restoring performs no body, attack, or motion pixel analysis: " + role)
	_compare_geometry(reference, restored, role)
	_compare_parts(reference._upper_parts, restored._upper_parts, ["texture"], role + " attack")
	_compare_parts(reference._motion_parts, restored._motion_parts, ["lower", "upper"], role + " movement")
	_test_rejections(restored, base, motion, loaded, role)
	if OS.get_cmdline_user_args().has("--skip-production"):
		return
	var baked: Resource = load(spec["cache"])
	var production = ProbeVisual.new()
	check(baked != null and production.configure_cached(base, motion, baked, run), "The shipped native cache matches its source artwork: " + role)
	check(production.analyses == 0, "The shipped cache also takes the pixel-free fast path: " + role)
	if production.texture != null:
		_compare_geometry(reference, production, role + " production")

func _compare_geometry(expected, actual, description: String) -> void:
	check(actual.columns == expected.columns and actual.rows == expected.rows and actual.draw_size == expected.draw_size, "Base atlas dimensions are unchanged: " + description)
	check(actual._role == expected._role, "The cache preserves the character class: " + description)
	for row: int in range(expected.rows):
		for column: int in range(expected.columns):
			for grounded: bool in [false, true]:
				check(actual.frame_layout(Vector2i(column, row), grounded) == expected.frame_layout(Vector2i(column, row), grounded), "Saved frame geometry is identical for %s frame %d,%d" % [description, column, row])
	check(actual.has_motion_atlas() == expected.has_motion_atlas(), "Movement-sheet availability is unchanged: " + description)
	for facing: float in [-1.0, 1.0]:
		for row: int in range(3):
			for column: int in range(8):
				var state: Dictionary = {"grounded": true, "velocity": Vector2((-112 if row == 2 else 112) * facing, 0), "facing": facing,
					"run_phase": float(column) + 0.25, "blocking": row == 1 and expected._role == "sword", "aiming": row == 1 and expected._role == "archer"}
				check(actual.motion_pose(state) == expected.motion_pose(state), "Saved run, held walk, and backstep geometry is identical: " + description)
	check(actual._motion_row_facing == expected._motion_row_facing and actual._motion_row_edges == expected._motion_row_edges, "Row registration and source facing survive serialization: " + description)
	check(actual.has_run_atlas() == expected.has_run_atlas(), "Dedicated running availability survives serialization: " + description)
	for index: int in range(expected.run_columns * expected.run_rows):
		for facing: float in [-1.0, 1.0]:
			var state: Dictionary = {"grounded": true, "velocity": Vector2(120 * facing, 0), "facing": facing,
				"movement_distance": (index + 0.25) * expected._run_cycle_distance / (expected.run_columns * expected.run_rows)}
			check(actual.run_pose(state) == expected.run_pose(state), "Every full run frame retains its exact geometry in both directions: " + description)

func _compare_parts(expected: Dictionary, actual: Dictionary, texture_keys: Array, description: String) -> void:
	check(actual.size() == expected.size(), "The cache preserves every prepared cutaway: " + description)
	for key: Variant in expected:
		check(actual.has(key), "The saved cutaway retains its frame key: " + description)
		if not actual.has(key):
			continue
		var expected_part: Dictionary = expected[key]
		var actual_part: Dictionary = actual[key]
		for field: Variant in expected_part:
			if field in texture_keys:
				check(actual_part.get(field) is Texture2D, "The native resource embeds the prepared image: " + description)
				if not actual_part.get(field) is Texture2D:
					continue
				var expected_image: Image = expected_part[field].get_image()
				var actual_image: Image = actual_part[field].get_image()
				check(actual_image != null and expected_image != null and actual_image.get_size() == expected_image.get_size() and actual_image.get_format() == expected_image.get_format() and actual_image.get_data() == expected_image.get_data(), "Saving preserves every masked pixel, including transparency: " + description)
			else:
				check(actual_part.get(field) == expected_part[field], "The cutaway registration metadata is unchanged: " + description)

func _bad_cache(source: Resource) -> Resource:
	var invalid = SheetCache.new()
	invalid.data = source.data.duplicate(true)
	return invalid

func _reject_unchanged(visual, base: Texture2D, motion: Texture2D, invalid: Resource, description: String) -> void:
	var before: Dictionary = visual.create_cache().data
	var old_base: Texture2D = visual.texture
	var old_motion: Texture2D = visual.motion_texture
	var old_run: Texture2D = visual.run_texture
	check(not visual.configure_cached(base, motion, invalid, old_run), "Invalid cache is rejected: " + description)
	check(visual.create_cache().data == before and visual.texture == old_base and visual.motion_texture == old_motion and visual.run_texture == old_run, "A failed load leaves all live presentation state unchanged: " + description)
	check(visual.analyses == 0, "A failed load never falls back to pixel analysis: " + description)

func _test_rejections(visual, base: Texture2D, motion: Texture2D, cache: Resource, role: String) -> void:
	_reject_unchanged(visual, base, motion, null, role + " missing resource")
	_reject_unchanged(visual, base, motion, Resource.new(), role + " wrong resource type")
	var invalid: Resource = _bad_cache(cache)
	invalid.data["schema_version"] = Visual.BAKE_SCHEMA_VERSION + 1
	_reject_unchanged(visual, base, motion, invalid, role + " stale schema")
	invalid = _bad_cache(cache)
	invalid.data["base"]["size"] += Vector2(1, 0)
	_reject_unchanged(visual, base, motion, invalid, role + " stale base dimensions")
	invalid = _bad_cache(cache)
	invalid.data["base"]["path"] += ".other"
	_reject_unchanged(visual, base, motion, invalid, role + " different base path")
	invalid = _bad_cache(cache)
	invalid.data["motion"]["path"] += ".other"
	_reject_unchanged(visual, base, motion, invalid, role + " different motion path")
	invalid = _bad_cache(cache)
	invalid.data["state"].erase("_frame_sources")
	_reject_unchanged(visual, base, motion, invalid, role + " missing required state")
	invalid = _bad_cache(cache)
	invalid.data["state"]["_frame_bodies"][0] = Rect2()
	_reject_unchanged(visual, base, motion, invalid, role + " invalid body bounds")
	invalid = _bad_cache(cache)
	invalid.data["role"] = "unrecognized"
	_reject_unchanged(visual, base, motion, invalid, role + " unsupported role")
	if visual.has_run_atlas():
		invalid = _bad_cache(cache)
		invalid.data["run"]["path"] += ".other"
		_reject_unchanged(visual, base, motion, invalid, role + " wrong run texture")
		invalid = _bad_cache(cache)
		invalid.data["state"]["_run_anchors"] = []
		_reject_unchanged(visual, base, motion, invalid, role + " missing run registration")
		invalid = _bad_cache(cache)
		invalid.data["state"]["_run_bodies"][0] = Rect2()
		_reject_unchanged(visual, base, motion, invalid, role + " invalid run bounds")
	if role != "builder":
		invalid = _bad_cache(cache)
		invalid.data["state"]["_upper_parts"][Vector2i(0, 2)]["texture"] = null
		_reject_unchanged(visual, base, motion, invalid, role + " missing attack image")
		invalid = _bad_cache(cache)
		invalid.data["state"]["_motion_anchors"] = []
		_reject_unchanged(visual, base, motion, invalid, role + " missing row registration")
		invalid = _bad_cache(cache)
		var first: int = invalid.data["state"]["_motion_parts"].keys()[0]
		invalid.data["state"]["_motion_parts"][first]["lower"] = null
		_reject_unchanged(visual, base, motion, invalid, role + " missing leg image")
		if role == "archer":
			invalid = _bad_cache(cache)
			invalid.data["state"]["_motion_parts"][first]["upper"] = null
			_reject_unchanged(visual, base, motion, invalid, role + " missing complete bow image")
