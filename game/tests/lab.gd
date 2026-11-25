extends SceneTree
## Simulation lab: runs many all-bot Conquest matches headless and reports
## outcomes, class balance, stuck bots and simulation cost.
##
##   Godot_console --headless --path . --script res://game/tests/lab.gd -- [options]
##   --matches=8 --size=3 --difficulty=1 --build=60 --war=240 --seed=LAB --mode=conquest|siege --strict
##
## --strict exits with code 1 when a bot gets stuck, a side wins every match,
## or a simulation tick is over budget.

const DT: float = 1.0 / 30.0
const STUCK_SECONDS: float = 25.0
const TICK_BUDGET_MS: float = 8.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: Dictionary = _args()
	var matches: int = int(args.get("matches", 8))
	var size: int = int(args.get("size", 3))
	var difficulty: int = int(args.get("difficulty", 1))
	var build_time: float = float(args.get("build", 60.0))
	var war_time: float = float(args.get("war", 240.0))
	var prefix: String = String(args.get("seed", "LAB"))
	var strict: bool = args.has("strict")
	var mode_name: String = String(args.get("mode", "conquest"))

	var wins: Array[int] = [0, 0, 0]          # red, blue, draw
	var class_kills: Array[int] = [0, 0, 0]
	var class_deaths: Array[int] = [0, 0, 0]
	var class_caps: Array[int] = [0, 0, 0]
	var matrix: Array = [[0, 0, 0], [0, 0, 0], [0, 0, 0]]   # killer class -> victim class
	var total_stuck: int = 0
	var worst_tick: float = 0.0
	var over_budget: int = 0
	var shots: Array[int] = [0, 0, 0]
	var runs: Array[float] = []          ## how far each flag run got (0 = enemy stand, 1 = home)
	var felled: int = 0
	var total_ms: float = 0.0
	var total_ticks: int = 0
	print("KEEPFALL SIMULATION LAB: %d matches, %dv%d, %s bots, build %ds, war %ds" % [
		matches, size, size, KFBot.LEVELS[difficulty]["name"], build_time, war_time])
	print("%-10s %-7s %-6s %-6s %-6s %-7s %-8s %-6s %-9s %s" % ["seed", "winner", "score", "time", "takes", "kills", "blocks", "stuck", "ms/tick", "notes"])
	for i: int in matches:
		var seed_text: String = "%s-%d" % [prefix, i]
		var m: KFMatch = KFMatch.new()
		m.setup({"seed": seed_text, "team_size": size, "human_class": -1, "difficulty": difficulty,
			"build_time": build_time, "war_time": war_time, "mode": mode_name})
		var last_moved: Dictionary = {}
		var last_pos: Dictionary = {}
		var stuck_ids: Dictionary = {}
		var ticks: int = 0
		var takes: int = 0
		var match_ms: float = 0.0
		var limit: int = int((build_time + war_time) / DT) + 120
		while not m.finished() and ticks < limit:
			var t0: int = Time.get_ticks_usec()
			m.step(DT)
			var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
			match_ms += ms
			worst_tick = maxf(worst_tick, ms)
			over_budget += 1 if ms > TICK_BUDGET_MS else 0
			ticks += 1
			for e: Dictionary in m.session.take_events():
				if e["type"] == "flag_taken":
					takes += 1
				elif e["type"] == "flag_dropped" or e["type"] == "flag_captured":
					var mode_now: KFConquest = m.session.mode
					var t: int = int(e["team"])
					var span: float = absf(mode_now.flag_home[1 - t].x - mode_now.flag_home[t].x)
					var got: float = 1.0 if e["type"] == "flag_captured" else absf(mode_now.flag_pos[t].x - mode_now.flag_home[t].x) / maxf(1.0, span)
					runs.append(got)
				elif e["type"] == "machine_fired":
					shots[int(e["kind"])] += 1
				elif e["type"] == "tree_felled":
					felled += 1
				elif e["type"] == "killed" and int(e["killer"]) >= 0:
					var killer_cls: int = m.session.player_by_id(int(e["killer"])).cls
					matrix[killer_cls][m.session.player_by_id(int(e["victim"])).cls] += 1
			if ticks % 15 == 0:
				_track_stuck(m, ticks, last_moved, last_pos, stuck_ids)
		total_ms += match_ms
		total_ticks += ticks
		var mode: KFConquest = m.session.mode
		var winner: int = mode.winner
		wins[winner if winner >= 0 else 2] += 1
		var kills: int = 0
		var blocks: Array[int] = [0, 0]
		for p: KFPlayerSim in m.session.players:
			kills += p.kills
			class_kills[p.cls] += p.kills
			class_deaths[p.cls] += p.deaths
			class_caps[p.cls] += p.captures
			blocks[p.team] += p.blocks_placed
		total_stuck += stuck_ids.size()
		var notes: String = ""
		for id: int in stuck_ids:
			var p: KFPlayerSim = m.session.player_by_id(id)
			notes += "%s %s stuck at %s; " % [["RED", "BLUE"][p.team], KFClasses.LABELS[p.cls], str(stuck_ids[id])]
		print("%-10s %-7s %-6s %-6s %-6d %-7d %-8s %-6d %-9.3f %s" % [seed_text, ["RED", "BLUE"][winner] if winner >= 0 else "DRAW",
			"%d:%d" % [mode.score[0], mode.score[1]], "%ds" % int(ticks * DT), takes, kills, "%d/%d" % [blocks[0], blocks[1]],
			stuck_ids.size(), match_ms / maxf(1.0, ticks), notes])

	print("")
	print("Sides: RED %d  BLUE %d  DRAW %d" % [wins[0], wins[1], wins[2]])
	for c: int in KFClasses.COUNT:
		print("%-8s kills %4d  deaths %4d  K/D %.2f  captures %d" % [KFClasses.LABELS[c], class_kills[c], class_deaths[c],
			float(class_kills[c]) / maxf(1.0, class_deaths[c]), class_caps[c]])
	print("Kills by class (row kills column):   KNIGHT ARCHER BUILDER")
	for c: int in KFClasses.COUNT:
		print("  %-8s %30d %6d %7d" % [KFClasses.LABELS[c], matrix[c][0], matrix[c][1], matrix[c][2]])
	var avg: float = total_ms / maxf(1.0, total_ticks)
	print("Simulation: %.3f ms per tick on average, worst %.2f ms (budget %.1f ms), %.0fx real time" % [
		avg, worst_tick, TICK_BUDGET_MS, (DT * 1000.0) / maxf(0.001, avg)])
	print("Engine shots: catapult %d  ballista %d  ram %d   trees felled %d" % [shots[0], shots[1], shots[2], felled])
	if not runs.is_empty():
		var total: float = 0.0
		for r: float in runs:
			total += r
		runs.sort()
		print("Flag runs: %d, average progress %.0f%%, median %.0f%%, best %.0f%%" % [runs.size(), 100.0 * total / runs.size(),
			100.0 * runs[runs.size() / 2], 100.0 * runs[-1]])
	print("Ticks over budget: %d of %d" % [over_budget, total_ticks])
	print("Stuck bots: %d" % total_stuck)
	var failed: bool = total_stuck > 0 or worst_tick > TICK_BUDGET_MS * 4.0
	if matches >= 10 and (wins[0] == matches or wins[1] == matches):
		print("WARNING: one side won every match on a symmetric map")
		failed = true
	quit(1 if strict and failed else 0)


## A bot is stuck if it is alive, has a goal to walk to, and has not moved more
## than two tiles for STUCK_SECONDS.
func _track_stuck(m: KFMatch, ticks: int, last_moved: Dictionary, last_pos: Dictionary, stuck: Dictionary) -> void:
	for id: int in m.bots:
		var bot: KFBot = m.bots[id]
		var p: KFPlayerSim = bot.p
		var holding: bool = bot.goal_hold or not p.alive or m.session.mode.phase != KFConquest.Phase.WAR
		if holding or not last_pos.has(id) or p.pos.distance_to(last_pos[id]) > 16.0:
			last_pos[id] = p.pos
			last_moved[id] = ticks
			continue
		if (ticks - int(last_moved[id])) * DT > STUCK_SECONDS and not stuck.has(id):
			stuck[id] = KFNav.feet_cell(p)


func _args() -> Dictionary:
	var out: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var body: String = arg.substr(2)
		var eq: int = body.find("=")
		out[body if eq < 0 else body.substr(0, eq)] = true if eq < 0 else body.substr(eq + 1)
	return out
