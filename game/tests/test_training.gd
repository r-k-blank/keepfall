extends KFTestCase
## Training: every lesson of every class can be completed, in order, and the
## course itself can be walked where it should be.

const DT: float = 1.0 / 30.0


func _match(cls: int) -> KFMatch:
	var m: KFMatch = KFMatch.new()
	m.setup({"mode": "training", "human_class": cls})
	return m


func _tick(m: KFMatch, ticks: int = 1) -> void:
	for i: int in ticks:
		m.step(DT, KFIntent.new())
		m.session.events.clear()


## Puts the world and the learner in the state the lesson asks for.
func _solve(m: KFMatch, lesson: Dictionary) -> void:
	var s: KFSession = m.session
	var me: KFPlayerSim = m.human()
	match String(lesson["goal"]):
		"reach":
			s._leave_machine(me)
			me.pos = Vector2(KFTraining.cell_x(int(lesson["x"]) + 1), _ground(s, int(lesson["x"]) + 1))
		"above":
			var x: int = int(lesson["x"]) + 1
			if lesson.has("x_max"):
				x = int(lesson["x"]) + 2
			var y: float = _top(s, x, int(lesson["y"]))
			me.pos = Vector2(KFTraining.cell_x(x), y)
			me.vel = Vector2.ZERO
		"hits":
			for o: KFPlayerSim in s.players:
				if o.team == 1:
					for k: int in int(lesson["count"]):
						o.invuln = 0.0
						s.hit_player(o, 1, me, Vector2.RIGHT, 0.0)
					break
		"blocks":
			for k: int in int(lesson["count"]):
				s.events.append({"type": "blocked", "id": me.id, "pos": me.chest()})
		"cleared", "wrecked":
			var r: Rect2i = lesson["rect"]
			for y: int in range(r.position.y, r.end.y):
				for x: int in range(r.position.x, r.end.x):
					s.remove_block(Vector2i(x, y), me)
		"blueprint":
			me.pos = Vector2(79 * KFBlocks.TILE + 2.0, _ground(s, 79))
			s.start_blueprint(me, 0, s.blueprint_origin(0, Vector2i(81, KFTraining.COURSE_GROUND - 1)))
			check(not me.blueprint_job.is_empty(), "the tower plan starts on the course")
			for i: int in 240:
				me.pos = Vector2(79 * KFBlocks.TILE + 2.0, _ground(s, 79))
				s.step(DT, [KFIntent.new()])
		"engine":
			var engine: KFMachine = s.spawn_machine(KFMachine.Kind.CATAPULT, 0, me.pos, 1)
			engine.crew = me.id
			me.machine = engine.id


func _ground(s: KFSession, x: int) -> float:
	var y: int = 1
	while y < s.world.height - 1 and not KFBlocks.is_solid(s.world.get_block(x, y + 1)):
		y += 1
	return (y + 1) * KFBlocks.TILE


## Feet height of the highest place a body can stand at column x, no lower than row `limit`.
func _top(s: KFSession, x: int, limit: int) -> float:
	for y: int in range(2, limit + 1):
		var below: int = s.world.get_block(x, y + 1)
		if s.world.get_block(x, y) == KFBlocks.AIR and (KFBlocks.is_solid(below) or below == KFBlocks.LEAVES):
			return (y + 1) * KFBlocks.TILE
	return (limit + 1) * KFBlocks.TILE


func test_every_lesson_can_be_finished() -> void:
	for cls: int in KFClasses.COUNT:
		var m: KFMatch = _match(cls)
		var mode: KFTraining = m.session.mode as KFTraining
		check(mode != null, "%s: training mode" % KFClasses.LABELS[cls])
		eq(m.session.chunks.size(), 0, "%s: the course stands on its own" % KFClasses.LABELS[cls])
		_tick(m, 5)
		eq(mode.lesson_index, 0, "%s: nothing is done by standing still" % KFClasses.LABELS[cls])
		var guard: int = 0
		while mode.phase != KFConquest.Phase.ENDED and guard < mode.lessons.size() + 2:
			var before: int = mode.lesson_index
			var lesson: Dictionary = mode.current()
			_solve(m, lesson)
			_tick(m, 3)
			check(mode.lesson_index > before or mode.phase == KFConquest.Phase.ENDED,
				"%s: lesson %s can be completed" % [KFClasses.LABELS[cls], String(lesson["id"])])
			guard += 1
		eq(mode.phase, KFConquest.Phase.ENDED, "%s: the training ends" % KFClasses.LABELS[cls])
		eq(mode.winner, 0, "%s: as a success" % KFClasses.LABELS[cls])


func test_dummies_stay_put_and_never_die() -> void:
	var m: KFMatch = _match(KFClasses.KNIGHT)
	var s: KFSession = m.session
	var dummy: KFPlayerSim = s.players[1]
	var spot: Vector2 = dummy.pos
	for i: int in 5:
		dummy.invuln = 0.0
		s.hit_player(dummy, 6, m.human(), Vector2.RIGHT, 200.0)
		_tick(m, 20)
	check(dummy.alive, "a dummy shrugs off any beating")
	check(dummy.pos.distance_to(spot) < 24.0, "and stays near its spot")


func test_the_shared_course_can_be_walked() -> void:
	for cls: int in KFClasses.COUNT:
		var m: KFMatch = _match(cls)
		var nav: KFNav = KFNav.new()
		nav.setup(m.session.world, 0, "")
		var start: Vector2i = KFNav.feet_cell(m.human())
		var goal: Vector2i = Vector2i(51, KFTraining.COURSE_GROUND - 1)
		var path: Array[Vector3i] = nav.find_path(start, goal, 20000)
		check(not path.is_empty() and Vector2i(path[-1].x, path[-1].y) == goal, "%s: jump, ladder and wall hop lead on" % KFClasses.LABELS[cls])


func test_the_archer_lesson_shoots_only_while_blocking() -> void:
	var m: KFMatch = _match(KFClasses.KNIGHT)
	var mode: KFTraining = m.session.mode as KFTraining
	_tick(m, 60)
	eq(m.session.projectiles.size(), 0, "no arrows before the blocking lesson")
	var guard: int = 0
	while String(mode.current()["id"]) != "block" and guard < 20:
		_solve(m, mode.current())
		_tick(m, 2)
		guard += 1
	eq(String(mode.current()["id"]), "block", "the blocking lesson comes after the first ones")
	m.human().pos = Vector2(KFTraining.cell_x(74), KFTraining.ground_y())
	var shots: int = 0
	for i: int in 120:
		m.session.events.clear()
		m.step(DT, KFIntent.new())
		for e: Dictionary in m.session.events:
			shots += 1 if String(e["type"]) == "projectile" else 0
	check(shots >= 2, "the dummy archer shoots during the lesson (%d arrows)" % shots)
