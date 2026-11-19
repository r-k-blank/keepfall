extends SceneTree
## Full authored run cycles must retain their scale, registration and state gates.
const Visual = preload("res://game/render/character_visual.gd")
const SheetCache = preload("res://game/render/character_sheet_cache.gd")

class ProbeVisual extends PACharacterVisual:
	var analyses: int = 0
	func _measure_body(image: Image, source: Rect2) -> Rect2:
		analyses += 1
		return super._measure_body(image, source)

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)


func _fixture(atlas_columns: int = 6, atlas_rows: int = 2) -> ImageTexture:
	# Odd boundaries, two different transparent row margins and deliberately
	# shifted waists exercise registration without relying on generated art.
	var width: int = atlas_columns * 35 + 1
	var height: int = atlas_rows * 49
	var image: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for row: int in range(atlas_rows):
		for column: int in range(atlas_columns):
			var left: int = column * width / atlas_columns
			var end: int = (column + 1) * width / atlas_columns
			var center: int = left + (end - left) / 2 + column % 3 - 1
			var top: int = row * 49 + 4 + row * 3
			var color: Color = Color.from_hsv(float(column + row * atlas_columns) / (atlas_columns * atlas_rows), 0.6, 0.8)
			image.fill_rect(Rect2i(center - 3, top, 6, 8), color)
			image.fill_rect(Rect2i(center - 4, top + 8, 8, 12), color)
			image.fill_rect(Rect2i(center - 4, top + 20, 3, 10 - column % 3), color)
			image.fill_rect(Rect2i(center + 1, top + 20, 3, 10 - column % 3), color)
			image.fill_rect(Rect2i(center - 6, top + 29 - column % 3, 6, 2), color)
			image.fill_rect(Rect2i(center + 1, top + 29 - column % 3, 6, 2), color)
	return ImageTexture.create_from_image(image)


func _run() -> void:
	for role: String in ["archer", "builder"]:
		_test_fixture(role)
	_test_cache()
	if not OS.get_cmdline_user_args().has("--fixture-only"):
		_test_production()
	print("Full run animation v0.6: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _test_fixture(role: String) -> void:
	var visual = Visual.new()
	visual.configure(_fixture(8, 3), 8, 3, role)
	var run: Texture2D = _fixture()
	var original: PackedByteArray = run.get_image().get_data()
	visual.configure_run(run)
	check(visual.has_run_atlas(), "A dedicated run sheet is available for " + role)
	var state: Dictionary = {"grounded": true, "velocity": Vector2(120, 0), "facing": 1.0, "movement_distance": 0.0}
	var reference: Dictionary = visual.run_pose(state)
	var area: float = 0
	for index: int in range(12):
		state["movement_distance"] = (index + 0.15) * visual._run_cycle_distance / 12.0
		var pose: Dictionary = visual.run_pose(state)
		check(pose["index"] == index and pose["frame"] == Vector2i(index % 6, index / 6), "Both rows continue the same twelve-frame cycle: " + role)
		check(pose["active"], "A forward ground run selects the full authored frame: " + role)
		check(pose["scale"] == reference["scale"], "Tucked legs cannot enlarge the head or change pixel scale: " + role)
		var body: Rect2 = pose["body"]
		var destination: Rect2 = pose["destination"]
		check(absf(destination.position.x + body.get_center().x * pose["scale"]) < 0.001, "A swinging tool cannot pull the waist away from the actor: " + role)
		var foot: float = destination.position.y + body.end.y * pose["scale"]
		check(foot <= 0.001 and foot > -4, "Contact stays on the support and a tucked foot retains a small flight phase: " + role)
		area += pose["source"].get_area()
		state["movement_distance"] += visual._run_cycle_distance * 10000000.0
		check(visual.run_pose(state)["index"] == index, "A long travelled distance loops safely without integer overflow: " + role)
	check(area == run.get_width() * run.get_height(), "Integer source rectangles cover the entire odd-width run sheet exactly once: " + role)
	state["movement_distance"] = visual._run_cycle_distance - 0.01
	check(visual.run_pose(state)["index"] == 11, "The last pose is not skipped: " + role)
	state["movement_distance"] = visual._run_cycle_distance
	check(visual.run_pose(state)["index"] == 0, "The twelfth pose loops directly to the first: " + role)
	state["movement_distance"] = 17.0
	var paused: Dictionary = visual.run_pose(state)
	state["time"] = 9999.0
	check(visual.run_pose(state) == paused, "Wall time cannot move a stopped foot: " + role)
	state["velocity"] = Vector2(-120, 0)
	state["facing"] = -1.0
	check(visual.run_pose(state)["active"] and visual.run_pose(state)["draw_facing"] == -1.0, "A left run mirrors the complete pose: " + role)
	state["velocity"] = Vector2(120, 0)
	state["facing"] = 1.0
	for field: String in ["aiming", "blocking", "attack", "work"]:
		state[field] = true if field in ["aiming", "blocking"] else 0.2
		check(not visual.run_pose(state)["active"], "A run cannot replace an active " + field + " pose: " + role)
		state.erase(field)
	state["grounded"] = false
	check(not visual.run_pose(state)["active"], "An airborne actor never runs on the ground: " + role)
	state["grounded"] = true
	state["velocity"] = Vector2.ZERO
	check(not visual.run_pose(state)["active"], "Standing uses the existing idle animation: " + role)
	state["velocity"] = Vector2(-120, 0)
	check(not visual.run_pose(state)["active"], "A facing-away backstep keeps the weapon-handling motion: " + role)
	check(run.get_image().get_data() == original, "Preparing and drawing poses never rewrites the source artwork: " + role)
	visual.configure_motion(_fixture(8, 3))
	var held: Dictionary = visual.motion_pose(state)
	visual.configure_run(null)
	check(not visual.has_run_atlas() and visual.run_pose(state).is_empty(), "Missing dedicated artwork cannot leave stale run frames: " + role)
	check(visual.has_motion_atlas() and not visual.motion_pose(state).is_empty(), "Clearing a run sheet preserves the held/backstep fallback: " + role)
	check(visual.motion_pose(state) == held, "Replacing normal running cannot change the established backstep geometry: " + role)
	visual.configure_run(run)
	visual.configure(_fixture(8, 3), 8, 3, "sword")
	check(not visual.has_run_atlas(), "Changing class clears the previous class's run sheet")
	visual.configure_run(run)
	state["velocity"] = Vector2(120, 0)
	check(not visual.run_pose(state)["active"], "The accepted swordsman animation is never replaced")


func _test_cache() -> void:
	var base: Texture2D = _fixture(8, 3)
	var run: Texture2D = _fixture()
	var source = Visual.new()
	source.configure(base, 8, 3, "builder")
	source.configure_run(run)
	var cache: Resource = source.create_cache()
	var path: String = "user://character-run-v06-test.res"
	check(ResourceSaver.save(cache, path, ResourceSaver.FLAG_COMPRESS) == OK, "Native resource serialization accepts full-run registration metadata")
	var saved: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(saved != null and saved != cache, "The test reads the actual saved resource rather than a memory cache")
	if saved != null:
		cache = saved
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "The test removes its own temporary native cache")
	var restored = ProbeVisual.new()
	check(restored.configure_cached(base, null, cache, run), "The cache restores a dedicated twelve-pose sheet")
	check(restored.analyses == 0, "Restoring a run performs no startup pixel analysis")
	for index: int in range(12):
		var state: Dictionary = {"velocity": Vector2(106, 0), "grounded": true, "movement_distance": (index + 0.25) * 5.0}
		check(source.run_pose(state) == restored.run_pose(state), "The cache preserves exact full-body pose geometry")
	var before: Dictionary = restored.create_cache().data
	check(not restored.configure_cached(base, null, cache), "A cache requiring run artwork rejects a missing texture")
	check(restored.create_cache().data == before, "A rejected cache cannot partially replace a running visual")
	var broken = SheetCache.new()
	broken.data = cache.data.duplicate(true)
	broken.data["state"]["_run_anchors"] = []
	check(not restored.configure_cached(base, null, broken, run), "A corrupt cache without per-pose waist anchors is rejected")
	check(restored.create_cache().data == before, "Corrupt run metadata leaves all previous presentation state intact")
	check(restored.analyses == 0, "Rejected caches also avoid rebuilding pixels")


