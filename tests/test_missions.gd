## The bundled campaign: every mission validates, builds over many seeds, and its walkthrough solves it
## the way a player would. Content checks keep the missions inside the fiction: documentation
## addresses only, .example domains only, no real attack tools or vulnerability ids.
extends RefCounted

const H := preload("res://tests/helpers.gd")

const EXPECTED := {
	"m1_flour_invoice": "recovered",
	"m2_low_tide": "quiet_full",
	"m3_quiet_ward": "full",
	"m4_ink_and_source": "full",
	"m5_zero_day": "buried",
}
const REAL_TLDS: PackedStringArray = ["com", "net", "org", "io", "gov", "edu", "uk", "de", "fr", "ru", "cn", "info", "biz", "co", "us", "eu", "app", "dev"]
const OFF_LIMITS: PackedStringArray = [
	"nmap", "metasploit", "sqlmap", "hydra", "mimikatz", "cve-", "exploit", "payload", "shellcode",
	"reverse shell", "rm -rf", "sudo ", "powershell", "cmd.exe", "wget ", "curl ", "netcat", "ssh ",
	"keylogger", "ransomware", "brute", "0day", "zero-day exploit", "backdoor",
]

var t


func test_bundled_missions_load() -> void:
	var r := MissionStore.load_bundled()
	t.eq(r["errors"].size(), 0, "no load errors: " + "; ".join(r["errors"]))
	t.eq(r["missions"].size(), 5, "five bundled missions")
	var ids := {}
	var finals := 0
	for m in r["missions"]:
		t.ok(not ids.has(m["id"]), "unique id " + m["id"])
		ids[m["id"]] = true
		if m.get("final", false):
			finals += 1
		t.ok(EXPECTED.has(m["id"]), "known mission " + m["id"])
	t.eq(finals, 1, "exactly one final mission")


func test_build_checks_over_seeds() -> void:
	for m in H.bundled():
		for s in range(1, 13):
			var errs := MissionDraft.build_check(m, s * 7919 + 3)
			if not t.eq(errs.size(), 0, "%s seed %d builds cleanly: %s" % [m["id"], s, "; ".join(errs)]):
				break


func test_walkthroughs_solve_every_mission() -> void:
	for m in H.bundled():
		var t0 := Time.get_ticks_usec()
		for s in range(1, 7):
			var p := MissionDraft.playtest(m, s * 104729 + 11)
			if not t.ok(p["ok"], "%s seed %d walkthrough: %s" % [m["id"], s, "; ".join(p["errors"])]):
				break
			t.eq(p["outcome"], EXPECTED[m["id"]], "%s seed %d outcome" % [m["id"], s])
		t.note("%s: 6 walkthroughs in %.1f ms" % [m["id"], (Time.get_ticks_usec() - t0) / 1000.0])


func test_walkthroughs_tag_every_evidence_item() -> void:
	for m in H.bundled():
		var cs := CaseState.new(m, 77, {}, true)
		var p := Walkthrough.run(cs.apply, cs, m["walkthrough"])
		t.ok(p["ok"], m["id"] + " walkthrough runs")
		t.eq(cs.evidence_found.size(), cs.evidence_defs.size(), m["id"] + ": the walkthrough finds every evidence item")
		t.eq(cs.result.get("score", -1), 100, m["id"] + ": full score")
		t.ok(not cs.result.get("timed_out", true), m["id"] + ": filed before the deadline")
		t.ok(cs.clock < cs.deadline / 2, "%s: walkthrough uses %d of %d minutes" % [m["id"], cs.clock, cs.deadline])


func test_wrong_accusation_fails_every_mission() -> void:
	for m in H.bundled():
		var fatal: Dictionary = {}
		for q in m["questions"]:
			if q.get("fatal", false):
				fatal = q
		if not t.ok(not fatal.is_empty(), m["id"] + " has a fatal question"):
			continue
		var wrong := ""
		for o in fatal.get("options", []):
			if not (fatal["answer"] as Array).has(o):
				wrong = o
				break
		t.ok(wrong != "", m["id"] + ": a wrong option exists")
		var steps: Array = []
		for s in m["walkthrough"]:
			if s.has("expect"):
				continue
			if s.has("answer") and str(s["answer"][0]) == fatal["id"]:
				steps.append({"answer": [fatal["id"], wrong]})
			else:
				steps.append(s)
		var cs := CaseState.new(m, 5, {}, true)
		var p := Walkthrough.run(cs.apply, cs, steps)
		t.ok(p["ok"], m["id"] + " altered walkthrough runs")
		t.ok(cs.result.get("failed", false) and cs.result.get("wrongful", false), m["id"] + ": naming the wrong person fails the case")
		t.eq(cs.result.get("xp", -1), 0, m["id"] + ": no experience for a wrongful report")


