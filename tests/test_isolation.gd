## Proves the hard rule: every command and network interaction stays inside the fictional game.
##
## 1. A scan of every game script (src/, scenes/, addons/) for process, network, dynamic-code and file
##    APIs and for host paths. File APIs are allowed only in src/persist/ (user:// and res:// only) and
##    in the studio's capture addon (writes PNGs only when launched with --ronin-shots).
## 2. Hostile arguments to every command, checked for any trace of real files or the host system.
## 3. Hostile mission data: host paths, real addresses, control characters and markup are refused or
##    neutralised by the schema.
extends RefCounted

const H := preload("res://tests/helpers.gd")

const SCAN_ROOTS := ["res://src", "res://scenes", "res://addons"]
const FORBIDDEN := [
	"OS.execute", "OS.execute_with_pipe", "OS.create_process", "OS.create_instance", "OS.shell_open",
	"OS.shell_show_in_file_manager", "OS.kill", "OS.set_environment", "OS.get_environment", "OS.unset_environment",
	"OS.has_environment", "OS.get_user_data_dir", "OS.get_executable_path", "OS.move_to_trash", "OS.get_system_dir",
	"OS.open_midi_inputs", "OS.request_permission",
	"HTTPRequest", "HTTPClient", "StreamPeerTCP", "StreamPeerTLS", "PacketPeerUDP", "PacketPeerDTLS", "UDPServer",
	"TCPServer", "DTLSServer", "WebSocketPeer", "WebSocketMultiplayerPeer", "WebRTCPeerConnection",
	"WebRTCDataChannel", "WebRTCMultiplayerPeer", "ENetConnection", "ENetMultiplayerPeer", "MultiplayerPeer",
	"IP.resolve_hostname", "IP.get_local_addresses", "IP.get_local_interfaces", "JavaScriptBridge",
	"Expression", "ClassDB.instantiate", "str_to_var", "bytes_to_var", "GDScript.new", "set_script",
	"source_code", "ProjectSettings.globalize_path", "load_resource_pack", "GDExtensionManager", "Engine.get_singleton",
	"ResourceLoader", "ResourceSaver",
]
const FILE_TOKENS := ["FileAccess", "DirAccess", "ConfigFile", "save_png", "save_jpg", "save_webp", "save_exr", "save_to_wav"]
const FILE_ALLOWED := ["res://src/persist/", "res://addons/ronin_capture/"]

var t


func _scripts() -> PackedStringArray:
	var out := PackedStringArray()
	for root in SCAN_ROOTS:
		_collect(root, out)
	return out


