## The mission editor's round trip through the same MissionDraft calls the editor screen makes:
## create a case, validate it (schema, builds over several seeds, its walkthrough), save it, load it
## back, and play it as practice. Broken drafts are refused with readable errors.
extends RefCounted

const H := preload("res://tests/helpers.gd")
const TMP := "user://test-tmp/missions"

var t


func cleanup() -> void:
	H.wipe(TMP)
	MissionStore.user_dir = MissionStore.USER_DIR


func _draft() -> MissionDraft:
	var d := MissionDraft.blank("lab_case", "The Rowing Club Accounts")
	d.set_field("client", "Varrow Rowing Club")
	d.set_field("start_time", "2031-04-02 09:00")
	d.set_field("summary", "The club's March accounts were deleted under the treasurer's account.")
	t.eq(d.add_host("club", "club-nas", "198.51.100.33", "in", "club file server", "The rowing club's file server."), "", "add host")
	t.eq(d.add_host("ferry", "ferry-tickets", "192.0.2.50", "out", "ferry company", "Not the club's."), "", "add an out-of-scope host")
	t.eq(d.add_file("club", "/var/log/access.log", "\n".join([
		"2031-04-01 22:10:00 login ok user=coach from=198.51.100.40",
		"2031-04-01 23:42:00 login ok user=treasurer from=203.0.113.9",
		"2031-04-01 23:45:00 delete /srv/accounts/march.xls by=treasurer",
	])), "", "add a log")
	t.eq(d.add_file("club", "/srv/accounts/README", "Treasurer's files. The treasurer was on the night ferry to Saltholm on 1 April."), "", "add a note")
	t.eq(d.add_message("brief", "Ines Okafor", "New case: the rowing club", "Someone deleted the club's March accounts last night. Find out how.", 0), "", "add brief")
	t.eq(d.add_message("cox", "Ada Lind", "The backup", "Should I restore the accounts from the backup now?", 5, "chat"), "", "add chat")
	t.eq(d.add_choice("cox", "wait", "Wait until I've looked.", "Please wait until I've looked.", "waited"), "", "add choice")
	t.eq(d.add_choice("cox", "restore", "Restore now.", "Go ahead.", "restored", "clients", -1), "", "add choice with reputation")
	t.eq(d.add_evidence("ev_delete", "club", "/var/log/access.log", "delete /srv/accounts", "Accounts deleted", "what"), "", "add evidence")
	t.eq(d.add_evidence("ev_login", "club", "/var/log/access.log", "from=203.0.113.9", "Treasurer's account used from outside", "who"), "", "add evidence")
	t.eq(d.add_question("q_ip", "From which address was the treasurer's account used?", "text", "203.0.113.9", [], ["ev_login"], 50), "", "add question")
	t.eq(d.add_question("q_who", "Did the treasurer delete the accounts?", "choice", "No: someone used the treasurer's account",
		["No: someone used the treasurer's account", "Yes"], ["ev_login"], 50, true), "", "add fatal question")
	for s in [{"read": "brief"}, {"cmd": "connect club-nas"}, {"tag_grep": ["/var/log/access.log", "delete /srv/accounts"]},
			{"tag_grep": ["/var/log/access.log", "from=203.0.113.9"]}, {"choose": ["cox", "wait"]},
			{"answer": ["q_ip", "203.0.113.9"]}, {"answer": ["q_who", "1"]}, {"file": true}, {"expect": "solved"}]:
		d.add_step(s)
	return d


func test_create_save_load_play() -> void:
	MissionStore.user_dir = TMP
	H.wipe(TMP)
	var d := _draft()
	var v := d.validate()
	if not t.ok(v["ok"], "the new case validates: " + "; ".join(v["errors"])):
		return
	var saved := MissionStore.save_user(v["mission"])
	t.ok(saved["ok"], "saved: " + str(saved["error"]))
	t.eq(saved["path"], TMP + "/lab_case.json", "saved under the editor folder")
	var loaded := MissionStore.load_user()
	t.eq(loaded["errors"].size(), 0, "loads back cleanly")
	t.eq(loaded["missions"].size(), 1, "one user mission")
	if loaded["missions"].is_empty():
		return
	var m: Dictionary = loaded["missions"][0]
	t.eq(TextUtil.canonical_json(m), TextUtil.canonical_json(v["mission"]), "identical after the round trip")
	var s := Session.new(H.bundled(), loaded["missions"])
	s.new_campaign(7)
	t.ok(s.start_case("lab_case", false, "user") != "", "user cases do not count for the campaign")
	t.eq(s.start_case("lab_case", true, "user"), "", "played as practice")
	var r := Walkthrough.run(s.act, s.case, m["walkthrough"])
	t.ok(r["ok"], "played to the end: " + "; ".join(r["errors"]))
	t.eq(s.last_result.get("outcome", ""), "solved", "solved")
	t.eq(s.campaign.xp, 0, "practice leaves the campaign alone")
	t.ok(not H.run(s.case, "connect ferry-tickets")["ok"], "out-of-scope hosts stay closed in user cases too")


