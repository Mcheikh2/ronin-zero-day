## Plays a scripted walkthrough the way a player would: it types commands, reads `grep -n` output to
## find the line it wants to tag, answers mail, fills the report and files it. Used by the tests'
## autoplay, by the mission editor's validation and by the screenshot tour.
##
## Steps: {"cmd": "..."} {"tag_grep": [path, text]} {"read": msg} {"choose": [msg, choice]}
## {"answer": [question, text]} {"file": true} {"expect": outcome}. Text may use {{variables}}.
class_name Walkthrough
extends RefCounted

const BACKSLASH := "\\"


## `act` takes an action dictionary and returns CaseState.apply's result (CaseState.apply or Session.act).
## Returns {"ok": bool, "errors": PackedStringArray, "outcome": String, "steps": int}.
static func run(act: Callable, cs: CaseState, steps: Array, stop_on_error: bool = true) -> Dictionary:
	var errors := PackedStringArray()
	var done := 0
	for i in steps.size():
		var s: Dictionary = steps[i]
		var err := step(act, cs, s)
		done += 1
		if err != "":
			errors.append("step %d %s: %s" % [i + 1, JSON.stringify(s), err])
			if stop_on_error:
				break
	return {"ok": errors.is_empty(), "errors": errors, "outcome": str(cs.result.get("outcome", "")), "steps": done}


## Runs one step. Returns "" or an error message.
static func step(act: Callable, cs: CaseState, s: Dictionary) -> String:
	if s.has("cmd"):
		var r: Dictionary = act.call({"type": "cmd", "line": MissionBuilder.fill(str(s["cmd"]), cs.vars)})
		return "" if r.get("ok", false) else "command failed: " + " / ".join(r.get("lines", PackedStringArray()))
	if s.has("tag_grep"):
		var path := MissionBuilder.fill(str(s["tag_grep"][0]), cs.vars)
		var needle := MissionBuilder.fill(str(s["tag_grep"][1]), cs.vars).replace(BACKSLASH, BACKSLASH + BACKSLASH).replace("\"", BACKSLASH + "\"")
		var r2: Dictionary = act.call({"type": "cmd", "line": "grep -n \"%s\" %s" % [needle, path]})
		var lines: PackedStringArray = r2.get("lines", PackedStringArray())
		if not r2.get("ok", false) or lines.is_empty():
			return "grep found nothing for '%s' in %s" % [needle, path]
		var num := lines[0].get_slice(":", 0)
		if not num.is_valid_int():
			return "unexpected grep output: " + lines[0]
		var r3: Dictionary = act.call({"type": "cmd", "line": "tag %s:%s" % [path, num]})
		return "" if r3.get("ok", false) else "tag failed: " + " / ".join(r3.get("lines", PackedStringArray()))
	if s.has("read"):
		var r4: Dictionary = act.call({"type": "read", "msg": str(s["read"])})
		return "" if r4.get("ok", false) else str(r4.get("error", "read failed"))
	if s.has("choose"):
		var r5: Dictionary = act.call({"type": "choose", "msg": str(s["choose"][0]), "choice": str(s["choose"][1])})
		return "" if r5.get("ok", false) else str(r5.get("error", "choice failed"))
	if s.has("answer"):
		var r6: Dictionary = act.call({"type": "answer", "q": str(s["answer"][0]), "text": MissionBuilder.fill(str(s["answer"][1]), cs.vars)})
		return "" if r6.get("ok", false) else str(r6.get("error", "answer failed"))
	if s.has("file"):
		var r7: Dictionary = act.call({"type": "file"})
		return "" if r7.get("ok", false) else str(r7.get("error", "filing failed"))
	if s.has("expect"):
		var got := str(cs.result.get("outcome", ""))
		return "" if got == str(s["expect"]) else "expected outcome '%s', got '%s'" % [s["expect"], got if got != "" else "(not filed)"]
	return "unknown step"
