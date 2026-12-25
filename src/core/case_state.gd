## One live investigation. A case is a pure function of (mission, seed, action log): every change goes
## through apply(), which records the action so that a save can rebuild the case by replaying it.
##
## Actions: {"type": "cmd", "line": String} · {"type": "read", "msg": id} · {"type": "choose", "msg": id,
## "choice": id} · {"type": "answer", "q": id, "text": String} · {"type": "review"} · {"type": "file"}
class_name CaseState
extends RefCounted

const HOME := "quire"
const HOME_DIR := "/home/analyst"
const MAX_TAGS := 60
const MAX_NOTES := 100
const MAX_REVIEWS := 2
const REVIEW_MINUTES := 30
const READ_MINUTES := 1
const MAX_ACTIONS := 5000

var mission: Dictionary = {}
var mission_id: String = ""
var case_seed: int = 0
var practice: bool = false
var vars: Dictionary = {}
var hosts: Dictionary = {}            ## host id -> VirtualFS
var host_order := PackedStringArray()  ## host ids, home first
var host_info: Dictionary = {}        ## host id -> {name, address, scope, consent_flag, role, desc}
var links: Array = []
var start_unix: int = 0
var deadline: int = 480
var clock: int = 0                    ## case minutes since the start
var current_host: String = HOME
var cwd: String = HOME_DIR
var flags: Dictionary = {}
var messages: Array = []              ## resolved messages with state: delivered, seq, at_clock, read, chosen
var events: Array = []
var evidence_defs: Array = []
var questions: Array = []
var outcomes: Array = []
var tutorial: Array = []
var tags: Array = []                  ## {n, host, path, line, text, sha256, at, evidence}
var evidence_found: Dictionary = {}   ## evidence id -> tag number
var notes := PackedStringArray()
var answers: Dictionary = {}
var reviews: int = 0
var filed: bool = false
var result: Dictionary = {}
var choice_rep: Dictionary = {"clients": 0, "city": 0, "press": 0}
var action_log: Array = []
var history := PackedStringArray()
var cmd_used: Dictionary = {}
var notices := PackedStringArray()    ## system notices for the UI (drained with take_notices)
var campaign_ctx: Dictionary = {}
var _shell := Shell.new()
var _msg_seq: int = 0


func _init(p_mission: Dictionary, p_seed: int, p_campaign_ctx: Dictionary = {}, p_practice: bool = false) -> void:
	mission = p_mission
	mission_id = str(p_mission.get("id", ""))
	case_seed = p_seed
	campaign_ctx = p_campaign_ctx
	practice = p_practice
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	vars = MissionBuilder.resolve_vars(mission, rng)
	start_unix = maxi(TextUtil.parse_time(MissionBuilder.fill(str(mission.get("start_time", "2031-03-12 08:00")), vars)), 0)
	deadline = int(mission.get("deadline_minutes", 480))
	_build_home()
	for h in mission.get("hosts", []):
		var hid := str(h["id"])
		hosts[hid] = MissionBuilder.build_host(h, vars, rng, start_unix)
		host_order.append(hid)
		host_info[hid] = {
			"name": str(h["name"]), "address": MissionBuilder.fill(str(h["address"]), vars),
			"scope": str(h["scope"]), "consent_flag": str(h.get("consent_flag", "")),
			"role": MissionBuilder.fill(str(h.get("role", "")), vars), "desc": MissionBuilder.fill(str(h.get("desc", "")), vars),
		}
	links = mission.get("links", []).duplicate(true)
	for m in mission.get("messages", []):
		var msg: Dictionary = MissionBuilder.fill_deep(m, vars)
		msg["channel"] = str(msg.get("channel", "mail"))
		msg["delivered"] = false
		msg["seq"] = -1
		msg["at_clock"] = -1
		msg["read"] = false
		msg["chosen"] = ""
		msg["reply_of"] = ""
		messages.append(msg)
	for e in mission.get("events", []):
		var ev: Dictionary = MissionBuilder.fill_deep(e, vars)
		ev["fired"] = false
		events.append(ev)
	evidence_defs = MissionBuilder.fill_deep(mission.get("evidence", []), vars)
	questions = MissionBuilder.fill_deep(mission.get("questions", []), vars)
	outcomes = MissionBuilder.fill_deep(mission.get("outcomes", []), vars)
	tutorial = MissionBuilder.fill_deep(mission.get("tutorial", []), vars)
	_advance(0)


