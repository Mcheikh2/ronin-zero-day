## The career across cases: reputation with three groups, experience and ranks, closed cases, flags
## that carry story between cases, which cases are offered, and how the campaign ends.
class_name Campaign
extends RefCounted

const GROUPS: PackedStringArray = ["clients", "city", "press"]
const GROUP_NAMES := {"clients": "Clients", "city": "City of Varrow", "press": "Press"}
const RANKS := [["Trainee", 0], ["Examiner", 80], ["Senior Examiner", 200], ["Lead Examiner", 360]]
const MAX_FAILED := 2
const REP_LIMIT := 20
const XP_LIMIT := 100000

var campaign_seed: int = 0
var rep: Dictionary = {"clients": 0, "city": 0, "press": 0}
var xp: int = 0
var completed: Dictionary = {}   ## mission id -> {outcome, title, score, failed, stamp}
var flags: Dictionary = {}       ## campaign flags set by outcomes
var failed_count: int = 0
var ending: String = ""          ## "" while the campaign runs
var cases_played: int = 0
var tutorial: bool = true


func _init(p_seed: int = 0, p_tutorial: bool = true) -> void:
	campaign_seed = p_seed
	tutorial = p_tutorial


func rank() -> int:
	var r := 0
	for i in RANKS.size():
		if xp >= int(RANKS[i][1]):
			r = i
	return r


func rank_name(i: int = -1) -> String:
	return str(RANKS[rank() if i < 0 else clampi(i, 0, RANKS.size() - 1)][0])


## Experience needed for the next rank, or -1 at the top.
func next_rank_xp() -> int:
	var r := rank()
	return -1 if r >= RANKS.size() - 1 else int(RANKS[r + 1][1])


func ctx() -> Dictionary:
	return {"flags": flags.duplicate(), "rep": rep.duplicate(), "rank": rank(), "completed": completed.duplicate(true)}


## {"available": bool, "done": bool, "reason": String}
func availability(mission: Dictionary, catalog: Array) -> Dictionary:
	var id := str(mission.get("id", ""))
	if completed.has(id):
		return {"available": false, "done": true, "reason": "closed: " + str(completed[id].get("stamp", ""))}
	if ending != "":
		return {"available": false, "done": false, "reason": "the campaign is over"}
	var rq: Dictionary = mission.get("requires", {})
	var needs := PackedStringArray()
	for m in rq.get("completed", []):
		if not completed.has(str(m)):
			needs.append("after " + _title_of(str(m), catalog))
	var any: Array = rq.get("any_completed", [])
	if not any.is_empty():
		var hit := false
		for m in any:
			if completed.has(str(m)):
				hit = true
		if not hit:
			var titles := PackedStringArray()
			for m in any:
				titles.append(_title_of(str(m), catalog))
			needs.append("after " + " or ".join(titles))
	if int(rq.get("rank", 0)) > rank():
		needs.append("rank " + rank_name(int(rq["rank"])))
	var need_rep: Dictionary = rq.get("rep", {})
	for g in need_rep:
		if int(rep.get(g, 0)) < int(need_rep[g]):
			needs.append("%s standing %+d" % [GROUP_NAMES.get(g, g), int(need_rep[g])])
	if needs.is_empty():
		return {"available": true, "done": false, "reason": "open"}
	return {"available": false, "done": false, "reason": "needs " + ", ".join(needs)}


static func _title_of(id: String, catalog: Array) -> String:
	for m in catalog:
		if m.get("id", "") == id:
			return str(m.get("title", id))
	return id


## Seed of the next case of a mission: derived from the campaign seed, the mission and a counter, so
## a campaign seed reproduces every case.
func case_seed_for(mission_id: String) -> int:
	return ("%d|%s|%d" % [campaign_seed, mission_id, cases_played]).sha256_text().substr(0, 12).hex_to_int()


