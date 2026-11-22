class_name KFCombat
extends RefCounted
## Class actions: Knight sword, shield, bombs and Shield Rush; Archer bow,
## dagger and Rope Arrow; Builder pickaxe strikes, hammer repair and Scaffold.
## Damage itself goes through KFSession.hit_player(), which owns the rules
## (friendly fire, shields, phases, deaths).

enum Attack { NONE, SLASH, POWER, SPIN, STAB, PICK }
enum Hit { NONE, HIT, BLOCKED }

const POWER_CHARGE: float = 0.4
const SPIN_CHARGE: float = 1.05
const MAX_CHARGE: float = 1.6
const RUSH_SPEED: float = 190.0
const RUSH_TIME: float = 0.24
const RUSH_DAMAGE: int = 1
const RUSH_KNOCK: float = 230.0
const BOW_STAGE_TIMES: Array[float] = [0.22, 0.65]
const ARROW_SPEED: Array[float] = [150.0, 230.0, 300.0]
const ARROW_DAMAGE: Array[int] = [1, 1, 2]
const ARROW_KNOCK: float = 60.0
## Arrows lose half their bite beyond this distance.
const ARROW_FAR: float = 120.0
const BOW_COOLDOWN: float = 0.2
const MAX_DRAW: float = 1.2
const AUTO_AIM_RANGE: float = 170.0
const BOMB_THROW_SPEED: float = 170.0
const BOMB_RADIUS: float = 26.0
const BOMB_BLOCK_DAMAGE: int = 4
const BOMB_PLAYER_DAMAGE: int = 6
const BOMB_KNOCK: float = 220.0
const ROPE_ARROW_SPEED: float = 300.0
const ROPE_LENGTH: int = 12
const ROPE_LIFE: float = 15.0
const SCAFFOLD_LENGTH: int = 5
const SCAFFOLD_LIFE: float = 20.0
## Damage to a tree trunk by attack kind: every class can chop.
## Damage to a siege engine by attack kind.
const WRECK: Dictionary = {Attack.SLASH: 2, Attack.POWER: 4, Attack.SPIN: 3, Attack.STAB: 1, Attack.PICK: 3}
const CHOP: Dictionary = {Attack.SLASH: 1, Attack.POWER: 3, Attack.SPIN: 2, Attack.STAB: 1, Attack.PICK: 1}
const REPAIR_INTERVAL: float = 0.3

## hit: seconds until the blow lands; dur: total length; reach/height: box in
## front of the feet; block: damage to wooden blocks; lunge: forward speed.
const SPECS: Dictionary = {
	Attack.SLASH: {"hit": 0.06, "dur": 0.28, "reach": 14.0, "dmg": 2, "knock": 110.0, "block": 0},
	Attack.POWER: {"hit": 0.09, "dur": 0.5, "reach": 17.0, "dmg": 4, "knock": 170.0, "block": 2, "lunge": 150.0},
	Attack.SPIN: {"hit": 0.1, "dur": 0.5, "reach": 14.0, "dmg": 3, "knock": 140.0, "block": 1, "both": true},
	Attack.STAB: {"hit": 0.05, "dur": 0.32, "reach": 11.0, "dmg": 2, "knock": 70.0, "block": 0},
	Attack.PICK: {"hit": 0.06, "dur": 0.3, "reach": 12.0, "dmg": 1, "knock": 60.0, "block": 0},
}


