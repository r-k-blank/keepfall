extends SceneTree
## Presentation contracts for the authored replacement of articulated legs.
const Visual = preload("res://game/render/character_visual.gd")
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _fixture() -> ImageTexture:
	# Odd dimensions catch fractional cell boundaries. Every complete body has
	# different painted feet, while the torso and support line stay aligned.
	var image: Image = Image.create(203, 99, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for row: int in range(3):
		for column: int in range(8):
			var left: int = column * 203 / 8
			var width: int = (column + 1) * 203 / 8 - left
			var center: int = left + width / 2
			var color: Color = Color.from_hsv(column / 8.0, 0.6, 0.8)
			image.fill_rect(Rect2i(center - 3, row * 33 + 4, 6, 14), color)
			image.fill_rect(Rect2i(center - 3, row * 33 + 18, 2, 8), color)
			image.fill_rect(Rect2i(center + 1, row * 33 + 18, 2, 8), color)
			image.fill_rect(Rect2i(center - 4, row * 33 + 24, 5, 2), color)
			image.fill_rect(Rect2i(center + 1, row * 33 + 24 - column % 3, 5, 2), color)
	return ImageTexture.create_from_image(image)

func _run() -> void:
	var visual = Visual.new()
	visual.configure_motion(_fixture())
	check(visual.has_motion_atlas(), "An authored sheet is prepared for rendering")
	var state: Dictionary = {"velocity": Vector2(112, 0), "facing": 1.0, "grounded": true, "run_phase": 0.0}
	var reference: Dictionary = visual.motion_pose(state)
	var source_area: float = 0
	for row: int in range(3):
		var end_x: float = 0
		for column: int in range(8):
			state["run_phase"] = float(column)
			state["blocking"] = row == 1
			state["facing"] = -1.0 if row == 2 else 1.0
			var pose: Dictionary = visual.motion_pose(state)
			check(pose["frame"] == Vector2i(column, row), "All eight authored poses are selected in the intended cycle")
			check(pose["source"].position.x == end_x, "Source regions meet at integer pixel boundaries")
			end_x = pose["source"].end.x
			source_area += pose["source"].get_area()
			check(is_equal_approx(pose["scale"], reference["scale"]), "One pixel scale covers every movement and equipment pose")
			var head_y: float = pose["destination"].position.y + pose["body"].position.y * pose["scale"]
			var reference_head: float = reference["destination"].position.y + reference["body"].position.y * reference["scale"]
			check(is_equal_approx(head_y, reference_head), "Transparent row margins cannot change the registered head height")
		check(end_x == 203.0, "The final column includes the odd-width right edge")
	check(source_area == 203.0 * 99.0, "The sheet is covered exactly once without overlapping frames")
	state["facing"] = 1.0
	state["blocking"] = true
	state["run_phase"] = 2.2
	state["time"] = 0.0
	var held: Dictionary = visual.motion_pose(state)
	state["time"] = 999.0
	check(visual.motion_pose(state)["frame"] == held["frame"], "Elapsed wall time cannot shuffle a foot without movement")
	state["run_phase"] = 10.2
	check(visual.motion_pose(state)["frame"] == held["frame"], "The last pose loops into the first without an added hold")
	state["velocity"] = Vector2.ZERO
	check(not visual.motion_pose(state)["active"], "Standing guard does not play a walking animation")
	state["velocity"] = Vector2(112, 0)
	state["grounded"] = false
	check(not visual.motion_pose(state)["active"], "A jump uses its airborne presentation instead of running on air")
	visual.configure_motion(null)
	check(not visual.has_motion_atlas() and visual.motion_pose(state).is_empty(), "Clearing a sheet removes stale frame data")
	if not OS.get_cmdline_user_args().has("--fixture-only"):
		_test_production()
	print("Frame motion v0.5: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _test_production() -> void:
	for role: String in ["sword", "archer"]:
		var path: String = "res://game/assets/%s-motion-v5.png" % role
		check(ResourceLoader.exists(path), "Production movement atlas exists: " + role)
		if not ResourceLoader.exists(path):
			continue
		var visual = Visual.new()
		visual.configure(load("res://game/assets/%s-atlas-v3.png" % role), 8, 3, role)
		visual.configure_motion(load(path), 8, 3, [1, 1, -1] if role == "sword" else [1, 1, 1])
		check(visual.has_motion_atlas(), "Production class uses authored motion: " + role)
		check(visual._motion_parts.size() == (16 if role == "archer" else 8), "Weapon-aware cutaways are prepared once at configuration")
		if OS.get_cmdline_user_args().has("--metrics"):
			for index: int in visual._motion_parts:
				var part: Dictionary = visual._motion_parts[index]
				print(role, " part ", index, " split ", part["split"], " legs ", part["legs"], " weapon below ", part["weapon_below"])
		for part: Dictionary in visual._motion_parts.values():
			check(int(part["legs"]) > 150, "The lower mask contains whole drawn legs rather than an empty crop")
			if role == "archer":
				var upper_image: Image = part["upper"].get_image()
				var lower_image: Image = part["lower"].get_image()
				var split: int = int(part["split"])
				var overlap: bool = false
				for y: int in range(lower_image.get_height()):
					for x: int in range(lower_image.get_width()):
						if lower_image.get_pixel(x, y).a > 0.5 and upper_image.get_pixel(x, y + split).a > 0.5:
							overlap = true
				check(not overlap, "Upper weapon and lower legs never render the same pixels twice")
				check(int(part["weapon_below"]) > 0, "The lower bow limb stays with the upper-body image")
		var scales: Dictionary = {}
		for row: int in range(3):
			var anchors: Dictionary = {}
			var contacts: int = 0
			for column: int in range(8):
				var state: Dictionary = {"velocity": Vector2(112, 0), "facing": -1.0 if row == 2 else 1.0,
					"run_phase": float(column), "blocking": row == 1 and role == "sword", "aiming": row == 1 and role == "archer"}
				var pose: Dictionary = visual.motion_pose(state)
				var body: Rect2 = pose["body"]
				var source: Rect2 = pose["source"]
				var destination: Rect2 = pose["destination"]
				var scale: float = pose["scale"]
				var foot: float = destination.position.y + body.end.y * scale
				scales[scale] = true
				anchors[pose["anchor"]] = true
				check(pose["frame"] == Vector2i(column, row), "Production sheet uses the expected locomotion sequence")
				check(pose["draw_facing"] == (-state["facing"] if role == "sword" and row == 2 else state["facing"]), "A reversed source row preserves the actor's intended facing")
				check(body.size.y > source.size.y * 0.5, "A movement frame contains a full figure rather than a disconnected limb")
				check(foot <= 0.001, "Drawn soles never sink below the collision floor")
				check(foot > -8.0, "The flight phase stays close to the support instead of floating")
				if absf(foot) < 0.01:
					contacts += 1
			check(anchors.size() == 1, "A cycle keeps one registered ground and waist origin")
			check(contacts >= 1, "Each cycle has a painted contact with the support")
		check(scales.size() == 1, "The actual class atlas never changes limb size between frames")
