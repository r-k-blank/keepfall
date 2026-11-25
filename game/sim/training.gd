class_name KFTraining
extends KFConquest
## Guided training for one class on a hand-made course: a list of lessons,
## each checked against the simulation (reach a spot, hit a dummy, break a
## wall, block arrows...). Presentation shows the text for each lesson id.
## Dummies are team 1 players that never move and heal right away; one of them
## shoots arrows during the blocking lesson. The player heals too and comes
## back at the current lesson.

const COURSE_GROUND: int = 26
const DUMMY_HEALTH: int = 60
const SHOT_INTERVAL: float = 1.5

var cls: int = KFClasses.KNIGHT
var lessons: Array[Dictionary] = []
var lesson_index: int = 0
## Progress inside the current lesson (hits, blocks, ...).
var progress: int = 0
var elapsed: float = 0.0
var _shot_timer: float = 1.0
var _heal_timer: float = 0.0
var _start_placed: int = 0
var _blueprint_started: bool = false


func setup(owner: KFSession, meta: Dictionary, settings: Dictionary) -> void:
	var s: Dictionary = settings.duplicate()
	s["build_time"] = 0.0
	s["war_time"] = 99999.0
	super.setup(owner, meta, s)
	has_flags = false
	cls = int(settings.get("class", KFClasses.KNIGHT))
	lessons = lessons_for(cls)


static func cell_x(x: int) -> float:
	return x * KFBlocks.TILE + KFBlocks.TILE * 0.5


static func ground_y() -> float:
	return COURSE_GROUND * KFBlocks.TILE


## Lessons: id (text key), goal, target point for the marker, parameters.
static func lessons_for(for_class: int) -> Array[Dictionary]:
	var t: float = KFBlocks.TILE
	var g: float = ground_y()
	var out: Array[Dictionary] = [
		{"id": "move", "goal": "reach", "x": 14, "at": Vector2(cell_x(14), g)},
		{"id": "jump", "goal": "reach", "x": 22, "at": Vector2(cell_x(22), g)},
		{"id": "ladder", "goal": "above", "x": 34, "y": COURSE_GROUND - 7, "at": Vector2(cell_x(35), g - 7 * t)},
		{"id": "walljump", "goal": "reach", "x": 49, "at": Vector2(cell_x(50), g)},
	]
	match for_class:
		KFClasses.KNIGHT:
			out += [
				{"id": "slash", "goal": "hits", "count": 3, "dummy": 0, "at": Vector2(cell_x(57), g - 12)},
				{"id": "charge", "goal": "cleared", "rect": Rect2i(64, COURSE_GROUND - 3, 1, 3), "at": Vector2(cell_x(64), g - 12)},
				{"id": "block", "goal": "blocks", "count": 3, "at": Vector2(cell_x(80), g - 5 * t - 12)},
				{"id": "bomb", "goal": "cleared", "rect": Rect2i(92, COURSE_GROUND - 3, 1, 3), "at": Vector2(cell_x(92), g - 12)},
			]
		KFClasses.ARCHER:
			out += [
				{"id": "shoot", "goal": "hits", "count": 2, "dummy": 0, "at": Vector2(cell_x(68), g - 12)},
				{"id": "tree", "goal": "above", "x": 72, "y": COURSE_GROUND - 9, "x_max": 78, "at": Vector2(cell_x(75), g - 10 * t)},
				{"id": "rope", "goal": "above", "x": 89, "y": COURSE_GROUND - 9, "at": Vector2(cell_x(91), g - 9 * t)},
				{"id": "dagger", "goal": "hits", "count": 1, "dummy": 1, "at": Vector2(cell_x(96), g - 9 * t - 12)},
			]
		KFClasses.BUILDER:
			out += [
				{"id": "dig", "goal": "reach", "x": 63, "at": Vector2(cell_x(62), g)},
				{"id": "bridge", "goal": "reach", "x": 73, "at": Vector2(cell_x(73), g)},
				{"id": "tower", "goal": "blueprint", "at": Vector2(cell_x(80), g - 4 * t)},
				{"id": "engine", "goal": "engine", "at": Vector2(cell_x(92), g - 8)},
				{"id": "fire", "goal": "wrecked", "rect": Rect2i(112, COURSE_GROUND - 5, 2, 5), "count": 3, "at": Vector2(cell_x(112), g - 3 * t)},
			]
	out.append({"id": "finish", "goal": "reach", "x": 120 if for_class == KFClasses.BUILDER else 100,
		"at": Vector2(cell_x(120 if for_class == KFClasses.BUILDER else 100), g)})
	return out


func current() -> Dictionary:
	return lessons[mini(lesson_index, lessons.size() - 1)]


func learner() -> KFPlayerSim:
	for p: KFPlayerSim in session.players:
		if p.team == 0:
			return p
	return null


## Training dummies stand where their lesson needs them.
func dummy_spot(p: KFPlayerSim) -> Vector2:
	var dummies: Array[KFPlayerSim] = []
	for o: KFPlayerSim in session.players:
		if o.team == 1:
			dummies.append(o)
	var index: int = dummies.find(p)
	var g: float = ground_y()
	match cls:
		KFClasses.KNIGHT:
			return [Vector2(cell_x(57), g), Vector2(cell_x(80), g - 5 * KFBlocks.TILE)][clampi(index, 0, 1)]
		KFClasses.ARCHER:
			return [Vector2(cell_x(68), g), Vector2(cell_x(96), g - 9 * KFBlocks.TILE)][clampi(index, 0, 1)]
	return [Vector2(cell_x(118), g), Vector2(cell_x(119), g)][clampi(index, 0, 1)]


