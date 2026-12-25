## Branching state: replies to the cast change flags, messages, events, files and outcomes; time-driven
## events (purges, self-deleting logs, reinstalls, deadlines) change what can still be found.
extends RefCounted

const H := preload("res://tests/helpers.gd")

var t


## The mission's walkthrough with some steps replaced: `swap` maps a step's JSON text to a new step
## (or null to drop it). The final "expect" step is always dropped.
func _steps(m: Dictionary, swap: Dictionary = {}) -> Array:
	var out: Array = []
	for s in m["walkthrough"]:
		if s.has("expect"):
			continue
		var key := JSON.stringify(s)
		if swap.has(key):
			if swap[key] != null:
				out.append(swap[key])
		else:
			out.append(s)
	return out


func _play(m: Dictionary, steps: Array, case_seed: int = 21, ctx: Dictionary = {}) -> CaseState:
	var cs := CaseState.new(m, case_seed, ctx, true)
	var r := Walkthrough.run(cs.apply, cs, steps)
	t.ok(r["ok"], "%s plays: %s" % [m["id"], "; ".join(r["errors"])])
	return cs


## Spends case minutes with harmless commands (connect costs 5 minutes).
func _wait(cs: CaseState, minutes: int) -> void:
	var target := cs.clock + minutes
	var hosts: Array = []
	for hid in cs.host_order:
		if cs.host_info[hid]["scope"] == "in":
			hosts.append(hid)
	var i := 0
	while cs.clock < target and not cs.filed:
		H.run(cs, "connect " + str(hosts[i % hosts.size()]))
		i += 1


func test_m1_calling_the_bank_changes_the_ending() -> void:
	var m := H.mission("m1_flour_invoice")
	var good := _play(m, _steps(m))
	t.eq(good.result["outcome"], "recovered", "calling the bank recovers the money")
	t.ok(good.message("rosa_ok")["delivered"], "Rosa reports the bank call")
	t.eq(good.result["rep"]["clients"], 3, "choice +1 and outcome +2 with clients")
	var wait := _play(m, _steps(m, {JSON.stringify({"choose": ["rosa1", "call_now"]}): {"choose": ["rosa1", "wait"]}}))
	t.eq(wait.result["outcome"], "traced", "waiting only traces the fraud")
	t.ok(wait.flags.get("bank_waited", false) and not wait.message("rosa_ok")["delivered"], "no bank call follow-up")
	t.eq(wait.result["rep"]["clients"], 1, "clients +1 only")


func test_m1_suspecting_theo_sends_his_reply() -> void:
	var m := H.mission("m1_flour_invoice")
	var cs := _play(m, _steps(m, {JSON.stringify({"choose": ["theo1", "check_first"]}): {"choose": ["theo1", "add_him"]}}))
	t.ok(cs.flags.get("theo_suspect", false), "flag set")
	t.eq(cs.choice_rep["clients"], 0, "+1 for the bank call, -1 for suspecting a colleague")
	if cs.clock >= 40:
		t.ok(cs.message("theo2")["delivered"], "Theo answers the suspicion")


func test_m2_volatile_session_list_is_lost_at_restart() -> void:
	var m := H.mission("m2_low_tide")
	var cs := CaseState.new(m, 4, {}, true)
	H.run(cs, "connect gate-ctl3")
	t.ok(H.run(cs, "cat /run/sessions")["ok"], "the live session list is readable early")
	_wait(cs, 45)
	H.run(cs, "connect gate-ctl3")
	t.ok(not H.run(cs, "cat /run/sessions")["ok"], "gone after the 09:00 restart")
	var notices := "\n".join(cs.take_notices())
	t.ok(notices.contains("is gone (volatile)") and notices.contains("restarted"), "the player is told")