static func step_player(s: KFSession, p: KFPlayerSim, intent: KFIntent, dt: float) -> void:
	p.cooldown = maxf(0.0, p.cooldown - dt)
	p.special_cd = maxf(0.0, p.special_cd - dt)
	p.repair_timer = maxf(0.0, p.repair_timer - dt)
	var use_pressed: bool = intent.use_held and not p.prev_use
	var secondary_pressed: bool = intent.secondary_held and not p.prev_secondary
	p.prev_use = intent.use_held
	p.prev_secondary = intent.secondary_held
	if intent.aim.length() > 0.3:
		p.aim_dir = intent.aim.normalized()
		p.aim_manual = true
	if p.stun > 0.0:
		p.charging = false
		p.charge = 0.0
		p.shielding = false
		p.attack = Attack.NONE
		return
	_advance_attack(s, p, dt)
	if p.rush_timer > 0.0:
		_rush_contact(s, p)
	match p.cls:
		KFClasses.KNIGHT:
			_knight(s, p, intent, use_pressed, dt)
		KFClasses.ARCHER:
			_archer(s, p, intent, secondary_pressed, dt)
		KFClasses.BUILDER:
			_builder(s, p, intent)
	if intent.special_pressed and p.special_cd <= 0.0 and p.attack == Attack.NONE:
		_special(s, p, intent)


static func start_attack(s: KFSession, p: KFPlayerSim, kind: int) -> void:
	p.attack = kind
	p.attack_t = 0.0
	p.attack_hit = false
	p.attack_hits.clear()
	p.action_serial += 1
	var spec: Dictionary = SPECS[kind]
	if spec.has("lunge") and p.grounded:
		p.vel.x = p.facing * float(spec["lunge"])
	s.events.append({"type": "attack", "id": p.id, "kind": kind})


## Melee strike of a builder's pickaxe when an enemy stands in front.
static func try_pick_attack(s: KFSession, p: KFPlayerSim) -> bool:
	if p.attack != Attack.NONE or p.cooldown > 0.0:
		return p.attack == Attack.PICK
	var front: Rect2 = _front_box(p, float(SPECS[Attack.PICK]["reach"]), false)
	if enemy_in_box(s, p, front) == null and not engine_in_box(s, p, front):
		return false
	start_attack(s, p, Attack.PICK)
	p.swing_timer = KFSession.SWING_TIME
	return true


static func enemy_in_box(s: KFSession, p: KFPlayerSim, box: Rect2) -> KFPlayerSim:
	for o: KFPlayerSim in s.players:
		if o != p and o.alive and o.team != p.team and box.intersects(o.rect()):
			return o
	return null


## Whether an enemy siege engine stands in `box`.
static func engine_in_box(s: KFSession, p: KFPlayerSim, box: Rect2) -> bool:
	for m: KFMachine in s.machines:
		if m.team != p.team and box.intersects(m.rect()):
			return true
	return false


static func bow_stage(charge: float) -> int:
	if charge < BOW_STAGE_TIMES[0]:
		return 0
	if charge < BOW_STAGE_TIMES[1]:
		return 1
	return 2


## Low-arc launch direction that hits `to` from `from` at `speed`, or a 45°
## lob toward it when out of range.
static func ballistic_dir(from: Vector2, to: Vector2, speed: float, gravity: float) -> Vector2:
	var d: Vector2 = to - from
	var side: float = 1.0 if d.x >= 0.0 else -1.0
	var x: float = absf(d.x)
	var y: float = -d.y
	if x < 1.0:
		return Vector2(0.0, -1.0 if y > 0.0 else 1.0)
	var v2: float = speed * speed
	var disc: float = v2 * v2 - gravity * (gravity * x * x + 2.0 * y * v2)
	if disc < 0.0:
		return Vector2(side, -1.0).normalized()
	var theta: float = atan((v2 - sqrt(disc)) / (gravity * x))
	return Vector2(cos(theta) * side, -sin(theta))


## High-arc launch direction (catapults): over walls instead of into them.
static func lob_dir(from: Vector2, to: Vector2, speed: float, gravity: float) -> Vector2:
	var d: Vector2 = to - from
	var side: float = 1.0 if d.x >= 0.0 else -1.0
	var x: float = maxf(1.0, absf(d.x))
	var v2: float = speed * speed
	var disc: float = v2 * v2 - gravity * (gravity * x * x + 2.0 * -d.y * v2)
	if disc < 0.0:
		return Vector2(side, -1.0).normalized()
	var theta: float = atan((v2 + sqrt(disc)) / (gravity * x))
	return Vector2(cos(theta) * side, -sin(theta))