func test_json_export_reimports() -> void:
	var d := _draft()
	var p := MissionStore.parse_text(d.to_json())
	t.ok(p["ok"], "exported JSON validates: " + "; ".join(p["errors"]))


func test_broken_drafts_are_refused() -> void:
	var cases := {}
	var a := _draft()
	a.data["hosts"][0]["address"] = "10.0.0.5"
	cases["a private address"] = [a, "documentation"]
	var b := _draft()
	b.add_evidence("ev_ghost", "club", "/srv/none.txt", "", "Nothing", "other")
	cases["evidence on a missing file"] = [b, "is not a file"]
	var c := _draft()
	c.data["walkthrough"].insert(3, {"tag_grep": ["/var/log/access.log", "no such text"]})
	cases["a walkthrough that fails"] = [c, "walkthrough"]
	var e := _draft()
	e.data["walkthrough"][-1] = {"expect": "partial"}
	cases["a wrong expectation"] = [e, "expected outcome"]
	var f := _draft()
	f.data["questions"][1]["answer"] = ["Maybe"]
	cases["an answer not among the options"] = [f, "not one of the options"]
	var g := _draft()
	g.data["id"] = "../escape"
	cases["a path in the id"] = [g, "'id'"]
	var h := _draft()
	h.data["messages"][0]["when"] = {"run": "anything"}
	cases["an unknown condition"] = [h, "unknown condition"]
	var i := _draft()
	i.add_file("club", "/etc/../../passwd", "x")
	cases["a path with .."] = [i, "'path'"]
	for name in cases:
		var r: Dictionary = cases[name][0].validate()
		t.ok(not r["ok"], "refused: " + name)
		t.ok("\n".join(r["errors"]).contains(cases[name][1]), "%s explains itself: %s" % [name, "; ".join(r["errors"]).left(200)])


func test_save_refuses_invalid_mission() -> void:
	MissionStore.user_dir = TMP
	var g := _draft()
	g.data["id"] = "../escape"
	var r := MissionStore.save_user(g.data)
	t.ok(not r["ok"], "an invalid mission is not written")
	t.ok(not FileIO.exists("user://test-tmp/escape.json") and not FileIO.exists(TMP + "/../escape.json"), "nothing written outside")


func test_bundled_missions_open_in_the_editor() -> void:
	for m in H.bundled():
		var d := MissionDraft.from_mission(m)
		var v := d.validate()
		t.ok(v["ok"], m["id"] + " validates as a draft: " + "; ".join(v["errors"]))
	var d2 := MissionDraft.from_mission(H.mission("m1_flour_invoice"))
	d2.set_field("id", "m1_copy")
	t.ok(d2.validate()["ok"], "a copy under a new id validates")


## Every mission in examples/ passes the editor's full validation (schema, builds on three seeds, its
## walkthrough reaches its expected outcome) and plays as a practice case through a Session.
func test_example_missions_validate_and_play() -> void:
	var names := FileIO.list("res://examples", "json")
	t.ok(names.size() >= 1, "examples/ holds at least one mission")
	for name in names:
		var r := FileIO.read_text("res://examples/" + name)
		if not t.ok(r["ok"], name + " reads"):
			continue
		var p := MissionStore.parse_text(r["text"])
		if not t.ok(p["ok"], name + " passes the schema: " + "; ".join(p["errors"])):
			continue
		var v := MissionDraft.from_mission(p["mission"]).validate()
		t.ok(v["ok"], name + " validates in the editor: " + "; ".join(v["errors"]))
		t.eq(name, str(p["mission"]["id"]) + ".json", name + " is named after its id, as the editor saves it")
		var s := Session.new()
		s.new_campaign(7, false)
		s.user_missions = [p["mission"]]
		t.eq(s.start_case(p["mission"]["id"], true, "user"), "", name + " starts as a practice case")
		var expect := ""
		for step in p["mission"]["walkthrough"]:
			if step.has("expect"):
				expect = str(step["expect"])
		var w := Walkthrough.run(s.act, s.case, H.steps(p["mission"]))
		t.ok(w["ok"], name + " walkthrough plays: " + "; ".join(w.get("errors", [])))
		t.eq(s.case.result.get("outcome", ""), expect, name + " reaches its expected outcome through the session")
		t.eq(s.campaign.completed.size(), 0, name + " as practice leaves the campaign untouched")
