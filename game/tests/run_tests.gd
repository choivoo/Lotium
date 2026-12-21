extends SceneTree
## Headless test runner:  godot --headless --path game -s res://tests/run_tests.gd [-- --filter=name]
## Exit code = number of failed tests.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var filter: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			filter = arg.trim_prefix("--filter=")
	# autoload-free runner: register inputs ourselves
	var bindings: GDScript = load("res://src/autoload/input_bindings.gd") as GDScript
	bindings.call(&"register_defaults")

	var failed: int = 0
	var passed: int = 0
	var dir: DirAccess = DirAccess.open("res://tests")
	var files: PackedStringArray = dir.get_files()
	files.sort()
	for f: String in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")) or f == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + f) as GDScript
		var probe: TestCase = script.new() as TestCase
		var methods: Array[String] = []
		for m: Dictionary in probe.get_method_list():
			var mname: String = m["name"]
			if mname.begins_with("test_") and (filter.is_empty() or mname.contains(filter) or f.contains(filter)):
				methods.append(mname)
		probe.free()
		for mname: String in methods:
			var tc: TestCase = script.new() as TestCase
			root.add_child(tc)
			await tc.before_each()
			await tc.call(mname)
			await tc.after_each()
			if tc.failures.is_empty():
				passed += 1
				print("  PASS  %s::%s" % [f.get_basename(), mname])
			else:
				failed += 1
				print("  FAIL  %s::%s" % [f.get_basename(), mname])
				for msg: String in tc.failures:
					print("        - " + msg)
			tc.release_all_actions()
			tc.queue_free()
			await process_frame
	print("\n%d passed, %d failed" % [passed, failed])
	quit(failed)
