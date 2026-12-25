## Autoplay: the game played through its own Session the way the UI drives it. The first case is
## solved with typed commands; then whole campaigns are played to their endings along two routes.
extends RefCounted

const H := preload("res://tests/helpers.gd")

var t


## Plays one offered case with its walkthrough (steps swapped by JSON text). Returns the result.
func _play(s: Session, id: String, swap: Dictionary = {}) -> Dictionary:
	if not t.eq(s.start_case(id), "", "offered: " + id):
		return {}
	var r := Walkthrough.run(s.act, s.case, H.steps(s.case.mission, swap))
	t.ok(r["ok"], "%s: %s" % [id, "; ".join(r["errors"])])
	var res := s.last_result.duplicate(true)
	res["deltas"] = s.last_deltas.duplicate(true)
	s.close_case()
	return res


func test_autoplay_solves_the_first_case_with_typed_commands() -> void:
	var s := Session.new(H.bundled())
	s.new_campaign(31)
	t.eq(s.start_case("m1_flour_invoice"), "", "the first case opens")
	var cs := s.case
	var typed := 0
	var transcript := PackedStringArray()
	for step in H.steps(cs.mission):
		if step.has("cmd") or step.has("tag_grep"):
			typed += 1
		var before := cs.history.size()
		var prompt := Shell.prompt(cs)
		var err := Walkthrough.step(s.act, cs, step)
		t.eq(err, "", "step " + JSON.stringify(step))
		for i in range(before, cs.history.size()):
			transcript.append(prompt + " " + cs.history[i])
	t.ok(typed >= 12, "%d command steps typed" % typed)
	t.ok(cs.filed, "the report is filed")
	t.eq(s.last_result["outcome"], "recovered", "best outcome")
	t.eq(s.last_result["score"], 100, "every answer right and supported")
	t.ok(s.campaign.completed.has("m1_flour_invoice"), "recorded in the campaign")
	t.note("typed %d commands, case clock %d min, xp %d" % [cs.history.size(), cs.clock, s.campaign.xp])
	t.note("first commands: " + " | ".join(transcript.slice(0, 6)))


func test_full_campaign_reaches_zero_day() -> void:
	var s := Session.new(H.bundled())
	s.new_campaign(2031)
	var ranks := PackedStringArray()
	for id in ["m1_flour_invoice", "m2_low_tide", "m3_quiet_ward", "m4_ink_and_source"]:
		var res := _play(s, id)
		t.ok(not res.get("failed", true), id + " solved")
		ranks.append(s.campaign.rank_name())
	var fin := _play(s, "m5_zero_day")
	t.eq(fin.get("outcome"), "zero_day", "the best ending")
	t.eq(s.campaign.ending, "zero_day", "the campaign ends")
	t.eq(s.campaign.rank_name(), "Lead Examiner", "top rank at the end")
	t.ok(ranks[0] == "Trainee" and ranks[1] == "Examiner", "ranks rise case by case: " + ", ".join(ranks))
	t.ok(s.campaign.flags.get("courier_ally", false) and s.campaign.flags.get("meridian_seen", false), "story flags carried")
	for o in s.offers():
		t.ok(not o["available"], o["id"] + " no longer offered")
	t.note("route A ranks: %s; rep %s; xp %d" % [", ".join(ranks), JSON.stringify(s.campaign.rep), s.campaign.xp])


func test_campaign_without_the_courier_ends_differently() -> void:
	var s := Session.new(H.bundled())
	s.new_campaign(4)
	_play(s, "m1_flour_invoice")
	_play(s, "m3_quiet_ward", {JSON.stringify({"choose": ["press1", "pass_on"]}): {"choose": ["press1", "no_comment"]}})
	t.ok(not s.offers()[3]["available"], "the Courier case is never offered")
	_play(s, "m2_low_tide")
	var fin := _play(s, "m5_zero_day")
	t.eq(fin.get("outcome"), "ledger_closes", "trusted by the City only")
	t.eq(s.campaign.ending, "ledger_closes", "a different ending")


func test_two_wrongful_reports_end_the_career() -> void:
	var s := Session.new(H.bundled())
	s.new_campaign(9)
	var res := _play(s, "m1_flour_invoice", {JSON.stringify({"answer": ["q_who", "1"]}): {"answer": ["q_who", "2"]}})
	t.ok(res.get("failed", false), "a wrongful report fails the case")
	t.eq(int(res["deltas"]["rep"]["clients"]), -1, "clients lose trust (+1 for the bank call, -2 for the outcome)")
	t.eq(s.campaign.ending, "", "one failure is survivable")
	_play(s, "m2_low_tide", {JSON.stringify({"answer": ["q_who", "Iker Baptiste"]}): {"answer": ["q_who", "Noor Haddad"]}})
	t.eq(s.campaign.ending, "dismissed", "a second one ends the campaign")