func spawn_point(team: int) -> Vector2:
	if team == 1:
		return Vector2(cell_x(118), ground_y())
	return checkpoint()


## Where the player comes back: the start of the lesson in progress.
func checkpoint() -> Vector2:
	var x: int = 5
	for i: int in mini(lesson_index, lessons.size()):
		var lesson: Dictionary = lessons[i]
		if String(lesson["goal"]) in ["reach", "above"]:
			x = int(lesson["x"]) + 1
	var cell: Vector2i = Vector2i(x, COURSE_GROUND - 1)
	while cell.y > 1 and KFBlocks.is_solid(session.world.get_block(cell.x, cell.y)):
		cell.y -= 1
	while cell.y < session.world.height - 2 and not KFBlocks.is_solid(session.world.get_block(cell.x, cell.y + 1)):
		cell.y += 1
	return Vector2(cell_x(cell.x), (cell.y + 1) * KFBlocks.TILE)


func respawn_time() -> float:
	return 1.0


func in_base(_p: KFPlayerSim) -> bool:
	return false


func can_build(cell: Vector2i, team: int) -> bool:
	return team == 0 and cell.x > 50


func constrain(_p: KFPlayerSim) -> void:
	pass


func blocks_projectile(_pos: Vector2) -> bool:
	return false


func step(dt: float) -> void:
	if phase == Phase.ENDED:
		return
	elapsed += dt
	var me: KFPlayerSim = learner()
	_care_for_dummies(me, dt)
	if me == null or not me.alive:
		return
	_heal_timer += dt
	if me.health < me.max_health and _heal_timer > 2.5:
		me.health = me.max_health
		_heal_timer = 0.0
	if _done(current(), me):
		_advance(me)


func _care_for_dummies(me: KFPlayerSim, dt: float) -> void:
	for o: KFPlayerSim in session.players:
		if o.team != 1:
			continue
		if o.max_health != DUMMY_HEALTH:
			o.max_health = DUMMY_HEALTH
			o.health = DUMMY_HEALTH
		if o.alive and o.health < DUMMY_HEALTH - 10:
			o.health = DUMMY_HEALTH
		# knocked aside, a dummy shuffles back to its post
		var post: Vector2 = dummy_spot(o)
		if o.grounded and o.stun <= 0.0 and absf(o.pos.x - post.x) > 1.0:
			o.pos.x = move_toward(o.pos.x, post.x, 24.0 * dt)
		o.vel.x = 0.0
	if String(current()["id"]) != "block" or me == null or not me.alive:
		return
	_shot_timer -= dt
	var archer: KFPlayerSim = session.players[session.players.size() - 1]
	if _shot_timer > 0.0 or archer.team != 1:
		return
	_shot_timer = SHOT_INTERVAL
	var from: Vector2 = archer.chest()
	var dir: Vector2 = KFCombat.ballistic_dir(from, me.chest(), 220.0, KFProjectile.ARROW_GRAVITY)
	archer.facing = 1 if dir.x > 0.0 else -1
	session.spawn_projectile(KFProjectile.Kind.ARROW, archer, from + dir * 4.0, dir * 220.0, 1)


func _done(lesson: Dictionary, me: KFPlayerSim) -> bool:
	var feet: Vector2i = KFNav.feet_cell(me)
	match String(lesson["goal"]):
		"reach":
			return feet.x >= int(lesson["x"])
		"above":
			return feet.x >= int(lesson["x"]) and feet.x <= int(lesson.get("x_max", 9999)) and feet.y <= int(lesson["y"]) and me.grounded
		"hits":
			for e: Dictionary in session.events:
				if String(e["type"]) == "hurt" and int(e.get("attacker", -1)) == me.id:
					var target: KFPlayerSim = session.player_by_id(int(e["id"]))
					if target != null and target.team == 1:
						progress += 1
			return progress >= int(lesson["count"])
		"blocks":
			for e: Dictionary in session.events:
				if String(e["type"]) == "blocked" and int(e["id"]) == me.id:
					progress += 1
			return progress >= int(lesson["count"])
		"cleared":
			var r: Rect2i = lesson["rect"]
			if lesson.has("count"):
				return _count_gone(r) >= int(lesson["count"])
			return _count_gone(r) >= r.size.x * r.size.y
		"wrecked":
			progress = _count_gone(lesson["rect"])
			return progress >= int(lesson["count"])
		"blueprint":
			if not me.blueprint_job.is_empty():
				_blueprint_started = true
			return _blueprint_started and me.blueprint_job.is_empty()
		"engine":
			for m: KFMachine in session.machines:
				if m.team == 0 and m.crew == me.id:
					return true
	return false


func _count_gone(r: Rect2i) -> int:
	var gone: int = 0
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			gone += 1 if session.world.get_block(x, y) == KFBlocks.AIR else 0
	return gone


func _advance(me: KFPlayerSim) -> void:
	lesson_index += 1
	progress = 0
	_shot_timer = 1.0
	_start_placed = me.blocks_placed
	_blueprint_started = false
	if me.cls == KFClasses.KNIGHT:
		me.bombs = maxi(me.bombs, 1)
	if lesson_index >= lessons.size():
		session.events.append({"type": "lesson", "index": lesson_index, "id": "done"})
		_end(0)
		return
	session.events.append({"type": "lesson", "index": lesson_index, "id": String(current()["id"])})
