## Saves and settings: versioned files written atomically with a backup; damaged, truncated,
## wrong-typed, newer and edited files are refused with a clear message; a loaded game continues
## exactly where it was. Everything here writes under user://test-tmp, never a player's files.
extends RefCounted

const H := preload("res://tests/helpers.gd")
const TMP := "user://test-tmp/saves"

var t


func _use_tmp() -> void:
	H.wipe(TMP)
	SaveStore.dir = TMP
	SettingsStore.path = TMP + "/settings.cfg"


func cleanup() -> void:
	H.wipe(TMP)
	SaveStore.dir = SaveStore.DIR
	SettingsStore.path = SettingsStore.PATH


## A session halfway through the first case. Returns [session, remaining steps].
func _mid_case(campaign_seed: int = 42) -> Array:
	var s := Session.new(H.bundled())
	s.new_campaign(campaign_seed)
	s.start_case("m1_flour_invoice")
	var steps := H.steps(s.case.mission)
	var half := steps.size() / 2
	Walkthrough.run(s.act, s.case, steps.slice(0, half))
	return [s, steps.slice(half)]


func test_save_load_continue_identically() -> void:
	_use_tmp()
	var pair := _mid_case()
	var s: Session = pair[0]
	var rest: Array = pair[1]
	var w := SaveStore.save("slot1", s.to_save(), "2031-03-12 10:00")
	t.ok(w["ok"], "saved: " + str(w["error"]))
	var r := SaveStore.load_slot("slot1")
	t.ok(r["ok"], "loaded: " + str(r["error"]))
	var s2 := Session.new(H.bundled())
	t.eq(s2.load_save(r["payload"]), "", "accepted")
	t.eq(s2.case.state_hash(), s.case.state_hash(), "same state after loading")
	t.eq(s2.case.clock, s.case.clock, "same clock")
	var a := Walkthrough.run(s.act, s.case, rest)
	var b := Walkthrough.run(s2.act, s2.case, rest)
	t.ok(a["ok"] and b["ok"], "both finish")
	t.eq(s2.case.state_hash(), s.case.state_hash(), "identical after continuing")
	t.eq(s2.last_result.get("outcome"), s.last_result.get("outcome"), "same outcome")
	t.eq(TextUtil.canonical_json(s2.campaign.to_dict()), TextUtil.canonical_json(s.campaign.to_dict()), "same campaign")


func test_refuses_damaged_and_truncated_files() -> void:
	var s: Session = _mid_case()[0]
	var text := SaveStore.encode(s.to_save(), "2031-03-12 10:00")
	t.ok(SaveStore.decode(text)["ok"], "the intact file decodes")
	t.ok(SaveStore.decode("")["error"].contains("empty"), "empty file")
	for frac in [0.1, 0.5, 0.9, 0.999]:
		var cut := text.left(int(text.length() * frac))
		t.ok(not SaveStore.decode(cut)["ok"], "truncated at %d%%" % int(frac * 100))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var refused := 0
	for i in 60:
		var pos := rng.randi_range(0, text.length() - 1)
		var c := "#" if text[pos] != "#" else "@"
		var bad := text.substr(0, pos) + c + text.substr(pos + 1)
		if not SaveStore.decode(bad)["ok"]:
			refused += 1
	t.eq(refused, 60, "every one-character corruption is refused")


func test_refuses_wrong_types_newer_and_edited_files() -> void:
	var s: Session = _mid_case()[0]
	var payload := s.to_save()
	var good := TextUtil.parse_json(SaveStore.encode(payload, "x"))["data"] as Dictionary
	var cases := {
		"[]": "wrong type", "42": "wrong type", "\"text\"": "wrong type", "{}": "not a Ronin",
	}
	for text in cases:
		t.ok(SaveStore.decode(text)["error"].contains(cases[text]), "refused %s: %s" % [text, SaveStore.decode(text)["error"]])
	var newer := good.duplicate(true)
	newer["version"] = 2
	t.ok(SaveStore.decode(JSON.stringify(newer))["error"].contains("newer version"), "newer save refused with a reason")
	var no_ver := good.duplicate(true)
	no_ver["version"] = "1"
	t.ok(SaveStore.decode(JSON.stringify(no_ver))["error"].contains("version"), "text version refused")
	var arr := good.duplicate(true)
	arr["payload"] = []
	t.ok(SaveStore.decode(JSON.stringify(arr))["error"].contains("missing parts"), "payload of the wrong type")
	var edited := good.duplicate(true)
	edited["payload"]["campaign"]["xp"] = 99999
	t.ok(SaveStore.decode(JSON.stringify(edited))["error"].contains("checksum"), "an edited payload is caught")
	var redated := good.duplicate(true)
	redated["saved_at"] = "2099-01-01 00:00"
	t.ok(SaveStore.decode(JSON.stringify(redated))["error"].contains("checksum"), "an edited date is caught")


