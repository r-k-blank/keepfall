extends KFTestCase


func test_playtest_numbers_are_kept() -> void:
	var p: KFProfile = KFProfile.new()
	p.note_result("conquest", 412.0, 31.27, 22.04)
	p.note_again()
	p.note_result("siege", 300.0, 40.0, 30.0)
	var copy: KFProfile = KFProfile.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	eq(int(copy.test["results"]), 2, "results seen are counted")
	eq(int(copy.test["again"]), 1, "and how often PLAY AGAIN followed")
	eq(String(copy.test["last"]["mode"]), "siege", "the last match is remembered")
	eq(float(copy.test["last"]["avg_fps"]), 40.0, "with its average frame rate")
	var old: KFProfile = KFProfile.new()
	old.from_dict({"xp": 10})
	eq(old.test.size(), 0, "profiles from before the report still load")
## Offline progression: levels, titles, mastery, daily quests and saving.


func test_levels_grow_with_xp() -> void:
	var p: KFProfile = KFProfile.new()
	eq(p.level(), 1, "new players start at level 1")
	p.xp = 100
	eq(p.level(), 2, "100 XP reaches level 2")
	p.xp = 100 + 150
	eq(p.level(), 3, "each level asks 50 XP more")
	eq(p.level_progress(), Vector2i(0, 200), "progress restarts inside the level")
	p.xp = 0
	eq(p.title(), "RECRUIT", "first title")
	p.xp = 5000
	check(p.title() != "RECRUIT", "titles unlock with levels")


func test_daily_quests_are_stable_per_day_and_distinct() -> void:
	var a: KFProfile = KFProfile.new()
	var b: KFProfile = KFProfile.new()
	a.refresh_quests("2026-11-20")
	b.refresh_quests("2026-11-20")
	eq(a.quests.size(), 3, "three quests a day")
	eq(a.quests, b.quests, "everyone gets the same quests on the same day")
	var ids: Dictionary = {}
	for q: Dictionary in a.quests:
		ids[q["id"]] = true
		check(KFProfile.quest_text(q) != "", "every quest has a text")
	eq(ids.size(), 3, "no duplicates")
	var kept: Array[Dictionary] = a.quests.duplicate(true)
	a.refresh_quests("2026-11-20")
	eq(a.quests, kept, "refreshing on the same day keeps progress")
	a.refresh_quests("2026-11-21")
	check(a.quest_day == "2026-11-21", "a new day rolls new quests")


func test_match_rewards_and_quest_completion() -> void:
	var p: KFProfile = KFProfile.new()
	p.quest_day = "TEST"
	p.quests = [
		{"id": "kills", "goal": 5, "progress": 0, "done": false},
		{"id": "win", "goal": 1, "progress": 0, "done": false},
		{"id": "blocks", "goal": 40, "progress": 0, "done": false},
	]
	var r: Dictionary = p.record_match({"won": true, "cls": KFClasses.KNIGHT, "kills": 6, "deaths": 2, "captures": 1, "blocks": 0})
	eq(r["quests"].size(), 2, "kills and win quests complete")
	eq(int(r["gained"]), 50 + 100 + 60 + 40 + 2 * KFProfile.QUEST_XP, "XP breakdown adds up")
	eq(p.xp, int(r["gained"]), "XP is banked")
	eq(p.class_xp[KFClasses.KNIGHT], p.xp, "class mastery XP")
	check(bool(r["level_up"]), "that was a level up")
	eq(p.matches, 1, "match counted")
	eq(p.wins, 1, "win counted")
	var again: Dictionary = p.record_match({"won": false, "cls": KFClasses.ARCHER, "kills": 9})
	eq(again["quests"].size(), 0, "finished quests do not pay twice")


func test_profiles_survive_saving() -> void:
	var path: String = "user://test_profile.json"
	var p: KFProfile = KFProfile.new()
	p.xp = 777
	p.kills = 12
	p.class_xp[KFClasses.BUILDER] = 600
	p.refresh_quests("2026-11-20")
	p.tips_seen["charge"] = true
	check(p.save(path), "saved")
	var q: KFProfile = KFProfile.load_or_new(path)
	eq(q.xp, 777, "xp")
	eq(q.kills, 12, "kills")
	eq(q.mastery(KFClasses.BUILDER), 1, "mastery")
	eq(q.quests.size(), 3, "quests")
	check(q.tips_seen.has("charge"), "tips seen")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	eq(KFProfile.load_or_new("user://missing_profile.json").xp, 0, "a missing file gives a fresh profile")
