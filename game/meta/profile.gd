class_name KFProfile
extends RefCounted
## The player's offline progress: XP and level, titles unlocked by level,
## per-class mastery, lifetime stats and three daily quests (picked from the
## date, so they need no server). Saved as JSON in user://. Progress never
## buys power: rewards are titles and bragging rights.

const SAVE_PATH: String = "user://profile.json"
const QUEST_XP: int = 150
const TITLES: Array = [
	[1, "RECRUIT"], [3, "SQUIRE"], [5, "MAN-AT-ARMS"], [8, "WALL WARDEN"], [12, "SIEGEBREAKER"],
	[16, "KEEP LORD"], [20, "CROWNSWORN"], [30, "LEGEND OF THE KEEP"],
]
## Quest kinds: [id, text with %d, goal range low, high].
const QUEST_KINDS: Array = [
	["win", "WIN %d MATCH", 1, 1],
	["kills", "DEFEAT %d ENEMIES", 6, 12],
	["capture", "CAPTURE %d FLAG", 1, 1],
	["take", "GRAB THEIR FLAG %d TIMES", 2, 3],
	["blocks", "PLACE %d BLOCKS", 30, 60],
	["play_knight", "PLAY %d GAMES AS KNIGHT", 2, 2],
	["play_archer", "PLAY %d GAMES AS ARCHER", 2, 2],
	["play_builder", "PLAY %d GAMES AS BUILDER", 2, 2],
]

var xp: int = 0
var matches: int = 0
var wins: int = 0
var kills: int = 0
var deaths: int = 0
var captures: int = 0
var blocks: int = 0
var class_xp: Array[int] = [0, 0, 0]
var quest_day: String = ""
var quests: Array[Dictionary] = []
var tips_seen: Dictionary = {}
## Numbers for playtests (see the TEST REPORT screen): results seen, how
## often PLAY AGAIN followed, and the frame rate of the last match.
var test: Dictionary = {}


static func xp_for_level(level_index: int) -> int:
	return 100 + 50 * (level_index - 1)


func level() -> int:
	var lvl: int = 1
	var left: int = xp
	while left >= xp_for_level(lvl):
		left -= xp_for_level(lvl)
		lvl += 1
	return lvl


## XP earned inside the current level and the size of that level.
func level_progress() -> Vector2i:
	var lvl: int = 1
	var left: int = xp
	while left >= xp_for_level(lvl):
		left -= xp_for_level(lvl)
		lvl += 1
	return Vector2i(left, xp_for_level(lvl))


func title() -> String:
	var best: String = TITLES[0][1]
	for entry: Array in TITLES:
		if level() >= int(entry[0]):
			best = entry[1]
	return best


## Mastery stars per class: one per 500 class XP, up to five.
func mastery(cls: int) -> int:
	return mini(5, class_xp[cls] / 500)


## Rolls the day's three quests when the date changed.
func refresh_quests(day: String) -> void:
	if day == quest_day and quests.size() == 3:
		return
	quest_day = day
	quests.clear()
	var rng: KFWorldGen.Rng = KFWorldGen.Rng.new(KFWorldGen.stable_hash("QUESTS:" + day))
	var pool: Array = QUEST_KINDS.duplicate()
	for i: int in 3:
		var kind: Array = pool.pop_at(rng.range_i(0, pool.size() - 1))
		quests.append({"id": kind[0], "goal": rng.range_i(int(kind[2]), int(kind[3])), "progress": 0, "done": false})


static func quest_text(q: Dictionary) -> String:
	for kind: Array in QUEST_KINDS:
		if kind[0] == q["id"]:
			return String(kind[1]) % int(q["goal"])
	return ""


