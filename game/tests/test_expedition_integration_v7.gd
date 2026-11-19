extends SceneTree
## Real controller progression and atomic saves, using dedicated fixtures only.

const MainScene = preload("res://game/main.tscn")
const SAVE_PATH: String = "user://expedition-v7-integration-test.json"
const BAD_PATH: String = "user://expedition-v7-integration-invalid.json"
var game: Node2D
var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_clean_fixtures()
	game = MainScene.instantiate()
	game.save_path = SAVE_PATH
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.start_world("EXPEDITION-INTEGRATION-V7")
	var objectives: Array = game._expedition_objectives()
	_check(objectives.size() == 2, "New worlds expose two playable expedition objectives")
	if objectives.size() == 2:
		_test_progression(objectives)
		_test_persistence(objectives)
		_test_legacy()
		_test_reset()
	_clean_fixtures()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS expedition integration v7: %d checks; visits, HUD, atomic persistence and legacy saves" % checks)
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("FAIL expedition integration v7: %d failures / %d checks" % [failures.size(), checks])
		quit(1)


func _test_progression(objectives: Array) -> void:
	_check(game.explored_objectives.is_empty(), "A new world starts with no explored optional objectives")
	_check(game._objective().contains("EXP 0/2") and game._objective().contains("Poarta Morii"), "HUD shows expedition count while preserving the main hydraulic objective")
	game.player = Vector2(objectives[0]["position"]) + Vector2(29, 0)
	game._update_quest(0.0)
	_check(game.explored_objectives.is_empty(), "An objective is not discovered outside its 28px visit radius")
	game.player = objectives[0]["position"]
	game._update_quest(0.0)
	_check(game.explored_objectives == [str(objectives[0]["id"])], "Visiting a real objective records its stable ID")
	game._update_quest(0.0)
	_check(game.explored_objectives.size() == 1, "Repeated visits are idempotent")
	_check(not bool(game.quest["complete"]), "An optional objective cannot complete the main outpost mission")
	game._update_hud()
	_check(str(game.hud._status["objective"]).contains("EXP 1/2"), "The actual HUD receives updated expedition progress")
	_check(game._expedition_hint().contains(str(objectives[1]["title"])), "The optional hint directs the player to the remaining objective")
	game.quest["complete"] = true
	_check(game._objective().contains("RECUPERAT"), "The completed main quest retains its completion message")
	game.player = objectives[1]["position"]
	game._update_quest(0.0)
	_check(game.explored_objectives.size() == 2, "Exploration remains playable after the outpost is captured")
	_check(game._objective().contains("EXP 2/2") and game._expedition_hint().contains("ÎNCHEIATĂ"), "Finishing both objectives produces a visible expedition completion state")


func _test_persistence(objectives: Array) -> void:
	game.explored_objectives.assign([str(objectives[0]["id"])])
	_check(game.save_game(), "Progress saves through the real atomic controller save path")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	_check(saved["explored_objectives"] == game.explored_objectives, "The save records stable objective IDs")
	game.explored_objectives.clear()
	_check(game.load_game(), "A real saved expedition reloads successfully")
	_check(game.explored_objectives == [str(objectives[0]["id"])], "Reload restores explored objectives")
	var before: String = _snapshot()
	for malformed: Variant in [null, {}, true, "ridge_survey", [3], [null], ["unknown"], [str(objectives[0]["id"]), str(objectives[0]["id"])], ["ridge_survey", "mine_archive", "extra"]]:
		var rejected: Dictionary = saved.duplicate(true)
		rejected["explored_objectives"] = malformed
		_write(BAD_PATH, rejected)
		_check(not game.load_game(BAD_PATH), "Malformed or duplicate progress is rejected: " + str(malformed))
		_check(_snapshot() == before, "Rejected progress leaves live world, player, quest and expedition untouched")


func _test_legacy() -> void:
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	legacy.erase("explored_objectives")
	_write(BAD_PATH, legacy)
	_check(game.load_game(BAD_PATH), "A save without the optional progression field remains loadable")
	_check(game.explored_objectives.is_empty(), "Missing progression defaults to an empty expedition")
	game.world.metadata.erase("expedition")
	game.world.metadata["version"] = 3
	_check(game.save_game(), "A legacy world without expedition metadata can still be saved")
	_check(game.load_game(), "A legacy v3 world without expedition metadata remains loadable")
	_check(game._expedition_objectives().is_empty(), "Legacy terrain is not silently regenerated or given new objectives")
	_check(game._objective() == game._primary_objective(), "Legacy HUD keeps the original main quest text")


func _test_reset() -> void:
	game.start_world("EXPEDITION-INTEGRATION-SECOND-SEED")
	var objectives: Array = game._expedition_objectives()
	_check(objectives.size() == 2, "A new seed generates a fresh expedition")
	if objectives.size() != 2:
		return
	game.player = objectives[0]["position"]
	game._update_quest(0.0)
	_check(not game.explored_objectives.is_empty(), "The replacement expedition remains interactive")
	game.start_world("EXPEDITION-INTEGRATION-THIRD-SEED")
	_check(game.explored_objectives.is_empty(), "Generating another world resets optional progress")


func _snapshot() -> String:
	return JSON.stringify({"world": game.world.serialize(), "water": game.water.serialize(), "player": game.player,
		"health": game.health, "quest": game.quest, "collected": game.collected,
		"explored_objectives": game.explored_objectives, "enemies": game.enemies})


func _write(path: String, data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _clean_fixtures() -> void:
	for path: String in [SAVE_PATH, SAVE_PATH + ".tmp", BAD_PATH, BAD_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
