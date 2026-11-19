extends SceneTree
const Scene = preload("res://game/main.tscn")
const Generator = preload("res://game/core/world_generator.gd")
const World = preload("res://game/core/world_state.gd")
var game: Node2D
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.save_path = "user://revision-v04-test.json"
	game.start_world("MOARA-2026")
	game.enemies.clear()
	_test_dig()
	_test_pieces()
	_test_rig()
	_test_guard_attack()
	_test_climb()
	_test_metadata()
	for seed_index: int in range(4):
		var world = Generator.generate("fort-v4-%d" % seed_index)
		var validation: Dictionary = Generator.validate(world)
		check(validation["valid"], "Generated fort routes: " + str(validation["errors"]))
	for path: String in [game.save_path, game.save_path + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.queue_free()
	await process_frame
	print("Revision v0.4: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _test_dig() -> void:
	game._change_role("builder")
	var near: Vector2i = Vector2i(10, 29)
	var far: Vector2i = Vector2i(13, 29)
	game.world.set_cell(near, World.Cell.WOOD)
	game.world.set_cell(far, World.Cell.WOOD)
	var before: Dictionary = game.world.serialize()
	check(not game.world.removal_preview(far, game._body_rect(game.player))["valid"], "The old six-tile mining reach is rejected in preview")
	check(not game.world.remove_cell(far, game._body_rect(game.player))["valid"] and game.world.serialize() == before, "An unreachable dig changes neither terrain nor stock")
	check(game.world.removal_preview(near, game._body_rect(game.player))["valid"], "A visible target two tiles away is reachable")
	game.world.set_cell(Vector2i(9, 29), World.Cell.WOOD)
	check(not game.world.removal_preview(near, game._body_rect(game.player))["valid"], "Mining cannot reach through the adjacent block")
	check(game.world.remove_cell(Vector2i(9, 29), game._body_rect(game.player))["valid"], "The exposed front block remains removable")
	game.target_cell = near
	game.has_target = true
	game._change_mode("dig")
	game._action_clock = 0
	game.primary_action()
	check(game.world.get_cell(near) == 0, "The real controller uses the same short-reach validation")
	game.world.set_cell(far, 0)

func _test_pieces() -> void:
	var source: TileSetAtlasSource = game._tileset.get_source(0)
	var pixels: Image = source.texture.get_image()
	for variant: int in range(4):
		check(source.has_tile(Vector2i(6, variant)) and source.has_tile(Vector2i(7, variant)), "Every connected construction variant exists")
	check(pixels.get_pixel(6 * 64 + 18, 0).a > 0.9 and pixels.get_pixel(6 * 64 + 18, 63).a > 0.9, "Ladder rails meet the next segment without transparent caps")
	check(pixels.get_pixel(6 * 64 + 32, 32).a < 0.1, "The gap between ladder rungs stays open")
	check(pixels.get_pixel(7 * 64, 32).a > 0.9 and pixels.get_pixel(7 * 64 + 63, 32).a > 0.9, "A barricade fills its collidable width")
	game.world.set_cell(Vector2i(12, 29), 6)
	game.world.set_cell(Vector2i(12, 28), 6)
	check(game._tile_variant(Vector2i(12, 29), 6) == 2 and game._tile_variant(Vector2i(12, 28), 6) == 1, "Ladder neighbours choose top and bottom caps correctly")
	game.world.set_cell(Vector2i(12, 28), 0)
	game._sync_cell(Vector2i(12, 28))
	check(game.terrain.get_cell_atlas_coords(Vector2i(12, 29)) == Vector2i(6, 3), "Removing a neighbour refreshes the remaining ladder cap")
	game.world.set_cell(Vector2i(12, 29), 0)

func _test_rig() -> void:
	# This regression now checks the replacement: full drawn poses, without
	# retaining the old articulated-leg contract rejected during playtesting.
	for role: String in ["sword", "archer"]:
		var visual = game._role_visuals[role]
		check(visual.has_motion_atlas(), "Production class has an authored motion atlas: " + role)
		if not visual.has_motion_atlas():
			continue
		for part: Dictionary in visual._upper_parts.values():
			check(float(part["face"].y) > float(part["source"].size.y) * 0.14, "Bow tips cannot be mistaken for the attack face anchor")
		var state: Dictionary = {"velocity": Vector2(112, 0), "facing": 1.0, "run_phase": 1.0, "blocking": role == "sword", "aiming": role == "archer"}
		var a: Dictionary = visual.motion_pose(state)
		state["run_phase"] = 2.0
		var b: Dictionary = visual.motion_pose(state)
		check(a["frame"].y == 1 and b["frame"].y == 1 and a["frame"] != b["frame"], "Held weapons retain their walking cycle: " + role)
		state["facing"] = -1.0
		check(visual.motion_pose(state)["frame"].y == 2, "A backward step keeps the actor facing the target")
		state["facing"] = 1.0
		state["blocking"] = false
		state["aiming"] = false
		check(visual.motion_pose(state)["frame"].y == 0, "Normal running selects the free movement cycle")
		var scale: float = float(a["scale"])
		for frame: int in range(8):
			state["run_phase"] = float(frame)
			var pose: Dictionary = visual.motion_pose(state)
			check(is_equal_approx(float(pose["scale"]), scale), "Motion frames keep one pixel scale instead of stretching limbs")
			check(float(pose["destination"].position.y) + float(pose["body"].end.y) * scale <= 0.001, "Painted soles never penetrate the support")

func _test_guard_attack() -> void:
	game._change_role("sword")
	game._change_mode("explore")
	game._action_clock = 0
	game._secondary_pressed()
	game.primary_action()
	game._hurt_clock = 0
	game._damage(13, game.player + Vector2(20, 0))
	check(game.health == 87, "A sword swing exposes the player instead of granting invisible shield protection")
	for tick: int in range(30):
		game._physics_process(1.0 / 60)
	game._hurt_clock = 0
	game._damage(13, game.player + Vector2(20, 0))
	check(game.health == 84 and game._blocking, "A still-held shield resumes protection after attack recovery")
	game._secondary_released()

func _test_climb() -> void:
	game._change_role("builder")
	game.hud.touch_profile = true
	game.player = Vector2(1816, 464)
	game._update_camera(true)
	var roof_screen: Vector2 = game.get_canvas_transform() * Vector2(1816, 368)
	check(roof_screen.y > game.hud._top_height() + 8.0, "The roof is visible below the Android HUD before entering the fort")
	game.player = Vector2(1608, 448)
	game.velocity = Vector2.ZERO
	game._request_jump()
	for tick: int in range(85):
		game._physics_process(1.0 / 60)
	check(game.player.y < 373 and game.player.x > 1600, "Holding the touch jump action climbs the real tower ladder to the roof")
	game._release_jump()
	game.hud.touch_move = -1
	for tick: int in range(20):
		game._physics_process(1.0 / 60)
	game.hud.touch_move = 0
	check(game.grounded and absf(game.player.y - 368) < 1.0, "Leaving the ladder lands the body on the roof platform")
	var cell: Vector2i = Vector2i(95, 25)
	game.player = Vector2(1496, 408)
	game.target_cell = cell
	game.has_target = true
	game._change_mode("dig")
	game._action_clock = 0
	game.primary_action()
	check(game.world.get_cell(cell) == 0 and game.terrain.get_cell_source_id(cell) == -1, "The tower wall is an editable world block, with matching rendering")

func _test_metadata() -> void:
	var snapshot: Dictionary = game.world.serialize()
	var restored = World.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(snapshot))), "Block forts and ladder metadata survive JSON roundtrip")
	var before: Dictionary = restored.serialize()
	for value: Variant in ["invalid", [Rect2i(-1, 23, 9, 8)], [Rect2i(95, 23, 0, 8)]]:
		var bad: Dictionary = snapshot.duplicate(true)
		bad["metadata"]["tower_rects"] = World._encode_data(value)
		check(not restored.restore(bad) and restored.serialize() == before, "Malformed fort geometry is rejected atomically")