func test_unanswered_fatal_question_is_not_wrongful() -> void:
	var m := H.mission("m1_flour_invoice")
	var cs := CaseState.new(m, 9, {}, true)
	cs.apply({"type": "file"})
	t.ok(not cs.result["wrongful"], "leaving the accusation blank is not wrongful")
	t.eq(cs.result["outcome"], "partial", "an empty report closes with gaps")


func test_tutorial_completes_along_the_first_case() -> void:
	var m := H.mission("m1_flour_invoice")
	var cs := CaseState.new(m, 3, {}, true)
	t.ok(cs.tutorial.size() >= 6, "the first case has a tutorial")
	t.eq(cs.tutorial_step(), 0, "tutorial starts at step 1")
	H.run(cs, "help")
	t.eq(cs.tutorial_step(), 1, "help completes step 1")
	Walkthrough.run(cs.apply, cs, m["walkthrough"])
	t.eq(cs.tutorial_step(), -1, "the walkthrough completes the tutorial")


func test_addresses_are_documentation_ranges() -> void:
	var ipv4 := RegEx.create_from_string("\\b(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})\\b")
	for m in H.bundled():
		for s in [1, 2, 3]:
			var cs := CaseState.new(m, s, {}, true)
			for hid in cs.host_order:
				var fs: VirtualFS = cs.hosts[hid]
				for p in fs.file_paths():
					for hit in ipv4.search_all(fs.text_of(fs.lookup(p))):
						var addr := hit.get_string()
						if not MissionSchema.is_doc_address(addr):
							t.fail("%s %s:%s has a non-documentation address %s" % [m["id"], hid, p, addr])
							return
	t.ok(true, "every address is in 192.0.2.0/24, 198.51.100.0/24 or 203.0.113.0/24")


func test_domains_are_fictional() -> void:
	var dom := RegEx.create_from_string("\\b[a-z0-9-]+(?:\\.[a-z0-9-]+)*\\.([a-z]{2,6})\\b")
	for m in H.bundled():
		var text := JSON.stringify(m).to_lower()
		for hit in dom.search_all(text):
			var tld := hit.get_string(1)
			if REAL_TLDS.has(tld):
				t.fail("%s mentions a real-looking domain '%s'" % [m["id"], hit.get_string()])
	t.ok(true, "domains end in .example")


func test_no_real_attack_tooling_in_missions() -> void:
	for m in H.bundled():
		var text := JSON.stringify(m).to_lower()
		for w in OFF_LIMITS:
			t.ok(not text.contains(w), "%s does not mention '%s'" % [m["id"], w])


func test_campaign_path_reaches_every_mission() -> void:
	var catalog := H.bundled()
	var ids := {}
	for m in catalog:
		ids[m["id"]] = true
	for m in catalog:
		var rq: Dictionary = m.get("requires", {})
		for dep in rq.get("completed", []) + rq.get("any_completed", []):
			t.ok(ids.has(dep), "%s requires an existing mission %s" % [m["id"], dep])


func test_case_build_time() -> void:
	for m in H.bundled():
		var t0 := Time.get_ticks_usec()
		for s in 20:
			CaseState.new(m, s, {}, true)
		var ms := (Time.get_ticks_usec() - t0) / 20000.0
		t.note("%s: %.2f ms to build a case" % [m["id"], ms])
		t.ok(ms < 250.0, "%s builds in under 250 ms" % m["id"])


## A choice question takes an option's number or its text and nothing else. Before the review fix,
## "report answer q_who 99" was stored as the answer: the Report sheet showed "(no answer)" while
## filing counted it wrong, and on the fatal question that made a wrongful accusation.
func test_choice_questions_take_only_their_options() -> void:
	var cs := CaseState.new(H.mission("m1_flour_invoice"), 9, {}, true)
	for bad in ["99", "0", "-1", "Theo", "4.5"]:
		t.ok(not cs.apply({"type": "answer", "q": "q_who", "text": bad})["ok"], "refused: " + bad)
	t.ok(not cs.answers.has("q_who"), "nothing was recorded")
	var out := H.out(cs, "report answer q_who 99")
	t.ok(out.contains("is a choice") and not cs.answers.has("q_who"), "the terminal refuses it and says why: " + out)
	t.ok(cs.apply({"type": "answer", "q": "q_who", "text": "4"})["ok"], "an option number is taken")
	t.eq(cs.answers.get("q_who", ""), "Rosa Pell", "and stored as the option's text")
	t.ok(cs.apply({"type": "answer", "q": "q_who", "text": "  arden mill co "})["ok"], "an option's text is taken, case, spacing and full stop aside")
	t.eq(cs.answers.get("q_who", ""), "Arden Mill Co.", "stored as the case writes it")
	t.ok(cs.apply({"type": "answer", "q": "q_who", "text": ""})["ok"] and not cs.answers.has("q_who"), "an empty answer clears it")
