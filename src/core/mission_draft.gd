## The mission editor's model. The editor screen calls only these methods (and the editor round-trip
## test calls the same ones): build a mission, validate it (schema, a built-case check over several
## seeds, and the walkthrough if one is given), and export it as JSON for MissionStore to save.
class_name MissionDraft
extends RefCounted

const CHECK_SEEDS: PackedInt64Array = [1, 2, 3]

var data: Dictionary = {}


static func blank(id: String, title: String) -> MissionDraft:
	var d := MissionDraft.new()
	d.data = {
		"format": MissionSchema.FORMAT, "format_version": MissionSchema.VERSION,
		"id": id, "title": title, "client": "A client", "summary": "", "order": 500,
		"start_time": "2031-04-01 09:00", "deadline_minutes": 480,
		"vars": [], "hosts": [], "links": [], "messages": [], "events": [], "evidence": [], "questions": [],
		"outcomes": [], "tutorial": [], "walkthrough": [],
	}
	d.set_outcomes("Case closed", "The client has what they need.", 60, {"clients": 1}, "Case closed with gaps", "Some findings were wrong or unsupported.")
	return d


static func from_mission(m: Dictionary) -> MissionDraft:
	var d := MissionDraft.new()
	d.data = m.duplicate(true)
	return d


func set_field(key: String, value: Variant) -> void:
	data[key] = value


func _list(key: String) -> Array:
	if typeof(data.get(key)) != TYPE_ARRAY:
		data[key] = []
	return data[key]


func _find(key: String, id: String) -> int:
	var arr := _list(key)
	for i in arr.size():
		if typeof(arr[i]) == TYPE_DICTIONARY and str(arr[i].get("id", "")) == id:
			return i
	return -1


func host_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for h in _list("hosts"):
		out.append(str(h.get("id", "")))
	return out


func add_host(id: String, host_name: String, address: String, scope: String = "in", role: String = "", desc: String = "") -> String:
	if _find("hosts", id) >= 0:
		return "a host with id '%s' exists" % id
	_list("hosts").append({"id": id, "name": host_name, "address": address, "scope": scope, "role": role, "desc": desc, "files": []})
	return ""


func set_host_consent(id: String, consent_flag: String) -> String:
	var i := _find("hosts", id)
	if i < 0:
		return "no host '%s'" % id
	data["hosts"][i]["scope"] = "consent"
	data["hosts"][i]["consent_flag"] = consent_flag
	return ""


func remove_host(id: String) -> void:
	var i := _find("hosts", id)
	if i >= 0:
		data["hosts"].remove_at(i)


func files_of(host_id: String) -> Array:
	var i := _find("hosts", host_id)
	return [] if i < 0 else data["hosts"][i].get("files", [])


func add_file(host_id: String, path: String, text: String, owner: String = "root") -> String:
	var i := _find("hosts", host_id)
	if i < 0:
		return "no host '%s'" % host_id
	var files: Array = data["hosts"][i]["files"]
	for f in files:
		if f.get("path", "") == path:
			f["text"] = text
			f["owner"] = owner
			return ""
	files.append({"path": path, "text": text, "owner": owner})
	return ""


func remove_file(host_id: String, path: String) -> void:
	var i := _find("hosts", host_id)
	if i < 0:
		return
	var files: Array = data["hosts"][i]["files"]
	for k in files.size():
		if files[k].get("path", "") == path:
			files.remove_at(k)
			return


func add_message(id: String, from: String, subject: String, body: String, at: int = 0, channel: String = "mail", thread: String = "") -> String:
	if _find("messages", id) >= 0:
		return "a message with id '%s' exists" % id
	_list("messages").append({"id": id, "thread": thread if thread != "" else id, "channel": channel, "from": from,
		"subject": subject, "at": at, "body": body, "choices": []})
	return ""


func add_choice(msg_id: String, choice_id: String, label: String, reply: String, flag: String = "", rep_group: String = "", rep_delta: int = 0) -> String:
	var i := _find("messages", msg_id)
	if i < 0:
		return "no message '%s'" % msg_id
	var c := {"id": choice_id, "label": label, "reply": reply}
	if flag != "":
		c["set"] = {flag: true}
	if rep_group != "" and rep_delta != 0:
		c["rep"] = {rep_group: rep_delta}
	data["messages"][i]["choices"].append(c)
	return ""


func add_evidence(id: String, host: String, path: String, line_contains: String, label: String, kind: String = "other") -> String:
	if _find("evidence", id) >= 0:
		return "evidence '%s' exists" % id
	var e := {"id": id, "host": host, "path": path, "label": label, "kind": kind}
	if line_contains != "":
		e["line_contains"] = line_contains
	_list("evidence").append(e)
	return ""