func _build_home() -> void:
	var fs := VirtualFS.new(HOME)
	var t := start_unix - 86400
	var title := str(mission.get("title", ""))
	fs.write_file("/etc/motd", "QUIRE/OS 4.2  e-paper forensic workstation\nEvidence hosts open read-only. Writes are blocked outside /home/analyst.\nType 'help' for commands, 'net' for the case network.", "root", t)
	fs.write_file(HOME_DIR + "/README.txt", "\n".join(PackedStringArray([
		"Case: " + title,
		"Client: " + str(mission.get("client", "")),
		"",
		"Your workstation keeps your notes and scratch files here.",
		"Evidence hosts are opened with 'connect <host>' and are read-only.",
		"Tag what proves a point with 'tag <file>:<line>' (line numbers: 'grep -n' or 'cat -n').",
		"Answer the case questions with the Report sheet (Ctrl+R) or 'report'.",
	])), "analyst", t)
	fs.mkdirs(HOME_DIR + "/scratch", "analyst", t)
	fs.write_file("/usr/share/guide/volatility.txt", "\n".join(PackedStringArray([
		"ORDER OF VOLATILITY",
		"Collect the evidence that disappears first: live sessions and memory before logs,",
		"logs before disks, disks before backups. A reboot or a rotation can erase a session list.",
		"Tagging a line copies it into your case file with its hash and the time.",
	])), "root", t)
	fs.write_file("/usr/share/guide/custody.txt", "\n".join(PackedStringArray([
		"CHAIN OF CUSTODY",
		"Every tagged item records who took it, from where, when, and the SHA-256 of the file.",
		"If a file's hash changes after it was recorded, someone altered it. 'hash <file>' shows it.",
	])), "root", t)
	fs.write_file("/usr/share/guide/scope.txt", "\n".join(PackedStringArray([
		"SCOPE AND CONSENT",
		"You may open only the hosts the client put in scope. A host marked 'consent' opens after its",
		"owner agrees in writing. Hosts marked 'out' stay closed: evidence taken from them is worthless",
		"and the attempt would break the engagement.",
	])), "root", t)
	fs.write_file("/usr/share/guide/attribution.txt", "\n".join(PackedStringArray([
		"ATTRIBUTION",
		"An account name is not a person. Shared accounts, lost cards and stolen passwords all put",
		"actions under someone else's name. Name a person only when independent records agree.",
	])), "root", t)
	hosts[HOME] = fs
	host_order.append(HOME)
	host_info[HOME] = {"name": HOME, "address": "local", "scope": "home", "consent_flag": "", "role": "your workstation", "desc": "QUIRE e-paper forensic workstation"}


# --- Actions ------------------------------------------------------------------------------------

## The single entry point for every change. Returns {"ok": bool, "lines": PackedStringArray,
## "styles": PackedByteArray, "error": String, "clear": bool}.
func apply(action: Dictionary) -> Dictionary:
	if action_log.size() >= MAX_ACTIONS:
		return _fail("this case has reached its action limit")
	var t := str(action.get("type", ""))
	var r: Dictionary
	match t:
		"cmd":
			var line := TextUtil.sanitize(str(action.get("line", "")), false)
			if filed and not _closed_command_ok(line):
				return _fail("this case is closed: start a new case from the Cases sheet")
			r = _shell.run(self, line)
			history.append(line)
			if history.size() > 200:
				history.remove_at(0)
			action_log.append({"type": "cmd", "line": line})
		"read":
			r = do_read(str(action.get("msg", "")))
		"choose":
			r = do_choose(str(action.get("msg", "")), str(action.get("choice", "")))
		"answer":
			r = do_answer(str(action.get("q", "")), str(action.get("text", "")))
		"review":
			r = do_review()
		"file":
			r = do_file()
		_:
			return _fail("unknown action")
	if t != "cmd" and r.get("ok", false):
		action_log.append(action.duplicate(true))
	_advance(int(r.get("minutes", 0)))
	return r


