## Progression: ranks, reputation, which cases are offered, case seeds, failures and endings.
extends RefCounted

const H := preload("res://tests/helpers.gd")

var t


func _session(campaign_seed: int = 11) -> Session:
	var s := Session.new(H.bundled())
	s.new_campaign(campaign_seed)
	return s


func _offer(s: Session, id: String) -> Dictionary:
	for o in s.offers():
		if o["id"] == id:
			return o
	return {}


## Plays a bundled mission through the session with its walkthrough (minus the expectation).
func _solve(s: Session, id: String, swap: Dictionary = {}) -> Dictionary:
	var err := s.start_case(id)
	if not t.eq(err, "", "start " + id):
		return {}
	var steps: Array = []
	for st in s.case.mission["walkthrough"]:
		if st.has("expect"):
			continue
		var k := JSON.stringify(st)
		steps.append(swap.get(k, st))
	var r := Walkthrough.run(s.act, s.case, steps)
	t.ok(r["ok"], "%s solved: %s" % [id, "; ".join(r["errors"])])
	var res := s.last_result
	s.close_case()
	return res


func test_ranks() -> void:
	var c := Campaign.new(1)
	t.eq(c.rank_name(), "Trainee", "start as a trainee")
	t.eq(c.next_rank_xp(), 80, "next rank at 80")
	c.xp = 80
	t.eq(c.rank_name(), "Examiner", "80 xp")
	c.xp = 359
	t.eq(c.rank(), 2, "Senior Examiner below 360")
	c.xp = 360
	t.eq(c.rank_name(), "Lead Examiner", "top rank")
	t.eq(c.next_rank_xp(), -1, "no rank above")


func test_first_offers() -> void:
	var s := _session()
	t.ok(_offer(s, "m1_flour_invoice")["available"], "the first case is open")
	for id in ["m2_low_tide", "m3_quiet_ward", "m4_ink_and_source", "m5_zero_day"]:
		t.ok(not _offer(s, id)["available"], id + " is locked at the start")
	t.ok(_offer(s, "m2_low_tide")["reason"].contains("The Flour Invoice"), "the reason names the case to close first")
	t.ok(_offer(s, "m4_ink_and_source")["reason"].contains("Press standing"), "the Courier case needs press standing")
	t.ok(_offer(s, "m5_zero_day")["reason"].contains("rank Examiner"), "the finale needs a rank")
	t.ok(s.start_case("m2_low_tide") != "", "a locked case cannot be started")


func test_reputation_gates_the_courier_case() -> void:
	var s := _session()
	_solve(s, "m1_flour_invoice")
	t.ok(_offer(s, "m2_low_tide")["available"] and _offer(s, "m3_quiet_ward")["available"], "two cases open after the first")
	t.ok(_offer(s, "m1_flour_invoice")["done"], "the first is closed")
	var no_press := {JSON.stringify({"choose": ["press1", "pass_on"]}): {"choose": ["press1", "no_comment"]}}
	_solve(s, "m3_quiet_ward", no_press)
	t.eq(s.campaign.rep["press"], 0, "no standing with the press")
	t.ok(not _offer(s, "m4_ink_and_source")["available"], "the Courier does not call")
	var s2 := _session()
	_solve(s2, "m1_flour_invoice")
	_solve(s2, "m3_quiet_ward")
	t.eq(s2.campaign.rep["press"], 1, "a fair answer to the reporter")
	t.ok(_offer(s2, "m4_ink_and_source")["available"], "the Courier asks for the Desk")


func test_results_update_the_campaign() -> void:
	var s := _session()
	var res := _solve(s, "m1_flour_invoice")
	t.eq(res["outcome"], "recovered", "best outcome")
	t.eq(s.last_deltas["rep"]["clients"], 3, "debrief shows +3 clients")
	t.eq(s.campaign.xp, int(res["xp"]), "xp added")
	t.eq(s.campaign.completed["m1_flour_invoice"]["stamp"], "SOLVED", "closed with its stamp")
	t.eq(s.campaign.cases_played, 1, "one case played")


