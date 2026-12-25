## A game in progress: the mission catalog, the campaign and the open case. The UI holds one Session
## and sends it actions; saves are made from to_save() and restored with load_save(), which rebuilds
## the open case by replaying its action log and refuses the save if the replay does not match.
class_name Session
extends RefCounted

const ACTION_TYPES: PackedStringArray = ["cmd", "read", "choose", "answer", "review", "file"]

var catalog: Array = []          ## validated bundled missions, in campaign order
var user_missions: Array = []    ## validated missions made in the editor
var campaign: Campaign = Campaign.new()
var case: CaseState = null
var case_source: String = ""     ## "bundled" or "user"
var last_result: Dictionary = {}
var last_deltas: Dictionary = {}


func _init(p_catalog: Array = [], p_user: Array = []) -> void:
	catalog = p_catalog.duplicate()
	catalog.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("order", 100)) < int(b.get("order", 100)))
	user_missions = p_user.duplicate()


static func mission_hash(m: Dictionary) -> String:
	return TextUtil.canonical_json(m).sha256_text()


func new_campaign(p_seed: int, p_tutorial: bool = true) -> void:
	campaign = Campaign.new(p_seed, p_tutorial)
	case = null
	case_source = ""
	last_result = {}
	last_deltas = {}


func find_mission(id: String, source: String = "") -> Dictionary:
	if source != "user":
		for m in catalog:
			if m["id"] == id:
				return m
	if source != "bundled":
		for m in user_missions:
			if m["id"] == id:
				return m
	return {}


func offers() -> Array:
	var out: Array = []
	for m in catalog:
		var a := campaign.availability(m, catalog)
		out.append({"id": m["id"], "title": m["title"], "client": m["client"], "summary": m.get("summary", ""),
			"available": a["available"], "done": a["done"], "reason": a["reason"], "final": m.get("final", false)})
	return out


## Opens a case. A campaign case must be offered; practice cases (replays, editor test plays) do not
## change the campaign. Returns "" or an error.
func start_case(id: String, practice: bool = false, source: String = "") -> String:
	if case != null and not case.filed:
		return "a case is already open"
	var m := find_mission(id, source)
	if m.is_empty():
		return "no mission '%s'" % id
	var src := "bundled" if source != "user" and not find_mission(id, "bundled").is_empty() else "user"
	if src == "user" and not practice:
		return "missions from the editor are played as practice"
	if not practice and not campaign.availability(m, catalog)["available"]:
		return "that case is not offered yet"
	var s := campaign.case_seed_for(id) + (7919 if practice else 0)
	case = CaseState.new(m, s, campaign.ctx(), practice)
	case_source = src
	last_result = {}
	last_deltas = {}
	return ""


## Forwards an action to the open case and settles the campaign when the case is filed.
func act(action: Dictionary) -> Dictionary:
	if case == null:
		return {"ok": false, "error": "no open case", "lines": PackedStringArray(["no open case"]), "styles": PackedByteArray([2]), "minutes": 0}
	var was_filed := case.filed
	var r := case.apply(action)
	if case.filed and not was_filed:
		_settle()
	return r


func _settle() -> void:
	last_result = case.result.duplicate(true)
	if case.practice:
		last_deltas = {"rep": {"clients": 0, "city": 0, "press": 0}, "xp": 0, "rank_before": campaign.rank(), "rank_after": campaign.rank(), "ending": campaign.ending, "practice": true}
		return
	last_deltas = campaign.apply_result(case.mission, case.result)


func case_open() -> bool:
	return case != null and not case.filed


## Called when the player leaves the debrief.
func close_case() -> void:
	case = null
	case_source = ""


func to_save() -> Dictionary:
	var c: Variant = null
	if case != null and not case.filed:
		c = {"mission_id": case.mission_id, "mission_hash": mission_hash(case.mission), "source": case_source,
			"seed": case.case_seed, "practice": case.practice, "actions": case.action_log.duplicate(true), "state_hash": case.state_hash()}
	return {"campaign": campaign.to_dict(), "case": c}


static func _check_action(a: Variant) -> String:
	if typeof(a) != TYPE_DICTIONARY:
		return "an action is not an object"
	var t: Variant = a.get("type")
	if typeof(t) != TYPE_STRING or not ACTION_TYPES.has(t):
		return "an action has an unknown type"
	var fields: Dictionary = {"cmd": ["line"], "read": ["msg"], "choose": ["msg", "choice"], "answer": ["q", "text"], "review": [], "file": []}[t]
	for f in fields:
		if typeof(a.get(f)) != TYPE_STRING or str(a[f]).length() > 400:
			return "an action has a malformed '%s'" % f
	return ""


## Restores a saved game. Returns "" or the reason the save was refused; on refusal nothing changes.
func load_save(payload: Variant) -> String:
	if typeof(payload) != TYPE_DICTIONARY or not payload.has("campaign") or not payload.has("case"):
		return "the save has no campaign or case section"
	var cr := Campaign.from_dict(payload["campaign"])
	if not cr["ok"]:
		return str(cr["error"])
	var new_campaign_obj: Campaign = cr["campaign"]
	var c: Variant = payload["case"]
	if c == null:
		campaign = new_campaign_obj
		case = null
		case_source = ""
		return ""
	if typeof(c) != TYPE_DICTIONARY:
		return "the case section is not an object"
	var types := {"mission_id": TYPE_STRING, "mission_hash": TYPE_STRING, "source": TYPE_STRING, "seed": TYPE_INT,
		"practice": TYPE_BOOL, "actions": TYPE_ARRAY, "state_hash": TYPE_STRING}
	for k in types:
		if typeof(c.get(k)) != types[k]:
			return "case: '%s' is missing or has the wrong type" % k
	if not ["bundled", "user"].has(c["source"]):
		return "case: unknown mission source"
	if c["actions"].size() > CaseState.MAX_ACTIONS:
		return "case: too many actions"
	for a in c["actions"]:
		var e := _check_action(a)
		if e != "":
			return "case: " + e
	var m := find_mission(c["mission_id"], c["source"])
	if m.is_empty():
		return "the save's case '%s' is not installed" % c["mission_id"]
	if mission_hash(m) != c["mission_hash"]:
		return "the mission '%s' changed since this save was made, so the case cannot be replayed" % c["mission_id"]
	var rebuilt := CaseState.new(m, c["seed"], new_campaign_obj.ctx(), c["practice"])
	var err := rebuilt.replay(c["actions"])
	if err != "":
		return "case: " + err
	if rebuilt.filed or rebuilt.state_hash() != c["state_hash"]:
		return "the case does not replay to the saved state (the save was altered or damaged)"
	rebuilt.take_notices()
	campaign = new_campaign_obj
	case = rebuilt
	case_source = c["source"]
	last_result = {}
	last_deltas = {}
	return ""