## Applies one finished match. `result`: won (bool), draw (bool), cls, kills,
## deaths, captures, takes, blocks, mvp (bool). Returns the reward breakdown
## ([label, xp] pairs) and the quests completed by this match.
func record_match(result: Dictionary) -> Dictionary:
	var lines: Array = []
	var won: bool = bool(result.get("won", false))
	lines.append(["MATCH PLAYED", 50])
	if won:
		lines.append(["VICTORY", 100])
	elif bool(result.get("draw", false)):
		lines.append(["DRAW", 40])
	var k: int = int(result.get("kills", 0))
	if k > 0:
		lines.append(["%d DEFEATED" % k, k * 10])
	var caps: int = int(result.get("captures", 0))
	if caps > 0:
		lines.append(["%d CAPTURES" % caps, caps * 40])
	var placed: int = int(result.get("blocks", 0))
	if placed >= 10:
		lines.append(["%d BLOCKS BUILT" % placed, mini(60, placed / 2)])
	if bool(result.get("mvp", false)):
		lines.append(["MVP", 25])
	var completed: Array = []
	for q: Dictionary in quests:
		if bool(q["done"]):
			continue
		q["progress"] = int(q["progress"]) + _quest_gain(String(q["id"]), result)
		if int(q["progress"]) >= int(q["goal"]):
			q["progress"] = int(q["goal"])
			q["done"] = true
			completed.append(quest_text(q))
			lines.append(["QUEST: " + quest_text(q), QUEST_XP])
	var gained: int = 0
	for line: Array in lines:
		gained += int(line[1])
	var before_level: int = level()
	xp += gained
	var cls: int = int(result.get("cls", 0))
	class_xp[cls] += gained
	matches += 1
	wins += 1 if won else 0
	kills += k
	deaths += int(result.get("deaths", 0))
	captures += caps
	blocks += placed
	return {"lines": lines, "gained": gained, "level_up": level() > before_level, "quests": completed}


func _quest_gain(id: String, result: Dictionary) -> int:
	match id:
		"win":
			return 1 if bool(result.get("won", false)) else 0
		"kills":
			return int(result.get("kills", 0))
		"capture":
			return int(result.get("captures", 0))
		"take":
			return int(result.get("takes", 0))
		"blocks":
			return int(result.get("blocks", 0))
		"play_knight":
			return 1 if int(result.get("cls", -1)) == KFClasses.KNIGHT else 0
		"play_archer":
			return 1 if int(result.get("cls", -1)) == KFClasses.ARCHER else 0
		"play_builder":
			return 1 if int(result.get("cls", -1)) == KFClasses.BUILDER else 0
	return 0


func to_dict() -> Dictionary:
	return {"xp": xp, "matches": matches, "wins": wins, "kills": kills, "deaths": deaths, "captures": captures,
		"blocks": blocks, "class_xp": class_xp, "quest_day": quest_day, "quests": quests, "tips_seen": tips_seen, "test": test}


func from_dict(d: Dictionary) -> void:
	xp = int(d.get("xp", 0))
	matches = int(d.get("matches", 0))
	wins = int(d.get("wins", 0))
	kills = int(d.get("kills", 0))
	deaths = int(d.get("deaths", 0))
	captures = int(d.get("captures", 0))
	blocks = int(d.get("blocks", 0))
	var cx: Array = d.get("class_xp", [0, 0, 0])
	for i: int in mini(3, cx.size()):
		class_xp[i] = int(cx[i])
	quest_day = String(d.get("quest_day", ""))
	quests.clear()
	for q: Variant in d.get("quests", []):
		if q is Dictionary:
			quests.append(q)
	tips_seen = d.get("tips_seen", {})
	var t: Variant = d.get("test", {})
	test = t if t is Dictionary else {}


func save(path: String = SAVE_PATH) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict()))
	return true


static func load_or_new(path: String = SAVE_PATH) -> KFProfile:
	var p: KFProfile = KFProfile.new()
	if FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			p.from_dict(data)
	return p


## A match ended and its results were shown, with its frame rate figures.
func note_result(mode_name: String, seconds: float, avg_fps: float, low_fps: float) -> void:
	test["results"] = int(test.get("results", 0)) + 1
	test["last"] = {"mode": mode_name, "seconds": int(seconds), "avg_fps": snappedf(avg_fps, 0.1), "low_fps": snappedf(low_fps, 0.1)}


## The player pressed PLAY AGAIN on a results screen.
func note_again() -> void:
	test["again"] = int(test.get("again", 0)) + 1


static func today() -> String:
	var d: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]
