extends SceneTree
## Exercise role permissions, held combat actions and terrain-aware NPCs through
## the real controller. These fixtures never use the player's normal save file.

const MainScene = preload("res://game/main.tscn")
const Director = preload("res://game/core/enemy_director.gd")
const TEST_SAVE: String = "user://combat-v3-test.json"
const STEP: float = 1.0 / 60.0

var game: Node2D
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _run() -> void:
	game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.save_path = TEST_SAVE
	_test_role_permissions()
	_test_melee()
	_test_bow()
	_test_bow_cancellation()
	_test_projectile_terrain()
	_test_shield()
	_test_enemy_sword()
	_test_enemy_archer()
	_test_enemy_builder()
	for path: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.queue_free()
	await process_frame
	print("Combat v3: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _fresh(role: String = "builder") -> void:
	game.start_world("COMBAT-V3-MOARA-2026")
	game.enemies.clear()
	game.arrows.clear()
	# World generation has its own traversal tests. Use a known combat arena so
	# seeded bridge beams and the cave entrance cannot invalidate clear-shot
	# fixtures or remove the builder's supporting floor.
	for x: int in range(4, 21):
		for y: int in range(24, 30):
			game.world.set_cell(Vector2i(x, y), 0)
		game.world.set_cell(Vector2i(x, 30), 2)
	game._change_role(role)
	game.player = Vector2(136.0, 464.0)
	game.velocity = Vector2.ZERO
	game.grounded = true
	game.facing = 1.0
	game._action_clock = 0.0
	game._hurt_clock = 0.0
	game.hud.touch_move = 0.0


func _enemy(kind: String, point: Vector2, health: int = 10) -> Dictionary:
	var enemy: Dictionary = {"kind": kind, "position": point, "health": health}
	Director._ensure(enemy)
	enemy["grounded"] = true
	return enemy


func _advance(seconds: float) -> void:
	for frame: int in range(ceili(seconds / STEP)):
		game._physics_process(STEP)


func _enemy_steps(frames: int) -> void:
	for frame: int in range(frames):
		game._update_enemies(0.01)


func _wall(present: bool) -> void:
	for y: int in range(26, 30):
		game.world.set_cell(Vector2i(12, y), 2 if present else 0)


func _test_role_permissions() -> void:
	_fresh()
	_check(game.role == "builder", "New characters retain the builder tutorial role")
	game.target_cell = Vector2i(10, 29)
	game.has_target = true
	for role: String in ["sword", "archer"]:
		game._change_role(role)
		var inventory: Dictionary = game.world.inventory.duplicate(true)
		game._change_mode("build")
		_check(game.mode == "explore", role + " cannot enter construction mode")
		_check(not bool(game._placement_result(true)["valid"]), role + " cannot commit a builder placement")
		game._change_mode("dig")
		_check(game.mode == "explore", role + " cannot enter digging mode")
		_check(game.world.inventory == inventory and game.world.get_cell(game.target_cell) == 0, "Denied " + role + " actions preserve materials and terrain")
	game._change_role("builder")
	game._change_mode("build")
	game.primary_action()
	_check(game.world.get_cell(Vector2i(10, 29)) == 4, "Returning to the builder authorizes real construction")
	game._change_role("invalid-role")
	_check(game.role == "builder", "Unknown roles cannot bypass the controller's authorization")


func _test_melee() -> void:
	for role: String in ["builder", "sword"]:
		_fresh(role)
		var enemy: Dictionary = _enemy("sword", game.player + Vector2(30.0, 0.0))
		enemy["state"] = "recover"
		enemy["timer"] = 999.0
		game.enemies.append(enemy)
		game.primary_action()
		_check(enemy["health"] == 10, role + " starts a readable attack before applying damage")
		_advance(0.10)
		_check(enemy["health"] == 10, role + " cannot hit before its attack impact frame")
		_advance(0.06)
		var expected: int = 8 if role == "sword" else 9
		_check(enemy["health"] == expected, role + " applies its distinct damage at impact")
		_advance(0.50)
		_check(enemy["health"] == expected, role + " applies one hit per attack, including recovery")
	_fresh("sword")
	var back: Dictionary = _enemy("sword", game.player - Vector2(30.0, 0.0))
	game.enemies.append(back)
	game._attack_facing = 1.0
	game._apply_melee_hit()
	_check(back["health"] == 10, "A sword swing cannot damage a target behind the player")
	for role: String in ["builder", "sword"]:
		_fresh(role)
		var distant: Dictionary = _enemy("sword", game.player + Vector2(42.0, 0.0))
		game.enemies.append(distant)
		game._attack_facing = 1.0
		game._apply_melee_hit()
		_check(distant["health"] == (8 if role == "sword" else 10), role + " uses its own melee reach")


func _test_bow() -> void:
	_fresh("archer")
	var ammo: int = game.arrow_count
	game.primary_action()
	_check(game._bow_charging and game.arrows.is_empty(), "Pressing ARC begins charging without firing")
	_advance(1.10)
	_check(game._bow_charging and is_equal_approx(game._bow_charge, 0.85), "Holding ARC reaches a bounded full charge")
	_check(game.arrows.is_empty() and game.arrow_count == ammo, "Holding a charged bow never automatically fires or spends ammunition")
	var charged: float = game._bow_charge
	game.primary_action()
	_check(is_equal_approx(game._bow_charge, charged), "A repeated press while held cannot erase accumulated bow charge")
	game._release_primary()
	_check(not game._bow_charging and game.arrows.size() == 1 and game.arrow_count == ammo - 1, "Releasing a charged bow fires exactly one arrow and spends one ammunition")
	if not game.arrows.is_empty():
		_check(game.arrows[0]["damage"] == 2, "A sufficiently charged player arrow deals two damage")
	game._release_primary()
	_check(game.arrows.size() == 1 and game.arrow_count == ammo - 1, "Duplicate bow releases cannot fire twice")
	_fresh("archer")
	game.primary_action()
	game._release_primary()
	_check(game.arrows.size() == 1 and game.arrows[0]["damage"] == 1, "A quick bow release produces the weaker arrow")
	_fresh("archer")
	game.arrow_count = 0
	game.primary_action()
	game._release_primary()
	_check(not game._bow_charging and game.arrows.is_empty() and game.arrow_count == 0, "An empty quiver cannot charge, fire or become negative")
	_fresh("archer")
	game.primary_action()
	game._change_role("sword")
	game._release_primary()
	_check(not game._bow_charging and game.arrows.is_empty(), "Changing class cancels an unfinished bow charge")


func _test_projectile_terrain() -> void:
	_fresh("archer")
	var enemy: Dictionary = _enemy("sword", Vector2(232.0, 464.0), 5)
	game.enemies.append(enemy)
	_wall(true)
	_check(not game._line_clear(Vector2(160, 455), Vector2(232, 455)), "The terrain wall blocks combat line of sight")
	game._add_projectile(Vector2(160, 455), Vector2(1000, 0), "player", 2)
	game._update_projectiles(0.1)
	_check(game.arrows.is_empty() and enemy["health"] == 5, "A fast arrow collides with the first wall instead of tunnelling into the enemy")
	_check(game.world.get_cell(Vector2i(12, 28)) == 2, "An arrow does not destroy natural stone terrain")
	_wall(false)
	_check(game._line_clear(Vector2(160, 455), Vector2(232, 455)), "Removing the obstruction restores line of sight")
	game._add_projectile(Vector2(160, 455), Vector2(1000, 0), "player", 2)
	game._update_projectiles(0.1)
	_check(game.arrows.is_empty() and enemy["health"] == 3, "An unobstructed player arrow hits its enemy once")
	game._add_projectile(Vector2(120, 460), Vector2(350, 0), "player", 2)
	game._update_projectiles(0.1)
	_check(game.health == 100, "A player's own projectile never damages the player")


func _test_bow_cancellation() -> void:
	for reason: String in ["pause", "focus", "touch_cancel"]:
		_fresh("archer")
		var ammo: int = game.arrow_count
		game.hud._begin_pointer(90, game.hud._primary_center())
		_advance(0.30)
		_check(game._bow_charging, "The bow is genuinely charging before cancellation by " + reason)
		if reason == "pause":
			game.hud.show_menu()
		elif reason == "focus":
			game.hud._notification(Control.NOTIFICATION_APPLICATION_FOCUS_OUT)
		else:
			var cancel := InputEventScreenTouch.new()
			cancel.index = 90
			cancel.pressed = false
			cancel.canceled = true
			game.hud._input(cancel)
		_check(not game._bow_charging and game.arrows.is_empty() and game.arrow_count == ammo, "Cancellation by " + reason + " lowers the bow without firing or spending ammunition")
		_check(not game.hud.releasing_canceled and game.hud._owners.is_empty(), "Cancellation by " + reason + " restores transient release state and pointer ownership")


func _test_shield() -> void:
	_fresh("sword")
	game._secondary_pressed()
	_check(game._blocking, "Holding the sword character's secondary action raises the shield")
	game._damage(13, game.player + Vector2(25, 0))
	_check(game.health == 97 and is_equal_approx(game.stamina, 82.0), "A frontal shield block reduces damage and pays its stamina cost")
	_fresh("sword")
	game._secondary_pressed()
	game._damage(13, game.player - Vector2(25, 0))
	_check(game.health == 87 and is_equal_approx(game.stamina, 100.0), "A raised shield does not protect against a rear attack")
	_fresh("sword")
	game.facing = -1.0
	game._secondary_pressed()
	game._damage(13, game.player - Vector2(25, 0))
	_check(game.health == 97, "Shield direction follows the character when facing left")
	_fresh("sword")
	game._secondary_pressed()
	game._secondary_released()
	game._damage(13, game.player + Vector2(25, 0))
	_check(not game._blocking and game.health == 87, "Releasing SCUT immediately restores normal incoming damage")
	_fresh("sword")
	game.stamina = 14.0
	game._secondary_pressed()
	game._damage(13, game.player + Vector2(25, 0))
	_check(not game._blocking and game.health == 87, "Insufficient stamina cannot raise a working shield")
	_fresh("sword")
	game.stamina = 16.0
	game._secondary_pressed()
	game._damage(13, game.player + Vector2(25, 0))
	_check(not game._blocking and game.stamina >= 0.0, "The final shield block exhausts guard without producing negative stamina")
	_fresh("builder")
	game._secondary_pressed()
	_check(game._repairing and not game._blocking, "The builder's secondary action repairs instead of granting a shield")
	game._secondary_released()
	_check(not game._repairing, "Releasing the builder's secondary action stops repairs")


func _test_enemy_sword() -> void:
	_fresh()
	var enemy: Dictionary = _enemy("sword", game.player + Vector2(24, 0))
	game.enemies.append(enemy)
	game._update_enemies(0.01)
	_check(enemy["state"] == "windup" and game.health == 100, "A nearby enemy swordsman telegraphs its attack before damage")
	game._update_enemies(0.20)
	_check(game.health == 100 and enemy["state"] == "windup", "The swordsman cannot damage the player during its windup")
	game._update_enemies(0.11)
	_check(game.health == 87 and enemy["state"] == "recover", "Completing the windup applies one sword hit and begins recovery")
	game._hurt_clock = 0.0
	game._update_enemies(0.20)
	_check(game.health == 87, "Enemy recovery cannot repeatedly apply the completed hit")
	game._update_enemies(0.30)
	game._update_enemies(0.01)
	_check(enemy["state"] != "windup" and game.health == 87, "Enemy cooldown survives recovery before the next windup")
	_fresh()
	enemy = _enemy("sword", game.player + Vector2(24, 0))
	game.enemies.append(enemy)
	game._update_enemies(0.01)
	game.player -= Vector2(70, 0)
	game._update_enemies(0.31)
	_check(game.health == 100, "Dodging out of reach during windup avoids the enemy's strike")


func _test_enemy_archer() -> void:
	_fresh()
	var enemy: Dictionary = _enemy("archer", Vector2(264, 464), 3)
	game.enemies.append(enemy)
	_wall(true)
	_enemy_steps(70)
	_check(game.arrows.is_empty() and enemy["state"] != "aim", "An enemy archer cannot begin shooting through solid terrain")
	enemy["state"] = "aim"
	enemy["timer"] = 0.01
	game._update_enemies(0.02)
	_check(game.arrows.is_empty(), "The enemy archer rechecks line of sight when releasing its shot")
	_wall(false)
	enemy["state"] = "patrol"
	enemy["cooldown"] = 0.0
	game._update_enemies(0.01)
	_check(enemy["state"] == "aim" and game.arrows.is_empty(), "A clear shot starts a visible archer aiming phase")
	_enemy_steps(40)
	_check(game.arrows.is_empty(), "Enemy archers do not fire before the aiming phase ends")
	_enemy_steps(18)
	_check(game.arrows.size() == 1 and game.arrows[0]["owner"] == "enemy", "Completing an unobstructed aim creates one hostile projectile")
	_enemy_steps(15)
	_check(enemy["state"] == "recover", "The enemy archer recovers after firing instead of instantly shooting again")


func _test_enemy_builder() -> void:
	_fresh()
	var enemy: Dictionary = _enemy("builder", Vector2(264, 464), 4)
	game.enemies.append(enemy)
	var inventory: Dictionary = game.world.inventory.duplicate(true)
	for attempt: int in range(12):
		game._enemy_engineering(enemy)
	_check(game.world.inventory == inventory, "Enemy construction never spends the player's materials")
	_check(int(enemy["build_count"]) > 0 and int(enemy["build_count"]) <= 2, "An enemy builder creates a useful but finite number of barriers")
	_check(int(enemy["wood"]) >= 0 and int(enemy["wood"]) < 18, "Enemy construction pays from its own finite wood supply")
	var stable_count: int = int(enemy["build_count"])
	var stable_wood: int = int(enemy["wood"])
	for attempt: int in range(20):
		game._enemy_engineering(enemy)
	_check(int(enemy["build_count"]) == stable_count and int(enemy["wood"]) == stable_wood, "An exhausted enemy builder cannot generate unlimited structures or materials")
	if not game._structure_hp.is_empty():
		var repair_cell: Vector2i = game._structure_hp.keys()[0]
		var hp_before: int = int(game._structure_hp[repair_cell])
		game._damage_structure(repair_cell, 1)
		game._enemy_engineering(enemy)
		_check(int(game._structure_hp[repair_cell]) == hp_before, "An enemy builder can repair nearby damage before constructing again")
		_check(int(enemy["wood"]) == stable_wood - 1 and game.world.inventory == inventory, "Enemy repairs consume private wood without taking the player's inventory")
		enemy["wood"] = 0
		game._damage_structure(repair_cell, 1)
		game._enemy_engineering(enemy)
		_check(int(game._structure_hp[repair_cell]) == hp_before - 1, "An enemy without supplies cannot repair a structure for free")
	_fresh()
	enemy = _enemy("builder", Vector2(264, 464), 4)
	enemy["wood"] = 0
	game.enemies.append(enemy)
	var cells: PackedInt32Array = game.world.cells.duplicate()
	game._enemy_engineering(enemy)
	_check(game.world.cells == cells and int(enemy["build_count"]) == 0, "A builder with no wood cannot create a free barrier")