func _test_production() -> void:
	for role: String in ["builder", "archer"]:
		var path: String = "res://game/assets/%s-run-v6.png" % role
		check(ResourceLoader.exists(path), "The production full-run artwork exists: " + role)
		if not ResourceLoader.exists(path):
			continue
		var visual = Visual.new()
		visual.configure(load("res://game/assets/%s-atlas-v3.png" % role), 8, 3, role)
		visual.configure_run(load(path))
		check(visual.has_run_atlas(), "The class uses the twelve-frame production run: " + role)
		var image: Image = visual.run_texture.get_image()
		if image.is_compressed():
			image.decompress()
		var contacts: int = 0
		var lowest_head: float = INF
		var highest_head: float = -INF
		for index: int in range(12):
			var state: Dictionary = {"velocity": Vector2(120, 0), "grounded": true, "movement_distance": (index + 0.25) * visual._run_cycle_distance / 12.0}
			var pose: Dictionary = visual.run_pose(state)
			var body: Rect2 = pose["body"]
			var source: Rect2 = pose["source"]
			var destination: Rect2 = pose["destination"]
			var foot: float = destination.position.y + body.end.y * pose["scale"]
			var head: float = destination.position.y + body.position.y * pose["scale"]
			lowest_head = minf(lowest_head, head)
			highest_head = maxf(highest_head, head)
			if OS.get_cmdline_user_args().has("--metrics"):
				print("%s run %02d scale %.4f head %.2f foot %.2f waist %.2f" % [role, index, pose["scale"], destination.position.y + body.position.y * pose["scale"], foot, destination.position.x + body.get_center().x * pose["scale"]])
			check(pose["index"] == index and pose["active"], "Every production frame belongs to the same forward run: " + role)
			check(pose["scale"] == visual._run_scale, "Production frames keep exactly one pixel scale: " + role)
			check(absf(destination.position.x + body.get_center().x * pose["scale"]) < 0.001, "Production waist registration cannot wander: " + role)
			check(body.size.y > source.size.y * 0.45, "The run pose contains a complete figure: " + role)
			check(foot <= 0.01 and foot > -8.0, "Production soles never sink and flight remains near the floor: " + role)
			var clear_boundary: bool = true
			for x: int in range(int(source.position.x), int(source.end.x)):
				if image.get_pixel(x, int(source.position.y)).a > 0.5 or image.get_pixel(x, int(source.end.y) - 1).a > 0.5:
					clear_boundary = false
			for y: int in range(int(source.position.y), int(source.end.y)):
				if image.get_pixel(int(source.position.x), y).a > 0.5 or image.get_pixel(int(source.end.x) - 1, y).a > 0.5:
					clear_boundary = false
			check(clear_boundary, "Transparent cell borders preserve whole boots and equipment at the row separator: " + role)
			if absf(foot) < 0.01:
				contacts += 1
		check(contacts >= 1, "The full production cycle contains a support contact: " + role)
		check(highest_head - lowest_head <= 1.201, "The full cycle preserves a small head bounce without a row-change pop: " + role)