func _closed_command_ok(line: String) -> bool:
	var first := line.strip_edges().get_slice(" ", 0)
	return first in ["help", "clear", "history", "report", "evidence", "timeline", "notes", "whoami", "date", "pwd"]


func replay(actions: Array) -> String:
	for a in actions:
		if typeof(a) != TYPE_DICTIONARY:
			return "an action in the save is not an object"
		apply(a)
	return ""


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg, "lines": PackedStringArray([msg]), "styles": PackedByteArray([2]), "minutes": 0}


static func _ok(lines: PackedStringArray = PackedStringArray(), minutes: int = 0) -> Dictionary:
	var styles := PackedByteArray()
	styles.resize(lines.size())
	return {"ok": true, "error": "", "lines": lines, "styles": styles, "minutes": minutes}


# --- Clock, messages and events -------------------------------------------------------------------

func _advance(minutes: int) -> void:
	if filed:
		return
	clock += maxi(minutes, 0)
	var guard := 0
	var changed := true
	while changed and guard < 20:
		changed = false
		guard += 1
		for e in events:
			if not e["fired"] and int(e.get("at", 0)) <= clock and Conditions.holds(e.get("when"), cond_ctx()):
				_fire(e)
				changed = true
		for m in messages:
			if not m["delivered"] and m["reply_of"] == "" and int(m.get("at", 0)) <= clock and Conditions.holds(m.get("when"), cond_ctx()):
				_deliver(m)
				changed = true
	for hid in host_order:
		var vfs: VirtualFS = hosts[hid]
		for p in vfs.expire(clock):
			notices.append("%s: %s is gone (volatile)" % [host_info[hid]["name"], p])
	if clock >= deadline and not filed:
		notices.append("The client's deadline has passed: the report is filed as it stands.")
		_file_now(true)


func _deliver(m: Dictionary) -> void:
	m["delivered"] = true
	m["seq"] = _msg_seq
	m["at_clock"] = clock
	_msg_seq += 1
	notices.append("new %s from %s" % [m["channel"], m["from"]])


func _fire(e: Dictionary) -> void:
	e["fired"] = true
	for a in e.get("do", []):
		if a.has("add_file"):
			var s: Dictionary = a["add_file"]
			var fs: VirtualFS = hosts.get(str(s["host"]))
			if fs != null:
				fs.write_file(str(s["path"]), str(s.get("text", "")), str(s.get("owner", "root")), now_unix())
		elif a.has("delete_file"):
			var s2: Dictionary = a["delete_file"]
			var fs2: VirtualFS = hosts.get(str(s2["host"]))
			if fs2 != null:
				fs2.remove(str(s2["path"]))
		elif a.has("set_flag"):
			flags[str(a["set_flag"]["name"])] = a["set_flag"].get("value", true)
		elif a.has("notice"):
			notices.append(str(a["notice"]))


func now_unix() -> int:
	return start_unix + clock * 60


func take_notices() -> PackedStringArray:
	var out := notices
	notices = PackedStringArray()
	return out


func cond_ctx(extra: Dictionary = {}) -> Dictionary:
	var choices: Dictionary = {}
	var read: Dictionary = {}
	for m in messages:
		if m["chosen"] != "":
			choices[m["id"]] = m["chosen"]
		if m["read"]:
			read[m["id"]] = true
	var ctx := {
		"flags": flags, "evidence": evidence_found, "choices": choices, "read": read, "cmd_used": cmd_used,
		"clock": clock, "campaign_flags": campaign_ctx.get("flags", {}), "rep": campaign_ctx.get("rep", {}),
		"rank": campaign_ctx.get("rank", 0), "completed": campaign_ctx.get("completed", {}),
	}
	ctx.merge(extra, true)
	return ctx


## Delivered messages and replies, in delivery order.
func inbox() -> Array:
	var out: Array = []
	for m in messages:
		if m["delivered"]:
			out.append(m)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["seq"]) < int(b["seq"]))
	return out


func message(id: String) -> Dictionary:
	for m in messages:
		if m["id"] == id:
			return m
	return {}