## Grid line of sight between two points for a member of `team`.
static func line_of_sight(world: KFWorldGrid, a: Vector2, b: Vector2, team: int) -> bool:
	var dist: float = a.distance_to(b)
	var steps: int = maxi(1, ceili(dist / 4.0))
	for i: int in range(1, steps):
		var c: Vector2i = KFWorldGrid.cell_at(a.lerp(b, float(i) / steps))
		if KFBlocks.blocks_team(world.get_block(c.x, c.y), team):
			return false
	return true


static func nearest_visible_enemy(s: KFSession, p: KFPlayerSim, max_range: float) -> KFPlayerSim:
	var best: KFPlayerSim = null
	var best_d: float = max_range
	for o: KFPlayerSim in s.players:
		if o == p or not o.alive or o.team == p.team or s.hidden_from(p, o):
			continue
		var d: float = p.chest().distance_to(o.chest())
		if d < best_d and line_of_sight(s.world, p.chest(), o.chest(), p.team):
			best = o
			best_d = d
	return best


# ------------------------------------------------------------------ classes
static func _knight(s: KFSession, p: KFPlayerSim, intent: KFIntent, use_pressed: bool, dt: float) -> void:
	p.shielding = intent.secondary_held and p.attack == Attack.NONE and p.rush_timer <= 0.0
	if p.shielding:
		p.charging = false
		p.charge = 0.0
		return
	var item: int = p.current_item()
	if item == KFItems.BOMB:
		p.charging = false
		p.charge = 0.0
		if use_pressed and p.bombs > 0 and p.cooldown <= 0.0 and p.attack == Attack.NONE:
			_throw_bomb(s, p)
		return
	if p.charging:
		if intent.use_held:
			p.charge = minf(p.charge + dt, MAX_CHARGE)
			return
		var kind: int = Attack.SLASH
		if p.charge >= SPIN_CHARGE:
			kind = Attack.SPIN
		elif p.charge >= POWER_CHARGE:
			kind = Attack.POWER
		p.charging = false
		p.charge = 0.0
		start_attack(s, p, kind)
	elif intent.use_held and p.attack == Attack.NONE and p.cooldown <= 0.0:
		p.charging = true
		p.charge = 0.0


static func _archer(s: KFSession, p: KFPlayerSim, intent: KFIntent, secondary_pressed: bool, dt: float) -> void:
	if p.charging:
		if intent.use_held:
			p.charge = minf(p.charge + dt, MAX_DRAW)
			if p.aim_manual:
				p.facing = 1 if p.aim_dir.x >= 0.0 else -1
			return
		_shoot_arrow(s, p, KFProjectile.Kind.ARROW, ARROW_SPEED[bow_stage(p.charge)], ARROW_DAMAGE[bow_stage(p.charge)])
		p.charging = false
		p.charge = 0.0
		p.cooldown = BOW_COOLDOWN
		return
	if intent.use_held and p.attack == Attack.NONE and p.cooldown <= 0.0:
		p.charging = true
		p.charge = 0.0
		p.aim_manual = intent.aim.length() > 0.3
		return
	if secondary_pressed and p.attack == Attack.NONE and p.cooldown <= 0.0:
		start_attack(s, p, Attack.STAB)