func test_practice_cases_change_nothing() -> void:
	var s := _session()
	t.eq(s.start_case("m3_quiet_ward", true), "", "any bundled case can be practised")
	Walkthrough.run(s.act, s.case, s.case.mission["walkthrough"])
	t.ok(s.last_deltas.get("practice", false), "marked as practice")
	t.eq(s.campaign.xp, 0, "no xp")
	t.eq(s.campaign.completed.size(), 0, "nothing completed")


func test_two_failures_dismiss_the_analyst() -> void:
	var c := Campaign.new(2)
	var m := {"id": "a"}
	c.apply_result(m, {"failed": true, "rep": {"clients": -2}, "stamp": "FAILED"})
	t.eq(c.ending, "", "one failure is survivable")
	c.apply_result({"id": "b"}, {"failed": true, "stamp": "FAILED"})
	t.eq(c.ending, "dismissed", "two failures end the campaign")
	t.eq(c.availability({"id": "c"}, [])["reason"], "the campaign is over", "nothing more is offered")


func test_final_case_sets_the_ending_and_reputation_is_clamped() -> void:
	var c := Campaign.new(3)
	c.apply_result({"id": "x", "final": true}, {"ending": "zero_day", "rep": {"city": 5}, "xp": 150, "stamp": "SOLVED"})
	t.eq(c.ending, "zero_day", "ending from the outcome")
	var d := Campaign.new(4)
	for i in 10:
		d.apply_result({"id": "r%d" % i}, {"rep": {"press": 5}})
	t.eq(d.rep["press"], Campaign.REP_LIMIT, "reputation is clamped")


func test_case_seeds_are_reproducible() -> void:
	var a := Campaign.new(99)
	var b := Campaign.new(99)
	t.eq(a.case_seed_for("m1_flour_invoice"), b.case_seed_for("m1_flour_invoice"), "same campaign seed, same case")
	t.ok(a.case_seed_for("m1_flour_invoice") != a.case_seed_for("m2_low_tide"), "missions differ")
	t.ok(a.case_seed_for("m1_flour_invoice") != Campaign.new(100).case_seed_for("m1_flour_invoice"), "campaign seeds differ")
	var before := a.case_seed_for("m1_flour_invoice")
	a.cases_played += 1
	t.ok(a.case_seed_for("m1_flour_invoice") != before, "a replay gets a new case")


func test_campaign_dict_round_trip_and_refusals() -> void:
	var s := _session(5)
	_solve(s, "m1_flour_invoice")
	var d := s.campaign.to_dict()
	var back := Campaign.from_dict(TextUtil.parse_json(JSON.stringify(TextUtil.normalize(d)))["data"])
	t.ok(back["ok"], "round trip through JSON")
	if back["ok"]:
		t.eq(TextUtil.canonical_json(back["campaign"].to_dict()), TextUtil.canonical_json(d), "identical")
	var cases := {
		"rep as text": {"rep": "high"},
		"negative xp": {"xp": -5},
		"rep out of range": {"rep": {"clients": 99, "city": 0, "press": 0}},
		"flag not bool": {"flags": {"x": 1}},
		"completed malformed": {"completed": {"m1": {"outcome": 3}}},
		"failed count huge": {"failed_count": 1000},
		"missing seed": {"seed": null},
	}
	for name in cases:
		var bad: Dictionary = TextUtil.normalize(d).duplicate(true)
		for k in cases[name]:
			if cases[name][k] == null:
				bad.erase(k)
			else:
				bad[k] = cases[name][k]
		t.ok(not Campaign.from_dict(bad)["ok"], "refused: " + name)


func test_user_missions_are_practice_only() -> void:
	var m := H.fixture()
	var s := Session.new(H.bundled(), [m])
	s.new_campaign(1)
	t.ok(s.start_case("fixture", false, "user") != "", "a user mission cannot change the campaign")
	t.eq(s.start_case("fixture", true, "user"), "", "but it can be played as practice")