func unread_count() -> int:
	var n := 0
	for m in messages:
		if m["delivered"] and not m["read"]:
			n += 1
	return n


func pending_choice_count() -> int:
	var n := 0
	for m in messages:
		if m["delivered"] and m["chosen"] == "" and not m.get("choices", []).is_empty():
			n += 1
	return n


func do_read(id: String) -> Dictionary:
	var m := message(id)
	if m.is_empty() or not m["delivered"]:
		return _fail("no such message")
	var minutes := 0 if m["read"] else READ_MINUTES
	m["read"] = true
	return _ok(PackedStringArray(), minutes)


func do_choose(id: String, choice_id: String) -> Dictionary:
	var m := message(id)
	if m.is_empty() or not m["delivered"]:
		return _fail("no such message")
	if m["chosen"] != "":
		return _fail("you already answered this message")
	var choice: Dictionary = {}
	for c in m.get("choices", []):
		if c["id"] == choice_id:
			choice = c
	if choice.is_empty():
		return _fail("that reply is not one of the options")
	m["chosen"] = choice_id
	m["read"] = true
	for k in choice.get("set", {}):
		flags[k] = choice["set"][k]
	for g in choice.get("rep", {}):
		choice_rep[g] = int(choice_rep.get(g, 0)) + int(choice["rep"][g])
	var reply := {
		"id": id + "__reply", "thread": m["thread"], "channel": m["channel"], "from": "You",
		"subject": "Re: " + str(m.get("subject", "")), "body": str(choice.get("reply", choice["label"])),
		"delivered": false, "seq": -1, "at_clock": -1, "read": true, "chosen": "", "reply_of": id, "choices": [],
	}
	messages.append(reply)
	_deliver(reply)
	notices.remove_at(notices.size() - 1)
	return _ok(PackedStringArray(["reply sent: " + str(choice["label"])]), int(choice.get("minutes", 2)))


# --- Hosts --------------------------------------------------------------------------------------

func fs() -> VirtualFS:
	return hosts[current_host]


func find_host(name_or_addr: String) -> String:
	var key := name_or_addr.strip_edges().to_lower()
	for hid in host_order:
		var info: Dictionary = host_info[hid]
		if hid == key or info["name"] == key or info["address"] == key:
			return hid
	return ""


func host_open(hid: String) -> bool:
	var info: Dictionary = host_info[hid]
	match str(info["scope"]):
		"home", "in":
			return true
		"consent":
			return bool(flags.get(info["consent_flag"], false))
	return false


func home_path() -> String:
	return HOME_DIR if current_host == HOME else "/"


# --- Evidence ------------------------------------------------------------------------------------

## Tags a file (line 0) or one line of it on the current host. Returns {"ok", "tag", "error"}.
func tag(path: String, line: int) -> Dictionary:
	var vfs := fs()
	var i := vfs.lookup(path)
	if not vfs.is_file(i):
		return {"ok": false, "error": "no such file: " + path}
	var text := vfs.text_of(i)
	var lines := text.split("\n")
	var line_text := ""
	if line > 0:
		if line > lines.size():
			return {"ok": false, "error": "%s has only %d lines" % [path, lines.size()]}
		line_text = lines[line - 1]
	for t in tags:
		if t["host"] == current_host and t["path"] == path and int(t["line"]) == line:
			return {"ok": false, "error": "already tagged as E%d" % t["n"]}
	if tags.size() >= MAX_TAGS:
		return {"ok": false, "error": "the case file is full (%d items): untag something first" % MAX_TAGS}
	var matched := ""
	for d in evidence_defs:
		if d["host"] != current_host or d["path"] != path or evidence_found.has(d["id"]):
			continue
		var needle := str(d.get("line_contains", ""))
		if needle == "" or (line > 0 and line_text.contains(needle)):
			matched = d["id"]
			break
	var n := 1
	for t in tags:
		n = maxi(n, int(t["n"]) + 1)
	var entry := {
		"n": n, "host": current_host, "path": path, "line": line,
		"text": line_text if line > 0 else "(whole file, %d lines)" % lines.size(),
		"sha256": text.sha256_text(), "at": clock, "evidence": matched,
	}
	tags.append(entry)
	if matched != "":
		evidence_found[matched] = n
	return {"ok": true, "tag": entry, "error": ""}