static func _builder(s: KFSession, p: KFPlayerSim, intent: KFIntent) -> void:
	p.charging = false
	if not intent.secondary_held or p.repair_timer > 0.0:
		return
	for m: KFMachine in s.machines:
		if m.team == p.team and m.hp < KFMachine.MAX_HP[m.kind] and m.pos.distance_to(p.pos) < 30.0:
			m.hp = mini(KFMachine.MAX_HP[m.kind], m.hp + 2)
			p.repair_timer = REPAIR_INTERVAL
			p.swing_timer = KFSession.SWING_TIME
			p.action_serial += 1
			s.events.append({"type": "repaired", "cell": KFWorldGrid.cell_at(m.pos - Vector2(0, 6))})
			return
	var cell: Vector2i = intent.target_cell if intent.has_target else _damaged_block_near(s, p)
	if not s.world.in_bounds(cell.x, cell.y) or not KFBlocks.is_placed(s.world.get_block(cell.x, cell.y)):
		return
	if KFWorldGrid.cell_center(cell).distance_to(p.chest()) > KFSession.BUILD_REACH:
		return
	if s.world.repair(cell.x, cell.y, 1):
		p.repair_timer = REPAIR_INTERVAL
		p.swing_timer = KFSession.SWING_TIME
		p.action_serial += 1
		s.events.append({"type": "repaired", "cell": cell})


static func _damaged_block_near(s: KFSession, p: KFPlayerSim) -> Vector2i:
	var center: Vector2i = KFWorldGrid.cell_at(p.chest())
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: float = INF
	for y: int in range(center.y - 5, center.y + 6):
		for x: int in range(center.x - 5, center.x + 6):
			if s.world.get_damage(x, y) > 0 and KFBlocks.is_placed(s.world.get_block(x, y)):
				var d: float = KFWorldGrid.cell_center(Vector2i(x, y)).distance_to(p.chest())
				if d < best_d:
					best = Vector2i(x, y)
					best_d = d
	return best


static func _special(s: KFSession, p: KFPlayerSim, intent: KFIntent) -> void:
	match p.cls:
		KFClasses.KNIGHT:
			p.shielding = false
			p.charging = false
			p.charge = 0.0
			p.rush_timer = RUSH_TIME
			p.attack_hits.clear()
			p.special_cd = KFClasses.SPECIAL_COOLDOWN[p.cls]
			s.events.append({"type": "rush", "id": p.id})
		KFClasses.ARCHER:
			var dir: Vector2 = intent.aim.normalized() if intent.aim.length() > 0.3 else Vector2(p.facing, -1.2).normalized()
			p.aim_dir = dir
			p.aim_manual = true
			_shoot_arrow(s, p, KFProjectile.Kind.ROPE_ARROW, ROPE_ARROW_SPEED, 0)
			p.special_cd = KFClasses.SPECIAL_COOLDOWN[p.cls]
		KFClasses.BUILDER:
			if s.spawn_scaffold(p):
				p.special_cd = KFClasses.SPECIAL_COOLDOWN[p.cls]


# ------------------------------------------------------------------ actions
static func _advance_attack(s: KFSession, p: KFPlayerSim, dt: float) -> void:
	if p.attack == Attack.NONE:
		return
	p.attack_t += dt
	var spec: Dictionary = SPECS[p.attack]
	if not p.attack_hit and p.attack_t >= float(spec["hit"]):
		p.attack_hit = true
		_melee(s, p, spec)
	if p.attack_t >= float(spec["dur"]):
		p.attack = Attack.NONE
		p.cooldown = 0.04


static func _front_box(p: KFPlayerSim, reach: float, both: bool) -> Rect2:
	var x0: float = p.pos.x - reach if (both or p.facing < 0) else p.pos.x
	return Rect2(x0, p.pos.y - 21.0, reach * 2.0 if both else reach, 22.0)