func test_m2_briefing_staff_purges_the_car_park_log() -> void:
	var m := H.mission("m2_low_tide")
	var swap := {JSON.stringify({"choose": ["marta1", "quiet"]}): {"choose": ["marta1", "brief"]}}
	var cs := CaseState.new(m, 8, {}, true)
	var r := Walkthrough.run(cs.apply, cs, _steps(m, swap), false)
	t.ok(not r["ok"] and "\n".join(r["errors"]).contains("carpark"), "the car park log can no longer be tagged")
	t.ok(cs.message("marta2")["delivered"], "Marta reports the purge")
	var door: VirtualFS = cs.hosts["door-sys"]
	t.ok(door.lookup("/var/log/carpark.log") < 0, "carpark.log deleted")
	t.ok(door.text_of(door.lookup("/var/log/admin.log")).contains("cleared by=maint-shared"), "the purge left a trace")
	t.ok(not cs.evidence_found.has("ev_carpark"), "evidence lost")
	t.ok(cs.result["score"] < 100 and cs.result["score"] >= 80, "the right answer without its record earns half its points")
	t.eq(cs.result["outcome"], "noisy_full", "solved, but not the quiet ending")


func test_m2_tagging_first_keeps_evidence_through_the_purge() -> void:
	var m := H.mission("m2_low_tide")
	var cs := CaseState.new(m, 8, {}, true)
	cs.apply({"type": "read", "msg": "brief"})
	_wait(cs, 15)
	t.ok(cs.apply({"type": "choose", "msg": "marta1", "choice": "brief"})["ok"], "brief the staff")
	H.run(cs, "connect door-sys")
	var err := Walkthrough.step(cs.apply, cs, {"tag_grep": ["/var/log/carpark.log", "carpark-in card=0412"]})
	t.eq(err, "", "tagged before the purge")
	_wait(cs, 40)
	t.ok((cs.hosts["door-sys"] as VirtualFS).lookup("/var/log/carpark.log") < 0, "file purged later")
	t.ok(cs.evidence_found.has("ev_carpark"), "the tag survives: copied with its hash")
	var tagged := false
	for tg in cs.tags:
		if tg["evidence"] == "ev_carpark" and str(tg["text"]).contains("card=0412"):
			tagged = true
	t.ok(tagged, "the case file keeps the line")


func test_m3_letting_ben_delete_scrubs_the_case() -> void:
	var m := H.mission("m3_quiet_ward")
	var cs := CaseState.new(m, 6, {}, true)
	cs.apply({"type": "read", "msg": "brief"})
	H.run(cs, "connect rec-db")
	H.run(cs, "connect files-01")
	t.ok(cs.apply({"type": "choose", "msg": "ben1", "choice": "delete"})["ok"], "let Ben delete")
	t.ok(cs.message("ben2")["delivered"], "Ben confirms")
	_wait(cs, 12)
	var fs: VirtualFS = cs.hosts["files-01"]
	t.ok(fs.lookup("/srv/.staging/ward-c.bin") < 0, "staged file deleted")
	t.ok(not fs.text_of(fs.lookup("/etc/tasks.tab")).contains("j.okoro"), "task line gone")
	for q in [["q_rows", "{{rows}}"], ["q_account", "j.okoro"], ["q_dest", "{{exfil_host}}"], ["q_who", "3"]]:
		cs.apply({"type": "answer", "q": q[0], "text": MissionBuilder.fill(q[1], cs.vars)})
	cs.apply({"type": "file"})
	t.eq(cs.result["outcome"], "scrubbed", "unsupported findings after the wipe")


func test_m3_talking_to_the_press_leaks() -> void:
	var m := H.mission("m3_quiet_ward")
	var cs := _play(m, _steps(m, {JSON.stringify({"choose": ["press1", "pass_on"]}): {"choose": ["press1", "off_record"]}}))
	t.eq(cs.result["outcome"], "leak", "patients read it in the paper")
	t.eq(cs.result["rep"]["clients"], -2, "+1 for preserving, -3 for the leak")
	t.eq(cs.result["rep"]["press"], 1, "the reporter got her story")
	var quiet := _play(m, _steps(m, {JSON.stringify({"choose": ["press1", "pass_on"]}): {"choose": ["press1", "no_comment"]}}))
	t.eq(quiet.result["outcome"], "full", "no comment keeps the good ending")
	t.eq(quiet.result["rep"]["press"], 0, "but earns nothing with the press")