func untag(n: int) -> bool:
	for i in tags.size():
		if int(tags[i]["n"]) == n:
			var ev := str(tags[i]["evidence"])
			tags.remove_at(i)
			if ev != "":
				evidence_found.erase(ev)
			return true
	return false


func evidence_label(id: String) -> String:
	for d in evidence_defs:
		if d["id"] == id:
			return str(d["label"])
	return ""


func evidence_kind(id: String) -> String:
	for d in evidence_defs:
		if d["id"] == id:
			return str(d.get("kind", "other"))
	return "other"


## Tagged lines that start with a timestamp, oldest first: [{unix, text, host, n}].
func timeline() -> Array:
	var rows: Array = []
	for t in tags:
		var s := str(t["text"])
		var stamp := TextUtil.parse_time(s.substr(0, 19))
		if stamp < 0:
			stamp = TextUtil.parse_time(s.substr(0, 16))
		if stamp >= 0:
			rows.append({"unix": stamp, "text": s, "host": t["host"], "n": t["n"], "evidence": t["evidence"]})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["unix"] < b["unix"] if a["unix"] != b["unix"] else int(a["n"]) < int(b["n"]))
	return rows


# --- Report ---------------------------------------------------------------------------------------

func question(qid: String) -> Dictionary:
	for q in questions:
		if q["id"] == qid:
			return q
	return {}


func do_answer(qid: String, text: String) -> Dictionary:
	var q := question(qid)
	if q.is_empty():
		return _fail("no question '%s'" % qid)
	var given := TextUtil.sanitize(text, false).strip_edges().left(200)
	if q["kind"] == "choice" and not given.is_empty():
		# A choice takes the option's number (what the Report sheet sends) or its text. Anything else was
		# once kept as the answer: the sheet then showed "(no answer)" while filing counted it as a wrong
		# answer, which on a fatal question is a wrongful accusation the player never saw coming.
		var opts: Array = q.get("options", [])
		var picked := ""
		if given.is_valid_int():
			var k := given.to_int()
			if k >= 1 and k <= opts.size():
				picked = str(opts[k - 1])
		else:
			var want := TextUtil.fold(given).trim_suffix(".")
			for o in opts:
				if TextUtil.fold(str(o)).trim_suffix(".") == want:
					picked = str(o)
					break
		if picked.is_empty():
			return _fail("'%s' is a choice: answer with its number, 1 to %d, or the text of an option" % [qid, opts.size()])
		given = picked
	if given.is_empty():
		answers.erase(qid)
	else:
		answers[qid] = given
	return _ok(PackedStringArray(["%s: %s" % [qid, given if given != "" else "(cleared)"]]), 0)


static func _time_minutes(s: String, ref_date: String) -> int:
	var t := s.strip_edges()
	var full := TextUtil.parse_time(t)
	if full < 0 and t.length() >= 4 and t.length() <= 8 and t.contains(":"):
		var hm := t if t.length() > 5 else t.lpad(5, "0")
		full = TextUtil.parse_time(ref_date + " " + (hm if hm.length() >= 5 else hm))
	if full < 0:
		return -1
	return full / 60


func is_correct(q: Dictionary, given: String) -> bool:
	if given.strip_edges().is_empty():
		return false
	for acc in q.get("answer", []):
		var a := str(acc)
		match str(q["kind"]):
			"number":
				var g := given.strip_edges()
				if g.is_valid_int() and a.strip_edges().is_valid_int() and g.to_int() == a.strip_edges().to_int():
					return true
			"time":
				var ref_date := a.strip_edges().substr(0, 10)
				var am := _time_minutes(a, ref_date)
				var gm := _time_minutes(given, ref_date)
				if am >= 0 and am == gm:
					return true
			_:
				if TextUtil.fold(given).trim_suffix(".") == TextUtil.fold(a).trim_suffix("."):
					return true
	return false


func _supported(q: Dictionary) -> bool:
	var ev: Array = q.get("evidence", [])
	if ev.is_empty():
		return true
	for id in ev:
		if evidence_found.has(str(id)):
			return true
	return false