static func _melee(s: KFSession, p: KFPlayerSim, spec: Dictionary) -> void:
	var reach: float = float(spec["reach"])
	var both: bool = bool(spec.get("both", false))
	var box: Rect2 = _front_box(p, reach, both)
	for o: KFPlayerSim in s.players:
		if o == p or not o.alive or o.team == p.team or p.attack_hits.has(o.id):
			continue
		if box.intersects(o.rect()):
			p.attack_hits.append(o.id)
			var dir: float = 1.0 if o.pos.x >= p.pos.x else -1.0
			var result: int = s.hit_player(o, int(spec["dmg"]), p, Vector2(dir, 0.0), float(spec["knock"]))
			if result == Hit.BLOCKED and p.attack == Attack.SLASH:
				p.stun = 0.12
				p.vel.x = -dir * 60.0
	for m: KFMachine in s.machines.duplicate():
		if m.team != p.team and box.intersects(m.rect()):
			s.damage_machine(m, int(WRECK.get(p.attack, 1)), p)
	var sides: Array[int] = [p.facing]
	if both:
		sides = [-1, 1]
	for side: int in sides:
		var trunk: Vector2i = _trunk_in_reach(s, p, side, reach)
		if trunk.x >= 0:
			s.damage_block(trunk, int(CHOP.get(p.attack, 0)), p)
	var block_damage: int = int(spec["block"])
	if block_damage <= 0:
		return
	for side: int in sides:
		var cell: Vector2i = _first_block_in_reach(s, p, side, reach)
		var id: int = s.world.get_block(cell.x, cell.y)
		var siege_target: bool = id == KFBlocks.THRONE
		if id == KFBlocks.TRUNK:
			continue
		if (KFBlocks.is_wooden(id) or siege_target) and KFBlocks.is_breakable(id) and KFBlocks.door_team(id) != p.team:
			s.damage_block(cell, block_damage, p)


## First non-air cell in front of the body at chest, feet or head height.
static func _first_block_in_reach(s: KFSession, p: KFPlayerSim, side: int, reach: float) -> Vector2i:
	var d: float = 4.0
	while d <= reach:
		for h: float in [12.0, 4.0, 19.0]:
			var cell: Vector2i = KFWorldGrid.cell_at(Vector2(p.pos.x + side * d, p.pos.y - h))
			if s.world.get_block(cell.x, cell.y) != KFBlocks.AIR:
				return cell
		d += 4.0
	return Vector2i(-1, -1)


## The trunk to chop: at knee or chest height, up to `reach` px ahead.
static func _trunk_in_reach(s: KFSession, p: KFPlayerSim, side: int, reach: float) -> Vector2i:
	var d: float = 0.0
	while d <= reach:
		for h: float in [4.0, 12.0]:
			var cell: Vector2i = KFWorldGrid.cell_at(Vector2(p.pos.x + side * d, p.pos.y - h))
			if s.world.get_block(cell.x, cell.y) == KFBlocks.TRUNK:
				return cell
		d += 3.0
	return Vector2i(-1, -1)


static func _rush_contact(s: KFSession, p: KFPlayerSim) -> void:
	var box: Rect2 = p.rect().grow_individual(3.0 if p.facing < 0 else 0.0, 0.0, 3.0 if p.facing > 0 else 0.0, 0.0)
	for o: KFPlayerSim in s.players:
		if o == p or not o.alive or o.team == p.team or p.attack_hits.has(o.id):
			continue
		if box.intersects(o.rect()):
			p.attack_hits.append(o.id)
			s.hit_player(o, RUSH_DAMAGE, p, Vector2(p.facing, 0.0), RUSH_KNOCK, false)
			o.stun = maxf(o.stun, 0.45)
	var x: int = floori((p.pos.x + p.facing * 5.0) / KFBlocks.TILE)
	for h: float in [4.0, 12.0, 18.0]:
		var cell: Vector2i = Vector2i(x, floori((p.pos.y - h) / KFBlocks.TILE))
		var id: int = s.world.get_block(cell.x, cell.y)
		if KFBlocks.door_team(id) >= 0 and KFBlocks.door_team(id) != p.team:
			s.remove_block(cell, null)


static func _throw_bomb(s: KFSession, p: KFPlayerSim) -> void:
	var dir: Vector2 = p.aim_dir if p.aim_manual else Vector2(p.facing, -0.7).normalized()
	if dir.y > 0.6:
		dir = Vector2(dir.x * 0.3, 1.0).normalized()
	var b: KFProjectile = s.spawn_projectile(KFProjectile.Kind.BOMB, p, p.chest() + Vector2(p.facing * 3.0, -2.0), dir * BOMB_THROW_SPEED + Vector2(p.vel.x * 0.5, 0.0), 0)
	b.fuse = KFProjectile.BOMB_FUSE
	p.bombs -= 1
	p.cooldown = 0.4
	p.swing_timer = KFSession.SWING_TIME
	p.action_serial += 1
	if p.bombs <= 0:
		p.selected = 0


