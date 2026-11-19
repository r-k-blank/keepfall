class_name PAEnemyDirector
extends RefCounted
## Small state machines share the real terrain/body collision with the player.
## No damage during windup, no shots through walls, and finite builder supplies.

static func update(game, delta: float) -> void:
	for enemy: Dictionary in game.enemies:
		if int(enemy.get("health", 0)) <= 0:
			continue
		_ensure(enemy)
		enemy["cooldown"] = maxf(0.0, float(enemy["cooldown"]) - delta)
		enemy["flash"] = maxf(0.0, float(enemy["flash"]) - delta)
		enemy["attack_clock"] = maxf(0.0, float(enemy["attack_clock"]) - delta)
		var position: Vector2 = enemy["position"]
		var difference: Vector2 = game.player - position
		var velocity: Vector2 = enemy["velocity"]
		velocity.x = 0.0
		velocity.y = minf(velocity.y + 650.0 * delta, 400.0)
		var state: String = str(enemy["state"])
		var kind: String = str(enemy["kind"])
		var direction: float = signf(difference.x) if absf(difference.x) > 1.0 else float(enemy["facing"])
		if state == "windup" or state == "aim":
			enemy["timer"] = float(enemy["timer"]) - delta
			if float(enemy["timer"]) <= 0.0:
				if state == "aim":
					if game._line_clear(position - Vector2(0, 5), game.player - Vector2(0, 5)):
						var aim: Vector2 = (game.player - position).normalized()
						aim.y -= clampf(absf(difference.x) / 600.0, 0.0, 0.35)
						game._add_projectile(position + Vector2(float(enemy["facing"]) * 12, -5), aim.normalized() * 225.0, "enemy", 9)
				else:
					if difference.length() < 37.0 and difference.x * float(enemy["facing"]) >= -7.0 and game._line_clear(position, game.player):
						game._damage(13 if kind == "sword" else 7, position)
					else:
						game._enemy_strike_structure(enemy)
				enemy["state"] = "recover"
				enemy["timer"] = 0.48 if kind != "archer" else 0.65
				enemy["cooldown"] = 0.70 if kind != "archer" else 1.45
		elif state == "recover":
			enemy["timer"] = float(enemy["timer"]) - delta
			if float(enemy["timer"]) <= 0.0:
				enemy["state"] = "patrol"
		else:
			var sees_player: bool = absf(difference.x) < 285.0 and absf(difference.y) < 145.0
			if kind == "archer":
				if sees_player:
					enemy["facing"] = direction
					if absf(difference.x) < 85.0:
						velocity.x = -direction * 43.0
					elif absf(difference.x) > 245.0:
						velocity.x = direction * 30.0
					if float(enemy["cooldown"]) <= 0.0 and game._line_clear(position - Vector2(0, 5), game.player - Vector2(0, 5)):
						enemy["state"] = "aim"
						enemy["timer"] = 0.55
						enemy["attack_clock"] = 0.55
				else:
					velocity.x = _patrol(enemy, position)
			elif kind == "builder":
				if sees_player and difference.length() < 62.0:
					enemy["facing"] = direction
					velocity.x = -direction * 30.0
					if difference.length() < 30.0 and float(enemy["cooldown"]) <= 0.0:
						_windup(enemy, 0.34)
				else:
					var home: Vector2 = enemy["home"]
					velocity.x = signf(home.x - position.x) * 26.0 if absf(home.x - position.x) > 30 else 0.0
					if float(enemy["cooldown"]) <= 0.0:
						game._enemy_engineering(enemy)
						enemy["cooldown"] = 2.5
			else:
				if sees_player:
					enemy["facing"] = direction
					if difference.length() < 36.0 and float(enemy["cooldown"]) <= 0.0:
						_windup(enemy, 0.30)
					elif absf(difference.x) > 24.0:
						velocity.x = direction * 52.0
				else:
					velocity.x = _patrol(enemy, position)
		# A short forward probe avoids marching into pits. A blocked grounded
		# soldier can jump a step or strike a player-built obstruction.
		if absf(velocity.x) > 1.0 and bool(enemy["grounded"]):
			var ahead: Vector2 = position + Vector2(signf(velocity.x) * 15, 0)
			var foot: Vector2i = Vector2i(floori(ahead.x / 16.0), floori((position.y + 18) / 16.0))
			var safe_floor: bool = false
			for depth: int in range(4):
				if game.world.is_solid(foot + Vector2i(0, depth)):
					safe_floor = true
					break
			if not safe_floor:
				velocity.x = 0.0
				enemy["facing"] = -float(enemy["facing"])
			var probe: Dictionary = game._move_body(position, Vector2(velocity.x, 0), delta)
			if absf(float(probe["position"].x) - position.x) < 0.1:
				var obstacle: Vector2i = Vector2i(floori(ahead.x / 16.0), floori(position.y / 16.0))
				if game.world.get_cell(obstacle) in [4, 7] and kind == "sword" and float(enemy["cooldown"]) <= 0:
					_windup(enemy, 0.30)
				elif kind != "archer":
					velocity.y = -220.0
		var moved: Dictionary = game._move_body(position, velocity, delta)
		enemy["position"] = moved["position"]
		enemy["velocity"] = moved["velocity"]
		enemy["grounded"] = bool(moved["grounded"])
		if bool(moved["grounded"]):
			enemy["movement_distance"] = float(enemy["movement_distance"]) + absf(float(moved["position"].x) - position.x)
		enemy["run_phase"] = float(enemy["run_phase"]) + absf(float(moved["velocity"].x)) * delta * (0.125 if kind == "builder" else (8.0 / 32.0 if kind == "archer" and str(enemy["state"]) == "aim" else 8.0 / 48.0))

static func _windup(enemy: Dictionary, duration: float) -> void:
	enemy["state"] = "windup"
	enemy["timer"] = duration
	enemy["attack_clock"] = duration + 0.20

static func _patrol(enemy: Dictionary, position: Vector2) -> float:
	if position.x <= float(enemy["patrol_left"]):
		enemy["facing"] = 1.0
	elif position.x >= float(enemy["patrol_right"]):
		enemy["facing"] = -1.0
	return float(enemy["facing"]) * 22.0

static func _ensure(enemy: Dictionary) -> void:
	if str(enemy.get("kind", "sword")) == "guard":
		enemy["kind"] = "sword"
	var position: Vector2 = enemy["position"]
	var defaults: Dictionary = {"state": "patrol", "timer": 0.0, "facing": -1.0, "grounded": false, "home": position,
		"patrol_left": position.x - 50, "patrol_right": position.x + 50, "wood": 18, "build_count": 0,
		"run_phase": 0.0, "movement_distance": 0.0, "attack_clock": 0.0, "cooldown": 0.0, "flash": 0.0, "velocity": Vector2.ZERO}
	for key: String in defaults:
		if not enemy.has(key):
			enemy[key] = defaults[key]