func test_m4_giving_up_the_source() -> void:
	var m := H.mission("m4_ink_and_source")
	var cs := _play(m, _steps(m, {JSON.stringify({"choose": ["owner1", "refuse"]}): {"choose": ["owner1", "give"]}}))
	t.eq(cs.result["outcome"], "exposed", "the source is burned")
	t.eq(cs.result["rep"]["press"], -3, "the press remembers")
	t.ok(cs.result["campaign_flags"].get("source_exposed", false), "carried into the campaign")
	t.ok(cs.message("petra2")["delivered"], "asking Petra gets her answer")


func test_m4_addon_deletes_its_log() -> void:
	var m := H.mission("m4_ink_and_source")
	var cs := CaseState.new(m, 2, {}, true)
	_wait(cs, 56)
	H.run(cs, "connect print-room")
	t.ok(not H.run(cs, "cat /opt/printassist/sent.log")["ok"], "sent.log removed at minute 55")
	t.ok(H.run(cs, "cat /opt/printassist/manifest.txt")["ok"], "the manifest stays")


func test_m5_consent_reinstall_and_endings() -> void:
	var m := H.mission("m5_zero_day")
	var cs := CaseState.new(m, 3, {}, true)
	var r := H.run(cs, "connect city-it-14")
	t.ok(not r["ok"] and "\n".join(r["lines"]).contains("consent"), "a City machine needs consent")
	t.ok(not H.run(cs, "connect vey-holdings")["ok"], "the company's servers stay closed")
	_wait(cs, 12)
	cs.apply({"type": "choose", "msg": "brandt1", "choice": "ask14"})
	t.ok(H.run(cs, "connect city-it-14")["ok"], "consent opens it")
	t.ok(H.run(cs, "cat /home/d.renner/drafts/to-m.txt")["ok"], "the note is there")
	_wait(cs, 75 - cs.clock + 1)
	H.run(cs, "connect city-it-14")
	t.ok(not H.run(cs, "cat /home/d.renner/drafts/to-m.txt")["ok"], "the reinstall wiped it")

	var to_city := {JSON.stringify({"choose": ["final1", "to_both"]}): {"choose": ["final1", "to_city"]}}
	var to_press := {JSON.stringify({"choose": ["final1", "to_both"]}): {"choose": ["final1", "to_press"]}}
	var trusted := {"rep": {"clients": 4, "city": 3, "press": 3}, "flags": {}, "rank": 2, "completed": {}}
	t.eq(_play(m, _steps(m), 5, trusted).result["outcome"], "zero_day", "both, trusted by both: Zero Day")
	t.eq(_play(m, _steps(m, to_city), 5, trusted).result["outcome"], "ledger_closes", "the City alone")
	var ally := {"rep": {"clients": 0, "city": 0, "press": 0}, "flags": {"courier_ally": true}, "rank": 1, "completed": {}}
	t.eq(_play(m, _steps(m, to_press), 5, ally).result["outcome"], "front_page", "the Courier, with an ally there")
	t.eq(_play(m, _steps(m), 5).result["outcome"], "buried", "nobody trusts the Desk enough")
	var sloppy := _steps(m, {
		JSON.stringify({"answer": ["q_buyer", "Vey Holdings"]}): null,
		JSON.stringify({"answer": ["q_true_time", "{{true_pay}}"]}): null,
	})
	t.eq(_play(m, sloppy, 5, trusted).result["outcome"], "loose_ends", "gaps lose the ending")
	var z := _play(m, _steps(m), 5, trusted)
	t.eq(z.result["ending"], "zero_day", "the outcome names the ending")


func test_deadline_files_the_report() -> void:
	var m := H.mission("m1_flour_invoice")
	var cs := CaseState.new(m, 1, {}, true)
	_wait(cs, 500)
	t.ok(cs.filed, "filed automatically at the deadline")
	t.ok(cs.result["timed_out"], "marked as timed out")
	t.ok("\n".join(cs.take_notices()).contains("deadline"), "the player is told")
	t.ok(not H.run(cs, "ls")["ok"], "a closed case refuses investigation commands")
	t.ok(H.run(cs, "evidence")["ok"], "but the case file can still be read")