## Applies a filed case to the campaign. Returns what changed, for the debrief.
func apply_result(mission: Dictionary, result: Dictionary) -> Dictionary:
	var before_rank := rank()
	var before_rep := rep.duplicate()
	for g in GROUPS:
		rep[g] = clampi(int(rep[g]) + int(result.get("rep", {}).get(g, 0)), -REP_LIMIT, REP_LIMIT)
	xp = clampi(xp + int(result.get("xp", 0)), 0, XP_LIMIT)
	for k in result.get("campaign_flags", {}):
		flags[str(k)] = bool(result["campaign_flags"][k])
	var failed := bool(result.get("failed", false))
	if failed:
		failed_count += 1
	completed[str(mission.get("id", ""))] = {
		"outcome": str(result.get("outcome", "")), "title": str(result.get("title", "")),
		"score": clampi(int(result.get("score", 0)), 0, 100), "failed": failed, "stamp": str(result.get("stamp", "CLOSED")),
	}
	cases_played += 1
	if failed_count >= MAX_FAILED:
		ending = "dismissed"
	elif bool(mission.get("final", false)):
		ending = str(result.get("ending", "")) if str(result.get("ending", "")) != "" else "closed"
	var rep_delta := {}
	for g in GROUPS:
		rep_delta[g] = int(rep[g]) - int(before_rep[g])
	return {"rep": rep_delta, "xp": int(result.get("xp", 0)), "rank_before": before_rank, "rank_after": rank(), "ending": ending}


func to_dict() -> Dictionary:
	return {
		"seed": campaign_seed, "rep": rep.duplicate(), "xp": xp, "completed": completed.duplicate(true), "flags": flags.duplicate(),
		"failed_count": failed_count, "ending": ending, "cases_played": cases_played, "tutorial": tutorial,
	}


## Strict loader: every field must have the right type and range. Returns {"ok", "campaign", "error"}.
static func from_dict(d: Variant) -> Dictionary:
	var bad := func(msg: String) -> Dictionary: return {"ok": false, "campaign": null, "error": "campaign: " + msg}
	if typeof(d) != TYPE_DICTIONARY:
		return bad.call("not an object")
	var types := {"seed": TYPE_INT, "rep": TYPE_DICTIONARY, "xp": TYPE_INT, "completed": TYPE_DICTIONARY, "flags": TYPE_DICTIONARY,
		"failed_count": TYPE_INT, "ending": TYPE_STRING, "cases_played": TYPE_INT, "tutorial": TYPE_BOOL}
	for k in types:
		if not d.has(k):
			return bad.call("'%s' is missing" % k)
		if typeof(d[k]) != types[k]:
			return bad.call("'%s' has the wrong type" % k)
	var c := Campaign.new(d["seed"], d["tutorial"])
	for g in GROUPS:
		var v: Variant = d["rep"].get(g, 0)
		if typeof(v) != TYPE_INT or absi(v) > REP_LIMIT:
			return bad.call("reputation '%s' is out of range" % g)
		c.rep[g] = v
	if d["rep"].size() > GROUPS.size():
		return bad.call("unknown reputation group")
	if d["xp"] < 0 or d["xp"] > XP_LIMIT:
		return bad.call("experience is out of range")
	c.xp = d["xp"]
	if d["completed"].size() > 64:
		return bad.call("too many closed cases")
	for id in d["completed"]:
		var e: Variant = d["completed"][id]
		if typeof(e) != TYPE_DICTIONARY or typeof(e.get("outcome")) != TYPE_STRING or typeof(e.get("title")) != TYPE_STRING \
				or typeof(e.get("score")) != TYPE_INT or typeof(e.get("failed")) != TYPE_BOOL or typeof(e.get("stamp")) != TYPE_STRING:
			return bad.call("closed case '%s' is malformed" % id)
		if e["score"] < 0 or e["score"] > 100 or str(id).length() > 40:
			return bad.call("closed case '%s' is out of range" % id)
		# These lines are shown on the Cases board and the ending screen: a save can be edited by hand (its
		# checksum only catches damage), so control and direction characters are dropped and lengths capped.
		c.completed[str(id)] = {"outcome": TextUtil.sanitize(e["outcome"], false).left(40), "title": TextUtil.sanitize(e["title"], false).left(160),
			"score": e["score"], "failed": e["failed"], "stamp": TextUtil.sanitize(e["stamp"], false).left(40)}
	if d["flags"].size() > 200:
		return bad.call("too many flags")
	for k in d["flags"]:
		if typeof(d["flags"][k]) != TYPE_BOOL:
			return bad.call("flag '%s' is not true or false" % k)
		c.flags[str(k)] = d["flags"][k]
	if d["failed_count"] < 0 or d["failed_count"] > 10:
		return bad.call("failed case count is out of range")
	c.failed_count = d["failed_count"]
	if d["ending"].length() > 40:
		return bad.call("ending name too long")
	c.ending = d["ending"]
	if d["cases_played"] < 0 or d["cases_played"] > 100000:
		return bad.call("case count is out of range")
	c.cases_played = d["cases_played"]
	return {"ok": true, "campaign": c, "error": ""}
