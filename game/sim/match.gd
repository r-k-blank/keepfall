class_name KFMatch
extends RefCounted
## A Conquest match: a session plus the bots that fill the teams. The same
## object runs the offline game, the rule tests and the simulation lab.
##
## Config keys: seed (String), team_size (int, 3), human_class (int, -1 for an
## all-bot match), difficulty (0..2), build_time, war_time (seconds).

const ROLES: Array[int] = [KFClasses.KNIGHT, KFClasses.ARCHER, KFClasses.BUILDER, KFClasses.KNIGHT]

var session: KFSession
var bots: Dictionary = {}          ## player id -> KFBot
var human_id: int = -1
var config: Dictionary = {}
## Optional source of intents for remote players (LAN host): func(id) -> KFIntent or null.
var external_intents: Callable = Callable()
## Profiling counters (microseconds) read by the --bench mode.
var bot_usec: int = 0
var sim_usec: int = 0


func setup(cfg: Dictionary) -> void:
	config = cfg
	session = KFSession.new()
	var duel: bool = String(cfg.get("mode", "conquest")) == "duel"
	if String(cfg.get("mode", "")) == "training":
		_setup_training(int(cfg.get("human_class", KFClasses.KNIGHT)))
		return
	if duel:
		session.setup_duel(String(cfg.get("seed", "DUEL")), {})
	elif String(cfg.get("mode", "conquest")) == "siege":
		var siege_settings: Dictionary = {}
		if cfg.has("build_time"):
			siege_settings["build_time"] = float(cfg["build_time"])
		if cfg.has("war_time"):
			siege_settings["war_time"] = float(cfg["war_time"])
		session.setup_siege(String(cfg.get("seed", "SIEGE")), siege_settings)
	else:
		session.setup_conquest(String(cfg.get("seed", "KEEPFALL")), {
			"build_time": float(cfg.get("build_time", KFConquest.BUILD_TIME)),
			"war_time": float(cfg.get("war_time", KFConquest.WAR_TIME)),
		})
	var team_size: int = 1 if duel else clampi(int(cfg.get("team_size", 3)), 1, ROLES.size())
	var human_class: int = int(cfg.get("human_class", -1))
	var difficulty: int = int(cfg.get("difficulty", 1))
	var name_i: int = KFWorldGen.stable_hash(session.seed_text) % KFBot.NAMES.size()
	for team: int in 2:
		var classes: Array[int] = []
		for i: int in team_size:
			classes.append(ROLES[i])
		if duel:
			classes = [KFClasses.KNIGHT]
		if team == 0 and human_class >= 0:
			if duel:
				human_class = KFClasses.KNIGHT
			var at: int = classes.find(human_class)
			classes.remove_at(at if at >= 0 else classes.size() - 1)
			var human: KFPlayerSim = session.add_player(0, human_class, "YOU", false)
			human_id = human.id
		var archers: int = 0
		for cls: int in classes:
			var bot_player: KFPlayerSim = session.add_player(team, cls, KFBot.NAMES[name_i % KFBot.NAMES.size()], true)
			name_i += 1
			var bot: KFBot = KFBot.new()
			var role: int = KFBot.Role.ATTACK
			if cls == KFClasses.ARCHER:
				role = KFBot.Role.DEFEND if archers % 2 == 0 else KFBot.Role.ATTACK
				archers += 1
			bots[bot_player.id] = bot
			bot.setup(session, bot_player, difficulty, role)
	session.spawn_all()


## The learner and the training dummies; nobody thinks for the dummies.
func _setup_training(cls: int) -> void:
	session.setup_training(maxi(0, cls))
	var me: KFPlayerSim = session.add_player(0, maxi(0, cls), "YOU", false)
	human_id = me.id
	session.add_player(1, KFClasses.KNIGHT, "DUMMY", true)
	session.add_player(1, KFClasses.ARCHER if cls == KFClasses.KNIGHT else KFClasses.KNIGHT, "DUMMY", true)
	session.spawn_all()


func human() -> KFPlayerSim:
	return session.player_by_id(human_id)


func step(dt: float, human_intent: KFIntent = null) -> void:
	var intents: Array[KFIntent] = []
	var t0: int = Time.get_ticks_usec()
	session.nav_tokens = 1
	for p: KFPlayerSim in session.players:
		if bots.has(p.id):
			var bot: KFBot = bots[p.id]
			intents.append(bot.think(dt))
		elif p.id == human_id and human_intent != null:
			intents.append(human_intent)
		else:
			var remote: KFIntent = external_intents.call(p.id) if external_intents.is_valid() else null
			intents.append(remote if remote != null else KFIntent.new())
	var t1: int = Time.get_ticks_usec()
	session.step(dt, intents)
	bot_usec += t1 - t0
	sim_usec += Time.get_ticks_usec() - t1


func finished() -> bool:
	return session.mode.phase == KFConquest.Phase.ENDED
