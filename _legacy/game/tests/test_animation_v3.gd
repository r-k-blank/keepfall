extends SceneTree
## Presentation regressions for the reported foot float and crouching run.
## A deliberately uneven 203px-wide atlas catches fractional-grid errors;
## changing transparent margins must not move its solid boots off the floor.

const CharacterVisual = preload("res://game/render/character_visual.gd")

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _fixture(columns: int = 8) -> ImageTexture:
	var image: Image = Image.create(203, 99, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for row: int in range(3):
		for column: int in range(columns):
			var start_x: int = floori(column * 203.0 / columns)
			var end_x: int = floori((column + 1) * 203.0 / columns)
			var width: int = end_x - start_x
			var top: int = 4 + column % 3
			var height: int = 20
			if row == 1 and (column == 2 or column == 3):
				height = 13 # Tucked jump legs, not a smaller upper body.
			image.fill_rect(Rect2i(start_x + width / 2 - 4, row * 33 + top, 8, height), Color("527d8c"))
			# A hammer/cape outside the torso strip must not move the anchor.
			image.fill_rect(Rect2i(start_x + 1, row * 33 + 27, 3, 5), Color("ac8351"))
	return ImageTexture.create_from_image(image)


func _run() -> void:
	var visual = CharacterVisual.new()
	visual.configure(_fixture(), 8, 3, "builder")
	var covered_area: float = 0.0
	var prior_end: float = 0.0
	for row: int in range(3):
		prior_end = 0.0
		for column: int in range(8):
			var layout: Dictionary = visual.frame_layout(Vector2i(column, row))
			var source: Rect2 = layout["source"]
			covered_area += source.get_area()
			_check(source.position.x == prior_end, "Adjacent source regions must share their exact integer boundary")
			prior_end = source.end.x
		_check(prior_end == 203.0, "The final source column must include the atlas's rightmost pixels")
	_check(covered_area == 203.0 * 99.0, "Source regions must cover the entire odd-sized atlas exactly once")
	for column: int in range(8):
		var layout: Dictionary = visual.frame_layout(Vector2i(column, 0))
		var body: Rect2 = layout["body"]
		var destination: Rect2 = layout["destination"]
		var scale_factor: float = layout["scale"]
		var foot: float = destination.position.y + body.end.y * scale_factor
		var head: float = destination.position.y + body.position.y * scale_factor
		var torso_x: float = destination.position.x + body.get_center().x * scale_factor
		_check(absf(foot) < 0.001, "Boots must contact the physical ground despite different transparent margins")
		_check(absf(head + visual.draw_size.y * 0.82) < 0.001, "Run frames must retain the same standing body height")
		_check(absf(torso_x) < 0.001, "The torso, rather than the decorative weapon, must stay centered on the collider")
	var airborne: Dictionary = visual.frame_layout(Vector2i(2, 1), false)
	var air_body: Rect2 = airborne["body"]
	var air_destination: Rect2 = airborne["destination"]
	var air_scale: float = airborne["scale"]
	_check(absf(air_destination.position.y + air_body.position.y * air_scale + visual.draw_size.y * 0.82) < 0.001, "A tucked jump must keep the head at the same body anchor")
	_check(air_destination.position.y + air_body.end.y * air_scale < -8.0, "Tucked jump feet must remain lifted instead of being pinned to an imaginary floor")
	var run_frames: Dictionary = {}
	for phase: int in range(8):
		var frame: Vector2i = visual._frame(Vector2(112, 0), true, 0, 0.9, 0, 0, 0, phase)
		run_frames[frame] = true
		_check(frame.y == 0, "Landing while moving must continue the run instead of holding a crouch")
	_check(run_frames.size() == 8, "An eight-column role sheet must use all eight run poses")
	_check(visual._frame(Vector2.ZERO, true, 0, 0.9, 0, 0, 0, 0) == Vector2i(4, 1), "A stationary landing must still use its deliberate compression pose")
	_check(visual._frame(Vector2.ZERO, true, 0, 0, 0, 0, 0, 0, true, false, 0.1) == Vector2i(6, 2), "Beginning bow draw must raise the bow")
	_check(visual._frame(Vector2.ZERO, true, 0, 0, 0, 0, 0, 0, true, false, 0.8) == Vector2i(7, 2), "A charged bow must retain its drawn pose without oscillating")
	_check(visual._frame(Vector2.ZERO, true, 0, 0, 0, 0, 0, 0, false, true) == Vector2i(6, 2), "Sword guard must display the shield guard frame")
	visual.configure(_fixture(6))
	var legacy_edge: Rect2 = visual.frame_layout(Vector2i(5, 2))["source"]
	_check(legacy_edge.end == Vector2(203, 99), "A non-binary six-column division must still include the final source pixel")
	_check(visual._frame(Vector2(112, 0), true, 0, 0, 0, 0, 0, 7) == Vector2i(1, 0), "Legacy six-column sheets must retain their six-pose cycle")
	_check(visual._frame(Vector2.ZERO, true, 0, 0, 0, 0, 0, 0, true, true).x < 6, "Legacy sheets must never read reserved aim or guard columns")
	_test_production_sheets()
	print("Animation v0.3: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_production_sheets() -> void:
	for role: String in ["sword", "archer", "builder"]:
		var atlas: Texture2D = load("res://game/assets/%s-atlas-v3.png" % role)
		_check(atlas != null, "%s must have a loadable role atlas" % role)
		if atlas == null:
			continue
		var visual = CharacterVisual.new()
		visual.configure(atlas, 8, 3, role)
		var metrics: Array[String] = []
		var support_frames: int = 0
		for column: int in range(8):
			var layout: Dictionary = visual.frame_layout(Vector2i(column, 0))
			var body: Rect2 = layout["body"]
			var destination: Rect2 = layout["destination"]
			var source: Rect2 = layout["source"]
			var scale_factor: float = layout["scale"]
			var head: float = destination.position.y + body.position.y * scale_factor
			var foot: float = destination.position.y + body.end.y * scale_factor
			if absf(foot) < 0.001:
				support_frames += 1
			_check(body.size.y > source.size.y * 0.55 and body.size.y < source.size.y, "%s run pose %d must contain a complete upright body" % [role, column])
			_check(foot <= 0.001 and foot > -4.0, "%s run pose %d must keep boots above the floor with only a small flight phase" % [role, column])
			_check(absf(head + visual.draw_size.y * 0.82) < 1.01, "%s run pose %d must retain a stable head height" % [role, column])
			metrics.append("%d:body=%s head=%.2f foot=%.2f scale=%.4f" % [column, str(body), head, foot, scale_factor])
		_check(support_frames >= 2, "%s must contact the floor during both support portions of the run" % role)
		if OS.get_cmdline_user_args().has("--metrics"):
			print(role + " " + "; ".join(metrics))