func test_refuses_non_utf8_files() -> void:
	_use_tmp()
	FileIO.ensure_dir(TMP)
	var f := FileAccess.open(TMP + "/slot2.json", FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0x7b, 0xff, 0xfe, 0x00, 0x7d]))
	f.close()
	var r := SaveStore.load_slot("slot2")
	t.ok(not r["ok"] and r["error"].contains("UTF-8"), "binary garbage refused: " + str(r["error"]))
	t.ok(SaveStore.load_slot("slot3")["error"].contains("no save"), "an empty slot says so")
	t.ok(not SaveStore.load_slot("../x")["ok"], "unknown slot names are refused")


func test_session_refuses_inconsistent_saves() -> void:
	var s: Session = _mid_case()[0]
	var base := TextUtil.normalize(s.to_save()) as Dictionary
	var variants := {
		"negative xp": func(p: Dictionary) -> void: p["campaign"]["xp"] = -1,
		"unknown action": func(p: Dictionary) -> void: p["case"]["actions"].append({"type": "shell", "line": "x"}),
		"over-long action": func(p: Dictionary) -> void: p["case"]["actions"].append({"type": "cmd", "line": "x".repeat(500)}),
		"seed as text": func(p: Dictionary) -> void: p["case"]["seed"] = "12",
		"state hash": func(p: Dictionary) -> void: p["case"]["state_hash"] = "f".repeat(64),
		"extra action": func(p: Dictionary) -> void: p["case"]["actions"].append({"type": "cmd", "line": "cat /etc/motd"}),
		"filed by replay": func(p: Dictionary) -> void: p["case"]["actions"].append({"type": "file"}),
		"case not an object": func(p: Dictionary) -> void: p["case"] = [1, 2],
		"no campaign": func(p: Dictionary) -> void: p.erase("campaign"),
	}
	var target := Session.new(H.bundled())
	target.new_campaign(1)
	var before := TextUtil.canonical_json(target.to_save())
	for name in variants:
		var p: Dictionary = base.duplicate(true)
		variants[name].call(p)
		var err := target.load_save(p)
		t.ok(err != "", "refused: %s" % name)
		t.eq(TextUtil.canonical_json(target.to_save()), before, "%s: a refused save changes nothing" % name)
	t.eq(target.load_save(base), "", "the untouched save loads")


## A case whose mission changed or is gone (a game update, or an editor case edited or deleted since)
## cannot be replayed. The career still loads, the case is set aside and the player is told why; the
## whole save used to be refused, which locked a career away behind one practice case from the editor.
func test_changed_or_missing_mission_sets_the_case_aside() -> void:
	var lab: Dictionary = MissionDraft.starter("rv_lab", "Review Lab").validate()["mission"]
	var s := Session.new(H.bundled(), [lab])
	s.new_campaign(42, false)
	s.start_case("m1_flour_invoice")
	Walkthrough.run(s.act, s.case, H.steps(s.case.mission))
	s.close_case()
	var xp := s.campaign.xp
	t.ok(xp > 0, "the first case earned experience")
	t.eq(s.start_case("rv_lab", true, "user"), "", "a practice case of an editor mission starts")
	s.act({"type": "cmd", "line": "net"})
	var practice := TextUtil.normalize(s.to_save()) as Dictionary
	var retitled := MissionDraft.from_mission(lab)
	retitled.data["title"] = "Review Lab, retitled"
	var lab2: Dictionary = retitled.validate()["mission"]
	var cases := {
		"editor mission retitled": [practice, [lab2]],
		"editor mission deleted": [practice, []],
		"practice save altered": [_with(practice, "state_hash", "f".repeat(64)), [lab]],
		"bundled mission changed": [_with(TextUtil.normalize(_mid_case()[0].to_save()), "mission_hash", "0".repeat(64)), [lab]],
		"bundled mission gone": [_with(TextUtil.normalize(_mid_case()[0].to_save()), "mission_id", "m9_nowhere"), [lab]],
	}
	for name in cases:
		var target := Session.new(H.bundled(), cases[name][1])
		target.new_campaign(1)
		t.eq(target.load_save(cases[name][0]), "", name + ": the career loads")
		t.ok(target.case == null, name + ": the case is set aside")
		t.ok(target.load_notice.contains("set aside"), name + ": the player is told: " + target.load_notice)
		t.eq(target.campaign.campaign_seed, int(cases[name][0]["campaign"]["seed"]), name + ": the saved career replaced the old one")
	var target2 := Session.new(H.bundled(), [lab2])
	target2.new_campaign(1)
	target2.load_save(practice)
	t.eq(target2.campaign.xp, xp, "the career keeps its experience")
	var same := Session.new(H.bundled(), [lab])
	same.new_campaign(1)
	t.eq(same.load_save(practice), "", "with the mission unchanged the practice case loads")
	t.ok(same.case != null and same.case.practice and same.load_notice == "", "and is restored without a notice")