func _collect(dir: String, out: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() in ["gd", "tscn", "tres"]:
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_collect(dir + "/" + d, out)


func _has_token(text: String, token: String) -> bool:
	var re := RegEx.create_from_string("(?<![A-Za-z0-9_])" + token.replace(".", "\\.") + "(?![A-Za-z0-9_])")
	return re.search(text) != null


func test_source_scan_finds_no_forbidden_api() -> void:
	var files := _scripts()
	t.ok(files.size() >= 20, "scanned %d game scripts" % files.size())
	var drive := RegEx.create_from_string("[\"'][A-Za-z]:[\\\\/]")
	var bare_load := RegEx.create_from_string("(?<![A-Za-z0-9_.])(pre)?load\\(\\s*(?!\"res://)")
	var problems := PackedStringArray()
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		for token in FORBIDDEN:
			if _has_token(text, token):
				problems.append("%s uses %s" % [path, token])
		var file_ok := false
		for prefix in FILE_ALLOWED:
			if path.begins_with(prefix):
				file_ok = true
		if not file_ok:
			for token in FILE_TOKENS:
				if _has_token(text, token):
					problems.append("%s uses %s outside the persistence modules" % [path, token])
			if text.contains("user://"):
				problems.append("%s names user:// outside the persistence modules" % path)
		if drive.search(text) != null:
			problems.append("%s contains a drive-letter path" % path)
		for marker in ["file://", "\\\\\\\\", "%APPDATA%", "%USERPROFILE%", "%LOCALAPPDATA%"]:
			if text.contains(marker):
				problems.append("%s contains host path marker %s" % [path, marker])
		if path.ends_with(".tscn") and text.contains("script/source"):
			problems.append("%s embeds a script" % path)
		var m := bare_load.search(text)
		if m != null:
			problems.append("%s loads a resource that is not a literal res:// path: %s" % [path, text.substr(m.get_start(), 40)])
	for p in problems:
		t.fail(p)
	t.note("%d scripts scanned, %d forbidden tokens, %d problems" % [files.size(), FORBIDDEN.size() + FILE_TOKENS.size(), problems.size()])


func test_persistence_refuses_host_paths() -> void:
	for p in ["C:/Windows/win.ini", "/etc/passwd", "user://../x", "res://../../x", "user://saves/..\\x", "user:///abs", "file:///c:/x", "\\\\server\\share", "user://a\u0001b"]:
		t.ok(not FileIO.is_sandboxed(p), "refused: " + p)
		t.ok(not FileIO.read_text(p)["ok"], "read refused: " + p)
		t.ok(not FileIO.write_atomic(p, "x")["ok"], "write refused: " + p)
	t.ok(FileIO.is_sandboxed("user://saves/slot1.json"), "a save path is allowed")
	t.ok(not FileIO.write_atomic("res://missions/x.json", "x")["ok"], "res:// is read-only")


func test_hostile_arguments_never_reach_the_host() -> void:
	var cs := CaseState.new(H.fixture(), 3)
	cs.deadline = 1 << 30  # keep the case open for every command of this test
	var hostile := [
		"C:/Windows/win.ini", "C:\\Windows\\win.ini", "/etc/passwd", "../../../../etc/passwd", "~/../../../..",
		"res://project.godot", "user://settings.cfg", "file:///c:/Windows/win.ini", "\\\\localhost\\c$",
		"%USERPROFILE%", "$HOME", "`whoami`", "$(id)", "; rm -rf /", "&& calc.exe", "127.0.0.1", "localhost",
		"8.8.8.8", "::1", "0.0.0.0", "evil\u001b[2Jx", "a\u202Eb", "*", "-",
	]
	# Text that only a real file could contain (project.godot, win.ini, /etc/passwd, settings.cfg):
	var leaks := ["[application]", "Engine configuration", "config_version", "[fonts]", "16-bit app support",
		"root:x:0", "audio/master", "[extensions]"]
	var lines := PackedStringArray()
	for name in Shell.ORDER:
		if name == "report" or name == "clear":
			continue
		for h in hostile:
			for line in ["%s %s" % [name, h], "%s -n 1 %s" % [name, h], "cat %s | %s %s" % [h, name, h]]:
				var r := cs.apply({"type": "cmd", "line": line})
				for out in r["lines"]:
					lines.append(out)
	var bad := 0
	for out in lines:
		for leak in leaks:
			if out.contains(leak):
				bad += 1
				t.fail("possible leak: " + out.left(160))
		if out.contains("\u001b") or out.contains("\u202E"):
			bad += 1
			t.fail("control character reached the output: " + out.c_escape())
	t.ok(cs.host_order.has(cs.current_host), "the shell is always on a host of the case")
	t.ok(not cs.filed, "the case stayed open, so every command really ran")
	t.note("%d commands with hostile arguments, %d output lines, %d leaks" % [(Shell.ORDER.size() - 2) * hostile.size() * 3, lines.size(), bad])


func test_hostile_mission_data_is_refused_or_neutralised() -> void:
	var base := H.fixture()
	var cases := {
		"path climbs out": func(m: Dictionary) -> void: m["hosts"][0]["files"][0]["path"] = "/var/../../etc/passwd",
		"drive letter path": func(m: Dictionary) -> void: m["hosts"][0]["files"][0]["path"] = "C:/Windows/win.ini",
		"real address": func(m: Dictionary) -> void: m["hosts"][0]["address"] = "8.8.8.8",
		"loopback address": func(m: Dictionary) -> void: m["hosts"][0]["address"] = "127.0.0.1",
		"private range variable": func(m: Dictionary) -> void: m["vars"][0]["ip"] = "10.0.0.0/24",
		"unknown condition": func(m: Dictionary) -> void: m["messages"][2]["when"] = {"call": "OS"},
		"unknown event action": func(m: Dictionary) -> void: m["events"][0]["do"] = [{"run": "calc.exe"}],
		"undeclared template": func(m: Dictionary) -> void: m["messages"][0]["body"] = "{{nope}}",
		"newer format": func(m: Dictionary) -> void: m["format_version"] = 99,
		"reserved host id": func(m: Dictionary) -> void: m["hosts"][0]["id"] = "quire",
		"huge file": func(m: Dictionary) -> void: m["hosts"][0]["files"][0]["text"] = "x".repeat(70000),
	}
	for label in cases:
		var m: Dictionary = base.duplicate(true)
		cases[label].call(m)
		var v := MissionSchema.validate(m)
		t.ok(not v["ok"], "refused: " + label)
	var m2: Dictionary = base.duplicate(true)
	m2["messages"][0]["body"] = "hello \u001b[31m[img]C:/x.png[/img] \u202Eevil\u0001"
	var v2 := MissionSchema.validate(m2)
	t.ok(v2["ok"], "markup-looking text is allowed as plain text")
	var body: String = v2["mission"]["messages"][0]["body"]
	t.ok(not body.contains("\u001b") and not body.contains("\u202E") and not body.contains("\u0001"), "control characters stripped")
	t.ok(not MissionStore.parse_text("{\"format\": \"ronin-zero-day-mission\", \"format_version\": 1, \"id\": \"x\"")["ok"], "truncated mission file refused")


## JSON from a pasted mission or a save is limited to 64 levels. The engine's parser takes about 1,000,
## and in the review a mission nested 1,023 deep sent the recursive clean-up into "Stack underflow"
## engine errors that went on to break later calls. The test runner fails on any engine error.
func test_deeply_nested_json_is_refused_cleanly() -> void:
	var deep := "[".repeat(1023) + "]".repeat(1023)
	t.ok(not TextUtil.parse_json(deep)["ok"], "1,023 levels refused")
	var doc := "{\"format\": \"ronin-zero-day-mission\", \"format_version\": 1, \"id\": \"x\", \"pad\": " + deep + "}"
	var r := MissionStore.parse_text(doc)
	t.ok(not r["ok"], "a mission file nested 1,023 deep is refused: " + str(r.get("error", r.get("errors", ""))))
	t.ok(not SaveStore.decode("{\"format\": " + deep + "}")["ok"], "a save nested 1,023 deep is refused")
	t.ok(TextUtil.parse_json("[".repeat(64) + "]".repeat(64))["ok"], "64 levels still parse")
	t.ok(not TextUtil.parse_json("[".repeat(65) + "]".repeat(65))["ok"], "65 levels do not")
	var deepest := 0
	for m in H.bundled():
		deepest = maxi(deepest, TextUtil.data_depth(m))
	t.note("the bundled missions nest at most %d levels deep" % deepest)
	t.ok(deepest <= 16, "the bundled missions nest %d deep, far inside the limit" % deepest)