func add_question(id: String, prompt: String, kind: String, answer: String, options: Array = [], evidence: Array = [], points: int = 10, fatal: bool = false) -> String:
	if _find("questions", id) >= 0:
		return "question '%s' exists" % id
	var q := {"id": id, "prompt": prompt, "kind": kind, "answer": [answer], "points": points, "fatal": fatal, "evidence": evidence.duplicate()}
	if kind == "choice":
		q["options"] = options.duplicate()
	_list("questions").append(q)
	return ""


## Three outcomes: a wrongful accusation fails, a good score solves, anything else closes with gaps.
func set_outcomes(solved_title: String, solved_text: String, solved_xp: int, solved_rep: Dictionary, partial_title: String, partial_text: String) -> void:
	data["outcomes"] = [
		{"id": "wrongful", "when": {"wrongful": true}, "title": "Wrongful accusation", "stamp": "FAILED", "failed": true,
			"text": "The report named the wrong person. The client stops the engagement.", "rep": {"clients": -2}, "xp": 0},
		{"id": "solved", "when": {"score_at_least": 70}, "title": solved_title, "stamp": "SOLVED", "text": solved_text,
			"rep": solved_rep.duplicate(), "xp": solved_xp},
		{"id": "partial", "title": partial_title, "stamp": "CLOSED", "text": partial_text, "rep": {}, "xp": solved_xp / 2},
	]


func add_step(step: Dictionary) -> void:
	_list("walkthrough").append(step.duplicate(true))


func to_json() -> String:
	return JSON.stringify(data, "  ", false)


## Full validation. Returns {"ok", "errors": PackedStringArray, "mission": Dictionary}.
func validate() -> Dictionary:
	var v := MissionSchema.validate(data)
	if not v["ok"]:
		return v
	var errs := PackedStringArray()
	for s in CHECK_SEEDS:
		errs.append_array(build_check(v["mission"], s))
		if not errs.is_empty():
			break
	if errs.is_empty() and not (v["mission"].get("walkthrough", []) as Array).is_empty():
		for s in CHECK_SEEDS:
			var p := playtest(v["mission"], s)
			if not p["ok"]:
				for e in p["errors"]:
					errs.append("walkthrough (seed %d): %s" % [s, e])
				break
	return {"ok": errs.is_empty(), "errors": errs, "mission": v["mission"] if errs.is_empty() else {}}


## Builds the case and checks what the schema cannot: evidence lines exist after templates and noise,
## and answers are filled and match their options.
static func build_check(m: Dictionary, case_seed: int) -> PackedStringArray:
	var errs := PackedStringArray()
	var cs := CaseState.new(m, case_seed, {}, true)
	var created := {}
	for e in m.get("events", []):
		for a in e.get("do", []):
			if a.has("add_file"):
				created[str(a["add_file"]["host"]) + ":" + str(a["add_file"]["path"])] = true
	for d in cs.evidence_defs:
		var fs: VirtualFS = cs.hosts[d["host"]]
		var i := fs.lookup(d["path"])
		if i < 0:
			if not created.has(str(d["host"]) + ":" + str(d["path"])):
				errs.append("evidence '%s': %s is missing on %s" % [d["id"], d["path"], d["host"]])
			continue
		var needle := str(d.get("line_contains", ""))
		if needle != "" and not fs.text_of(i).contains(needle):
			errs.append("evidence '%s': no line of %s contains '%s'" % [d["id"], d["path"], needle])
		if needle.contains("{{"):
			errs.append("evidence '%s': unresolved template in '%s'" % [d["id"], needle])
	for q in cs.questions:
		for a in q.get("answer", []):
			if str(a).contains("{{"):
				errs.append("question '%s': unresolved template in the answer" % q["id"])
			elif q["kind"] == "choice" and not (q.get("options", []) as Array).has(a):
				errs.append("question '%s': the answer is not one of the options" % q["id"])
	for hid in cs.host_order:
		if str(cs.host_info[hid]["address"]) != "local" and not MissionSchema.is_doc_address(str(cs.host_info[hid]["address"])):
			errs.append("host '%s': the address is not in a documentation range after templates" % hid)
	return errs


## Plays the mission's walkthrough on a fresh practice case. Returns Walkthrough.run's result.
static func playtest(m: Dictionary, case_seed: int) -> Dictionary:
	var cs := CaseState.new(m, case_seed, {}, true)
	return Walkthrough.run(cs.apply, cs, m.get("walkthrough", []))