func do_review() -> Dictionary:
	if reviews >= MAX_REVIEWS:
		return _fail("Ines has already reviewed this report twice")
	reviews += 1
	var wrong := 0
	var unanswered := 0
	for q in questions:
		var g := str(answers.get(q["id"], ""))
		if g.is_empty():
			unanswered += 1
		elif not is_correct(q, g):
			wrong += 1
	var lines := PackedStringArray(["Ines reviewed your draft (%d min)." % REVIEW_MINUTES])
	lines.append("%d answered, %d not answered, %d wrong." % [questions.size() - unanswered, unanswered, wrong])
	return _ok(lines, REVIEW_MINUTES)


func do_file() -> Dictionary:
	if filed:
		return _fail("the report is already filed")
	_file_now(false)
	return _ok(PackedStringArray(["report filed: " + str(result.get("title", ""))]), 0)


func _file_now(timed_out: bool) -> void:
	var total := 0
	var earned := 0
	var wrongful := false
	var correct: Dictionary = {}
	var rows: Array = []
	for q in questions:
		var pts := int(q.get("points", 10))
		total += pts
		var given := str(answers.get(q["id"], ""))
		var ok := is_correct(q, given)
		var sup := _supported(q)
		var got := 0
		if ok:
			got = pts if sup else pts / 2
			correct[q["id"]] = true
		elif bool(q.get("fatal", false)) and not given.is_empty():
			wrongful = true
		earned += got
		rows.append({"id": q["id"], "prompt": q["prompt"], "given": given, "correct": ok, "supported": sup, "points": got, "max": pts})
	var score := 0 if total == 0 else int(round(100.0 * earned / total))
	var ctx := cond_ctx({"answers_correct": correct, "score": score, "wrongful": wrongful, "timed_out": timed_out})
	var chosen: Dictionary = outcomes[outcomes.size() - 1] if outcomes.size() > 0 else {}
	for o in outcomes:
		if Conditions.holds(o.get("when"), ctx):
			chosen = o
			break
	var rep: Dictionary = choice_rep.duplicate()
	for g in chosen.get("rep", {}):
		rep[g] = int(rep.get(g, 0)) + int(chosen["rep"][g])
	filed = true
	result = {
		"outcome": str(chosen.get("id", "")), "title": str(chosen.get("title", "")), "text": str(chosen.get("text", "")),
		"stamp": str(chosen.get("stamp", "CLOSED")), "ending": str(chosen.get("ending", "")),
		"failed": bool(chosen.get("failed", false)), "wrongful": wrongful, "timed_out": timed_out,
		"score": score, "xp": int(round(int(chosen.get("xp", 0)) * (0.5 + score / 200.0))) if not bool(chosen.get("failed", false)) else 0,
		"rep": rep, "campaign_flags": chosen.get("campaign_flags", {}).duplicate(), "questions": rows,
		"minutes": clock, "evidence": evidence_found.size(), "evidence_total": evidence_defs.size(),
	}


# --- Tutorial and hashing --------------------------------------------------------------------------

## The first tutorial step whose condition does not hold yet (index), or -1 when all are done.
func tutorial_step() -> int:
	var ctx := cond_ctx()
	for i in tutorial.size():
		if not Conditions.holds(tutorial[i].get("done_when"), ctx):
			return i
	return -1


func state_hash() -> String:
	var msg_state: Array = []
	for m in messages:
		msg_state.append([m["id"], m["delivered"], m["seq"], m["read"], m["chosen"]])
	var fired: Array = []
	for e in events:
		if e["fired"]:
			fired.append(e["id"])
	var vfs_hashes: Dictionary = {}
	for hid in host_order:
		vfs_hashes[hid] = (hosts[hid] as VirtualFS).content_hash()
	return TextUtil.canonical_json({
		"mission": mission_id, "seed": case_seed, "clock": clock, "host": current_host, "cwd": cwd,
		"flags": flags, "messages": msg_state, "fired": fired, "tags": tags, "notes": notes, "answers": answers,
		"reviews": reviews, "filed": filed, "outcome": result.get("outcome", ""), "vfs": vfs_hashes, "rep": choice_rep,
	}).sha256_text()
