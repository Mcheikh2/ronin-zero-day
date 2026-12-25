## Determinism: a case is a pure function of (mission, seed, actions). The same seed builds the same
## case; replaying an action log reproduces the state; saving and reloading at any point continues
## identically; and the simulation never reads the wall clock or an unseeded random source.
extends RefCounted

const H := preload("res://tests/helpers.gd")

var t


func _fingerprint(cs: CaseState) -> String:
	var hashes := {}
	for hid in cs.host_order:
		hashes[hid] = (cs.hosts[hid] as VirtualFS).content_hash()
	return TextUtil.canonical_json({"vars": cs.vars, "hosts": hashes, "state": cs.state_hash()})


func test_same_seed_same_case() -> void:
	for m in H.bundled():
		var a := CaseState.new(m, 123456789, {}, true)
		var b := CaseState.new(m, 123456789, {}, true)
		t.eq(_fingerprint(a), _fingerprint(b), m["id"] + ": same seed, same case")


func test_different_seeds_change_the_case() -> void:
	for m in H.bundled():
		var seen := {}
		for s in 6:
			seen[_fingerprint(CaseState.new(m, s + 1, {}, true))] = true
		t.ok(seen.size() >= 5, "%s: 6 seeds give %d different cases" % [m["id"], seen.size()])


func test_replaying_the_log_reproduces_the_state() -> void:
	for m in H.bundled():
		var a := CaseState.new(m, 99, {}, true)
		Walkthrough.run(a.apply, a, H.steps(m))
		var b := CaseState.new(m, 99, {}, true)
		t.eq(b.replay(a.action_log), "", m["id"] + " replays")
		t.eq(b.state_hash(), a.state_hash(), m["id"] + ": replay gives the same state")
		t.eq(b.result.get("outcome"), a.result.get("outcome"), m["id"] + ": and the same outcome")


func test_save_and_reload_at_every_step_continues_identically() -> void:
	for id in ["m2_low_tide", "m4_ink_and_source"]:
		var plain := Session.new(H.bundled())
		plain.new_campaign(2024)
		var hopped := Session.new(H.bundled())
		hopped.new_campaign(2024)
		var m := H.mission(id)
		plain.start_case(id, true)
		hopped.start_case(id, true)
		var steps := H.steps(m)
		for i in steps.size():
			var e1 := Walkthrough.step(plain.act, plain.case, steps[i])
			var e2 := Walkthrough.step(hopped.act, hopped.case, steps[i])
			t.eq(e2, e1, "%s step %d behaves the same" % [id, i + 1])
			if not hopped.case.filed:
				var text := SaveStore.encode(hopped.to_save(), "x")
				var dec := SaveStore.decode(text)
				var fresh := Session.new(H.bundled())
				var err := fresh.load_save(dec["payload"])
				if not t.eq(err, "", "%s reload after step %d" % [id, i + 1]):
					return
				hopped = fresh
			t.eq(hopped.case.state_hash(), plain.case.state_hash(), "%s identical after step %d" % [id, i + 1])
		t.eq(hopped.case.result.get("outcome"), plain.case.result.get("outcome"), id + ": same outcome")


func test_campaign_seed_reproduces_a_whole_case() -> void:
	var outs := []
	for k in 2:
		var s := Session.new(H.bundled())
		s.new_campaign(777)
		s.start_case("m3_quiet_ward", true)
		Walkthrough.run(s.act, s.case, H.steps(s.case.mission))
		outs.append([s.case.state_hash(), s.case.vars.duplicate(), s.last_result.get("xp")])
	t.eq(outs[0][0], outs[1][0], "same campaign seed, same final state")
	t.eq(TextUtil.canonical_json(outs[0][1]), TextUtil.canonical_json(outs[1][1]), "same variables")


func test_simulation_uses_no_clock_or_unseeded_randomness() -> void:
	var banned := ["randi()", "randf()", "randomize()", "randi_range(", "randf_range(", "Time.", "OS.get_ticks", "OS.get_unix_time", "get_datetime"]
	var allowed_rng_calls := ["rng.randi_range("]
	for f in DirAccess.get_files_at("res://src/core"):
		if f.get_extension() != "gd":
			continue
		var text := FileAccess.get_file_as_string("res://src/core/" + f)
		for line in text.split("\n"):
			var code := line.get_slice("#", 0)
			for b in banned:
				if not code.contains(b):
					continue
				var seeded := false
				if b == "randi_range(" or b == "randf_range(":
					for a in allowed_rng_calls:
						if code.contains(a):
							seeded = true
				if not seeded:
					t.fail("%s uses '%s' outside a seeded generator: %s" % [f, b, line.strip_edges()])
	t.ok(true, "core scripts checked")
