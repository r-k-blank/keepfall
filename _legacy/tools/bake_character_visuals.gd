extends SceneTree
## Offline only: bake with the same Godot version used for Android export.
const Visual = preload("res://game/render/character_visual.gd")
const Assets = preload("res://game/render/character_assets.gd")

func _initialize() -> void:
	var failures: int = 0
	for role: String in ["builder", "sword", "archer"]:
		var start: int = Time.get_ticks_msec()
		var spec: Dictionary = Assets.sources(role)
		var base_path: String = spec["base"]
		var motion_path: String = spec["motion"]
		var run_path: String = spec["run"]
		var base: Texture2D = load(base_path)
		var motion: Texture2D = load(motion_path) if not motion_path.is_empty() else null
		var run: Texture2D = load(run_path) if not run_path.is_empty() else null
		var visual = Visual.new()
		visual.configure(base, 8, 3, role)
		if motion != null:
			visual.configure_motion(motion, 8, 3, spec["row_facing"])
		if run != null:
			visual.configure_run(run, 6, 2)
		var cache: Resource = visual.create_cache()
		cache.data["manifest"] = {"base_sha256": FileAccess.get_sha256(base_path),
			"motion_sha256": FileAccess.get_sha256(motion_path) if not motion_path.is_empty() else "",
			"run_sha256": FileAccess.get_sha256(run_path) if not run_path.is_empty() else "",
			"renderer_sha256": FileAccess.get_sha256("res://game/render/character_visual.gd"),
			"engine": Engine.get_version_info()["string"]}
		var path: String = spec["cache"]
		var error: Error = ResourceSaver.save(cache, path, ResourceSaver.FLAG_COMPRESS)
		var loaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) if error == OK else null
		var cached_visual = Visual.new()
		if error != OK or not cached_visual.configure_cached(base, motion, loaded, run):
			failures += 1
			push_error("Character cache failed: " + role)
		else:
			print("BAKED ", role, " schema=", Visual.bake_schema_version(), " ms=", Time.get_ticks_msec() - start, " bytes=", FileAccess.get_file_as_bytes(path).size(), " path=", path)
	quit(1 if failures else 0)