static func _with(payload: Variant, key: String, value: Variant) -> Dictionary:
	var p: Dictionary = (payload as Dictionary).duplicate(true)
	p["case"][key] = value
	return p


func test_atomic_write_keeps_a_backup() -> void:
	_use_tmp()
	var s: Session = _mid_case()[0]
	var first := s.to_save()
	t.ok(SaveStore.save("slot1", first, "first")["ok"], "first save")
	H.run(s.case, "whoami")
	var second := s.to_save()
	t.ok(SaveStore.save("slot1", second, "second")["ok"], "second save")
	t.eq(SaveStore.load_slot("slot1")["saved_at"], "second", "the slot holds the new save")
	t.ok(SaveStore.has_backup("slot1"), "a backup is kept")
	t.eq(SaveStore.load_slot("slot1", true)["saved_at"], "first", "the backup holds the previous save")
	t.ok(not FileAccess.file_exists(TMP + "/slot1.json.tmp"), "no temporary file left behind")
	var f := FileAccess.open(TMP + "/slot1.json", FileAccess.WRITE)
	f.store_string("{\"format\": \"ronin-zero-day-save\", \"vers")
	f.close()
	t.ok(not SaveStore.load_slot("slot1")["ok"], "a damaged main file is refused")
	t.ok(SaveStore.load_slot("slot1", true)["ok"], "the backup still loads")
	SaveStore.delete("slot1")
	t.ok(not SaveStore.exists("slot1") and not SaveStore.has_backup("slot1"), "delete removes both")


func test_file_access_stays_in_the_sandbox() -> void:
	for p in ["C:/x.txt", "/etc/passwd", "user://../x", "user://a/../../b", "res://../x", "user://a\\b", "file:///c:/x",
			"user://c:/x", "\\\\server\\share", "user://\u0001x", ""]:
		t.ok(not FileIO.is_sandboxed(p), "refused path " + p)
		t.ok(not FileIO.read_text(p)["ok"], "no read of " + p)
		t.ok(not FileIO.write_atomic(p, "x")["ok"], "no write to " + p)
	t.ok(not FileIO.write_atomic("res://missions/evil.json", "x")["ok"], "the game never writes into its own folder")
	t.ok(FileIO.is_sandboxed("user://saves/slot1.json"), "normal save path")


func test_settings_round_trip_and_hostile_values() -> void:
	_use_tmp()
	var d := SettingsStore.load_settings()
	t.eq(d["error"], "", "a missing file gives defaults without an error")
	var custom := SettingsStore.defaults()
	custom["audio/music"] = 0.25
	custom["video/window_mode"] = "fullscreen"
	custom["video/ui_scale"] = 1.15
	custom["game/refresh_flash"] = false
	t.ok(SettingsStore.save_settings(custom)["ok"], "saved")
	var back := SettingsStore.load_settings()
	t.eq(back["rejected"].size(), 0, "nothing rejected")
	for k in custom:
		t.ok(is_equal_approx(float(back["settings"][k]), float(custom[k])) if typeof(custom[k]) == TYPE_FLOAT else back["settings"][k] == custom[k], "kept " + k)
	var hostile := "[audio]\nmaster=5\nmusic=@Object(Node)\nsfx=0.5\n[video]\nresolution=\"99999x99999\"\nwindow_mode=\"windowed\" ; x\nui_scale=nan\n[game]\nrefresh_flash=yes\n[evil]\npath=\"C:/Windows\"\nnot a line\n"
	var p := SettingsStore.parse(hostile)
	t.eq(p["settings"]["audio/master"], SettingsStore.DEFAULTS["audio/master"], "out of range falls back")
	t.eq(p["settings"]["audio/sfx"], 0.5, "valid values kept")
	t.eq(p["settings"]["video/resolution"], "1600x900", "unknown resolution falls back")
	t.ok(p["rejected"].size() >= 6, "each bad line is reported (%d)" % p["rejected"].size())
	t.ok(not p["settings"].has("evil/path"), "unknown keys are dropped")
