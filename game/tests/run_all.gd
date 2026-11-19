extends SceneTree
## Runs every game/tests/test_*.gd suite (auto-discovered).
## Godot_console --headless --path . --script res://game/tests/run_all.gd [-- --only=name]

const TEST_DIR: String = "res://game/tests"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	var total_checks: int = 0
	var total_failures: int = 0
	var files: PackedStringArray = DirAccess.get_files_at(TEST_DIR)
	files.sort()
	for file: String in files:
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		if only != "" and not file.contains(only):
			continue
		var script: GDScript = load("%s/%s" % [TEST_DIR, file])
		var suite: KFTestCase = script.new()
		var started: int = Time.get_ticks_msec()
		for method: Dictionary in suite.get_method_list():
			var method_name: String = method["name"]
			if method_name.begins_with("test_"):
				suite.current = "%s.%s" % [file.get_basename(), method_name]
				suite.call(method_name)
		print("%-28s %4d checks  %d failures  (%d ms)" % [file.get_basename(), suite.checks, suite.failures, Time.get_ticks_msec() - started])
		total_checks += suite.checks
		total_failures += suite.failures
	print("TOTAL: %d checks, %d failures" % [total_checks, total_failures])
	quit(1 if total_failures > 0 or total_checks == 0 else 0)