static func _shoot_arrow(s: KFSession, p: KFPlayerSim, kind: int, speed: float, damage: int) -> void:
	var dir: Vector2 = Vector2(p.facing, -0.06).normalized()
	if p.aim_manual:
		dir = p.aim_dir
	elif kind == KFProjectile.Kind.ARROW:
		var target: KFPlayerSim = nearest_visible_enemy(s, p, AUTO_AIM_RANGE)
		if target != null:
			dir = ballistic_dir(p.chest(), target.chest(), speed, KFProjectile.ARROW_GRAVITY)
	p.facing = 1 if dir.x >= 0.0 else -1
	s.spawn_projectile(kind, p, p.chest() + dir * 4.0, dir * speed, damage)
	p.aim_manual = false
	p.reveal_timer = KFSession.REVEAL_TIME
	p.action_serial += 1


static func explode(s: KFSession, b: KFProjectile) -> void:
	explode_at(s, b.pos, s.player_by_id(b.owner_id), BOMB_RADIUS, BOMB_BLOCK_DAMAGE, BOMB_PLAYER_DAMAGE, BOMB_KNOCK)


## Boulders hit hardest at the point of impact. The Throne shrugs off most of
## any blast, so it must be broken up close or bombarded for long.
static func _blast_damage(id: int, block_damage: int, distance: float, style: String) -> int:
	if id == KFBlocks.THRONE:
		return mini(block_damage, 2 if style == "impact" else 3)
	if style == "impact":
		return maxi(1, roundi(block_damage * (1.1 - 0.5 * distance)))
	return block_damage


## A blast: wrecks buildings and trees and hurts everyone near (allies of the
## owner excepted). Kegs caught in it go off a moment later.
static func explode_at(s: KFSession, center: Vector2, owner: KFPlayerSim, r: float, block_damage: int,
		player_damage: int, knock: float, style: String = "blast") -> void:
	s.begin_batch()
	var c0: Vector2i = KFWorldGrid.cell_at(center - Vector2(r, r))
	var c1: Vector2i = KFWorldGrid.cell_at(center + Vector2(r, r))
	for y: int in range(c0.y, c1.y + 1):
		for x: int in range(c0.x, c1.x + 1):
			var cell: Vector2i = Vector2i(x, y)
			if KFWorldGrid.cell_center(cell).distance_to(center) > r:
				continue
			var id: int = s.world.get_block(x, y)
			# Bombs are siege weapons: they wreck buildings and trees, never the
			# earth, so sieges cannot dig craters nobody can climb out of.
			if KFBlocks.is_breakable(id) and not KFBlocks.is_natural(id):
				if id == KFBlocks.KEG:
					s.light_keg(cell, owner, 0.25)
				else:
					s.damage_block(cell, _blast_damage(id, block_damage, KFWorldGrid.cell_center(cell).distance_to(center) / r, style), owner)
	s.end_batch(owner)
	for o: KFPlayerSim in s.players:
		if not o.alive:
			continue
		var d: float = o.chest().distance_to(center)
		if d > r + 6.0:
			continue
		var amount: int = maxi(2, roundi(player_damage * (1.0 - d / (r + 6.0))))
		if o == owner:
			amount = maxi(1, amount / 2)
		var dir: Vector2 = (o.chest() - center).normalized() if d > 0.5 else Vector2(0.0, -1.0)
		s.hit_player(o, amount, owner, dir, knock, false)
	for m: KFMachine in s.machines.duplicate():
		if owner != null and m.team == owner.team:
			continue
		if m.rect().grow(r * 0.7).has_point(center):
			s.damage_machine(m, block_damage, owner)
	s.events.append({"type": "explosion", "pos": center, "radius": r, "style": style})
