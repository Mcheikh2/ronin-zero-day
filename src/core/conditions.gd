## The closed condition language of mission files. A condition is plain data:
##
##   null or {}                          always true
##   {"flag": "name"}                    a case flag is set (true or non-zero)
##   {"not": c} {"all": [c...]} {"any": [c...]}
##   {"evidence": "id"}                  that evidence item has been tagged
##   {"answer_correct": "qid"}           (outcomes) that question was answered correctly
##   {"score_at_least": 70}              (outcomes) the report score
##   {"wrongful": true} {"timed_out": true}   (outcomes) how the case ended
##   {"chose": ["message_id", "choice_id"]}   a reply was chosen
##   {"read": "message_id"}              a message was opened
##   {"cmd_used": "connect"}             a command has been run (tutorial steps)
##   {"clock_at_least": 30}              case minutes elapsed
##   {"campaign_flag": "name"}           a flag kept by the campaign across cases
##   {"rep_at_least": {"press": 1}}      reputation thresholds
##   {"rank_at_least": 1}                rank index
##   {"completed": "mission_id"}         a case was closed before
##
## Checking reads a context dictionary; nothing here can run code or reach outside the game.
class_name Conditions
extends RefCounted

const KEYS: PackedStringArray = [
	"flag", "not", "all", "any", "evidence", "answer_correct", "score_at_least", "wrongful", "timed_out",
	"chose", "read", "cmd_used", "clock_at_least", "campaign_flag", "rep_at_least", "rank_at_least", "completed",
]
const MAX_DEPTH := 8


static func _truthy(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL:
			return false
		TYPE_BOOL:
			return v
		TYPE_INT, TYPE_FLOAT:
			return v != 0
		TYPE_STRING:
			return v != ""
	return true


## Checks whether a condition holds (a data interpreter over the closed vocabulary above, not code evaluation). Unknown keys are false (the schema refuses them before play).
static func holds(cond: Variant, ctx: Dictionary, depth: int = 0) -> bool:
	if cond == null:
		return true
	if typeof(cond) != TYPE_DICTIONARY or depth > MAX_DEPTH:
		return false
	var d: Dictionary = cond
	if d.is_empty():
		return true
	for key in d:
		if not _holds_one(str(key), d[key], ctx, depth):
			return false
	return true


static func _holds_one(key: String, v: Variant, ctx: Dictionary, depth: int) -> bool:
	match key:
		"flag":
			return _truthy(ctx.get("flags", {}).get(str(v)))
		"not":
			return not holds(v, ctx, depth + 1)
		"all":
			if typeof(v) != TYPE_ARRAY:
				return false
			for c in v:
				if not holds(c, ctx, depth + 1):
					return false
			return true
		"any":
			if typeof(v) != TYPE_ARRAY:
				return false
			for c in v:
				if holds(c, ctx, depth + 1):
					return true
			return false
		"evidence":
			return ctx.get("evidence", {}).has(str(v))
		"answer_correct":
			return _truthy(ctx.get("answers_correct", {}).get(str(v)))
		"score_at_least":
			return int(ctx.get("score", 0)) >= int(v)
		"wrongful":
			return bool(ctx.get("wrongful", false)) == _truthy(v)
		"timed_out":
			return bool(ctx.get("timed_out", false)) == _truthy(v)
		"chose":
			if typeof(v) != TYPE_ARRAY or v.size() != 2:
				return false
			return str(ctx.get("choices", {}).get(str(v[0]), "")) == str(v[1])
		"read":
			return ctx.get("read", {}).has(str(v))
		"cmd_used":
			return ctx.get("cmd_used", {}).has(str(v))
		"clock_at_least":
			return int(ctx.get("clock", 0)) >= int(v)
		"campaign_flag":
			return _truthy(ctx.get("campaign_flags", {}).get(str(v)))
		"rep_at_least":
			if typeof(v) != TYPE_DICTIONARY:
				return false
			var rep: Dictionary = ctx.get("rep", {})
			for g in v:
				if int(rep.get(str(g), 0)) < int(v[g]):
					return false
			return true
		"rank_at_least":
			return int(ctx.get("rank", 0)) >= int(v)
		"completed":
			return ctx.get("completed", {}).has(str(v))
	return false


## Returns a list of problems with a condition (empty when valid).
static func check(cond: Variant, where: String, depth: int = 0) -> PackedStringArray:
	var errs := PackedStringArray()
	if cond == null:
		return errs
	if depth > MAX_DEPTH:
		errs.append("%s: condition nested too deeply" % where)
		return errs
	if typeof(cond) != TYPE_DICTIONARY:
		errs.append("%s: a condition must be an object" % where)
		return errs
	for key in cond:
		var k := str(key)
		var v: Variant = cond[key]
		if not KEYS.has(k):
			errs.append("%s: unknown condition '%s'" % [where, k])
			continue
		match k:
			"not":
				errs.append_array(check(v, where, depth + 1))
			"all", "any":
				if typeof(v) != TYPE_ARRAY:
					errs.append("%s: '%s' needs a list" % [where, k])
				else:
					for c in v:
						errs.append_array(check(c, where, depth + 1))
			"score_at_least", "clock_at_least", "rank_at_least":
				if typeof(v) != TYPE_INT:
					errs.append("%s: '%s' needs a whole number" % [where, k])
			"wrongful", "timed_out":
				if typeof(v) != TYPE_BOOL:
					errs.append("%s: '%s' needs true or false" % [where, k])
			"chose":
				if typeof(v) != TYPE_ARRAY or v.size() != 2:
					errs.append("%s: 'chose' needs [message_id, choice_id]" % where)
			"rep_at_least":
				if typeof(v) != TYPE_DICTIONARY:
					errs.append("%s: 'rep_at_least' needs an object" % where)
				else:
					for g in v:
						if not Campaign.GROUPS.has(str(g)) or typeof(v[g]) != TYPE_INT:
							errs.append("%s: 'rep_at_least' takes clients, city or press with whole numbers" % where)
			_:
				if typeof(v) != TYPE_STRING or str(v).is_empty():
					errs.append("%s: '%s' needs a name" % [where, k])
	return errs
