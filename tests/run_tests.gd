## Headless test runner. Exit code 0 when every test passes, 1 otherwise.
##
##   godot --headless --path . -s res://tests/run_tests.gd [-- --only=<part of a suite name>,<...>]
##
## A suite is a RefCounted script with `var t` (this runner) and methods named test_*; a test may be a
## coroutine. Any engine error or warning reported while a test runs (push_error, push_warning, failed
## engine checks, script errors) fails that test: a Logger catches them.
extends SceneTree

const SUITES := [
	"res://tests/test_text_ciphers.gd",
	"res://tests/test_vfs.gd",
	"res://tests/test_shell.gd",
	"res://tests/test_isolation.gd",
	"res://tests/test_missions.gd",
	"res://tests/test_branching.gd",
	"res://tests/test_campaign.gd",
	"res://tests/test_editor.gd",
	"res://tests/test_save_load.gd",
	"res://tests/test_determinism.gd",
	"res://tests/test_autoplay.gd",
	"res://tests/test_scripts.gd",
	"res://tests/test_audio.gd",
	"res://tests/test_ui.gd",
]
const WATCHDOG_MS := 300000


class ErrorCatcher extends Logger:
	var entries := PackedStringArray()
	var lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var kinds := ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"]
		var kind: String = kinds[error_type] if error_type >= 0 and error_type < kinds.size() else "ERROR"
		lock.lock()
		entries.append("%s: %s (%s:%d %s)" % [kind, rationale if rationale != "" else code, file.get_file(), line, function])
		lock.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> PackedStringArray:
		lock.lock()
		var out := entries
		entries = PackedStringArray()
		lock.unlock()
		return out


var passed := 0
var failed := 0
var checks := 0
var _failures := PackedStringArray()
var _catcher := ErrorCatcher.new()
var _started := 0


func _initialize() -> void:
	OS.add_logger(_catcher)
	_run.call_deferred()


## --- assertions used by the suites ---
func ok(cond: bool, msg: String = "") -> bool:
	checks += 1
	if not cond:
		_failures.append("expected true: " + msg)
	return cond


func eq(a: Variant, b: Variant, msg: String = "") -> bool:
	checks += 1
	if typeof(a) != typeof(b) or a != b:
		_failures.append("%s: got <%s> expected <%s>" % [msg, str(a).left(300), str(b).left(300)])
		return false
	return true


func fail(msg: String) -> void:
	checks += 1
	_failures.append(msg)


func note(msg: String) -> void:
	print("      ", msg)


func _matches(path: String, only: PackedStringArray) -> bool:
	for o in only:
		if path.contains(o):
			return true
	return false


func _run() -> void:
	_started = Time.get_ticks_msec()
	print("Ronin: Zero Day - tests (Godot %s)" % Engine.get_version_info()["string"])
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.get_slice("=", 1).split(",", false)
	for path: String in SUITES:
		if not only.is_empty() and not _matches(path, only):
			continue
		var stray := _catcher.take()
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			failed += 1
			print("FAIL  could not load ", path)
			for e in stray + _catcher.take():
				print("      ", e)
			continue
		print("\n== ", path.get_file())
		for e in stray:
			failed += 1
			print("FAIL  engine message before the suite: ", e)
		var names := PackedStringArray()
		for m in script.get_script_method_list():
			var n: String = m["name"]
			if n.begins_with("test_") and not names.has(n):
				names.append(n)
		for n in names:
			var suite: Object = script.new()
			suite.set("t", self)
			_failures = PackedStringArray()
			var t0 := Time.get_ticks_usec()
			await suite.call(n)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			for e in _catcher.take():
				_failures.append("engine reported " + e)
			if _failures.is_empty():
				passed += 1
				print("ok    %s (%.0f ms)" % [n, ms])
			else:
				failed += 1
				print("FAIL  %s (%.0f ms)" % [n, ms])
				for f in _failures:
					print("      - ", f)
			if suite.has_method("cleanup"):
				suite.call("cleanup")
			if Time.get_ticks_msec() - _started > WATCHDOG_MS:
				print("FAIL  watchdog: the run took longer than %d s" % (WATCHDOG_MS / 1000))
				failed += 1
				break
	print("\n%d passed, %d failed, %d checks, %.1f s" % [passed, failed, checks, (Time.get_ticks_msec() - _started) / 1000.0])
	# Let queued frees and the audio thread settle before exiting, so nothing is reported as leaked.
	for i in 10:
		await process_frame
	await create_timer(0.3).timeout
	quit(0 if failed == 0 and passed > 0 else 1)
