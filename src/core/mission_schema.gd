## Validates and sanitises mission data (bundled files, user files from the editor, shared files).
##
## Mission files are untrusted input. They are parsed as JSON only, every string is stripped of control
## and bidirectional-override characters, sizes are capped, ids and paths must match strict patterns,
## and every reference (hosts, evidence, messages, variables in templates) must resolve.
class_name MissionSchema
extends RefCounted

const FORMAT := "ronin-zero-day-mission"
const VERSION := 1
const HOME_HOST := "quire"
const SCOPES: PackedStringArray = ["in", "consent", "out"]
const CHANNELS: PackedStringArray = ["mail", "chat"]
const QUESTION_KINDS: PackedStringArray = ["text", "choice", "time", "number"]
const EVIDENCE_KINDS: PackedStringArray = ["who", "how", "what", "when", "where", "other"]
const DOC_NETS: PackedStringArray = ["192.0.2.", "198.51.100.", "203.0.113."]
const FILTERS: PackedStringArray = ["upper", "lower", "hm", "hms", "date", "plus", "minus"]
const MAX_FILE_TEXT := 64000
const MAX_NOISE_PER_FILE := 4000
const MAX_NOISE_TOTAL := 20000
const MAX_TEXT_TOTAL := 1500000


static func _is_id(s: String, max_len: int = 40) -> bool:
	if s.is_empty() or s.length() > max_len:
		return false
	for i in s.length():
		var c := s.unicode_at(i)
		var ok := (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95 or c == 45
		if not ok:
			return false
	return true


static func is_valid_path(p: String) -> bool:
	if not p.begins_with("/") or p.length() > 200 or p == "/":
		return false
	var segs := p.split("/", false)
	if segs.size() > 12 or p.ends_with("/") or p.contains("//"):
		return false
	for seg in segs:
		if seg == "." or seg == ".." or seg.length() > 64:
			return false
		for i in seg.length():
			var c := seg.unicode_at(i)
			var ok := (c >= 97 and c <= 122) or (c >= 65 and c <= 90) or (c >= 48 and c <= 57) or c == 95 or c == 45 or c == 46
			if not ok:
				return false
	return true


static func is_valid_hostname(s: String) -> bool:
	if s.is_empty() or s.length() > 40:
		return false
	for i in s.length():
		var c := s.unicode_at(i)
		var ok := (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 45 or c == 46
		if not ok:
			return false
	return true


## True for an address inside the RFC 5737 documentation ranges (192.0.2.0/24, 198.51.100.0/24,
## 203.0.113.0/24): every address in the game is fictional by construction.
static func is_doc_address(s: String) -> bool:
	for net in DOC_NETS:
		if s.begins_with(net):
			var last := s.substr(net.length())
			return last.is_valid_int() and not last.begins_with("+") and not last.begins_with("-") and last.to_int() >= 1 and last.to_int() <= 254 and str(last.to_int()) == last
	return false


static func is_doc_range(s: String) -> bool:
	for net in DOC_NETS:
		if s == net + "0/24":
			return true
	return false


## Deep copy with every string sanitised; arrays of strings in "text"/"body" style fields stay arrays
## here and are joined by the validator.
static func _sanitize_deep(v: Variant) -> Variant:
	match typeof(v):
		TYPE_STRING:
			return TextUtil.sanitize(v)
		TYPE_ARRAY:
			var out: Array = []
			for item in v:
				out.append(_sanitize_deep(item))
			return out
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			for k in v:
				d[TextUtil.sanitize(str(k), false)] = _sanitize_deep(v[k])
			return d
	return v


## Template names used in a string: "{{name|filter}}" -> "name". Also reports bad filters.
static func template_names(s: String, errs: PackedStringArray, where: String) -> PackedStringArray:
	var names := PackedStringArray()
	var pos := s.find("{{")
	while pos >= 0:
		var end := s.find("}}", pos + 2)
		if end < 0:
			errs.append("%s: '{{' without '}}'" % where)
			break
		var inner := s.substr(pos + 2, end - pos - 2).strip_edges()
		var parts := inner.split("|")
		names.append(parts[0].strip_edges())
		for f_i in range(1, parts.size()):
			var f := parts[f_i].strip_edges()
			var fname := f.get_slice(":", 0)
			if not FILTERS.has(fname):
				errs.append("%s: unknown template filter '%s'" % [where, fname])
			elif (fname == "plus" or fname == "minus") and not f.get_slice(":", 1).is_valid_int():
				errs.append("%s: '%s' needs minutes, like %s:7" % [where, fname, fname])
		pos = s.find("{{", end + 2)
	return names


class _V:
	var errs := PackedStringArray()
	var text_total := 0

	func req_str(d: Dictionary, key: String, where: String, max_len: int, single_line: bool = true, allow_empty: bool = false) -> String:
		if not d.has(key):
			errs.append("%s: '%s' is missing" % [where, key])
			return ""
		return opt_str(d, key, where, max_len, single_line, allow_empty)

	func opt_str(d: Dictionary, key: String, where: String, max_len: int, single_line: bool = true, allow_empty: bool = true) -> String:
		if not d.has(key):
			return ""
		var v: Variant = d[key]
		if typeof(v) == TYPE_ARRAY and not single_line:
			for item in v:
				if typeof(item) != TYPE_STRING:
					errs.append("%s: '%s' lines must be text" % [where, key])
					return ""
			v = "\n".join(PackedStringArray(v))
			d[key] = v
		if typeof(v) != TYPE_STRING:
			errs.append("%s: '%s' must be text" % [where, key])
			return ""
		var s: String = v
		if s.length() > max_len:
			errs.append("%s: '%s' is longer than %d characters" % [where, key, max_len])
		if single_line and s.contains("\n"):
			errs.append("%s: '%s' must be one line" % [where, key])
		if not allow_empty and s.strip_edges().is_empty():
			errs.append("%s: '%s' is empty" % [where, key])
		text_total += s.length()
		return s

	func opt_int(d: Dictionary, key: String, where: String, lo: int, hi: int, default: int) -> int:
		if not d.has(key):
			return default
		if typeof(d[key]) != TYPE_INT:
			errs.append("%s: '%s' must be a whole number" % [where, key])
			return default
		var n: int = d[key]
		if n < lo or n > hi:
			errs.append("%s: '%s' must be between %d and %d" % [where, key, lo, hi])
		return n

	func opt_bool(d: Dictionary, key: String, where: String) -> bool:
		if not d.has(key):
			return false
		if typeof(d[key]) != TYPE_BOOL:
			errs.append("%s: '%s' must be true or false" % [where, key])
			return false
		return d[key]

	func list(d: Dictionary, key: String, where: String, lo: int, hi: int) -> Array:
		if not d.has(key):
			if lo > 0:
				errs.append("%s: '%s' is missing" % [where, key])
			return []
		if typeof(d[key]) != TYPE_ARRAY:
			errs.append("%s: '%s' must be a list" % [where, key])
			return []
		var a: Array = d[key]
		if a.size() < lo or a.size() > hi:
			errs.append("%s: '%s' must have %d to %d entries" % [where, key, lo, hi])
		return a

	func obj(v: Variant, where: String) -> Dictionary:
		if typeof(v) != TYPE_DICTIONARY:
			errs.append("%s: must be an object" % where)
			return {}
		return v

	func rep(d: Dictionary, key: String, where: String) -> void:
		if not d.has(key):
			return
		if typeof(d[key]) != TYPE_DICTIONARY:
			errs.append("%s: '%s' must be an object" % [where, key])
			return
		for g in d[key]:
			if not Campaign.GROUPS.has(str(g)):
				errs.append("%s: reputation group '%s' is not clients, city or press" % [where, g])
			elif typeof(d[key][g]) != TYPE_INT or absi(d[key][g]) > 5:
				errs.append("%s: reputation change for '%s' must be a whole number from -5 to 5" % [where, g])

	func time_str(d: Dictionary, key: String, where: String, required: bool) -> void:
		if not d.has(key):
			if required:
				errs.append("%s: '%s' is missing" % [where, key])
			return
		if typeof(d[key]) != TYPE_STRING:
			errs.append("%s: '%s' must be a time like 2031-03-12 08:00" % [where, key])
			return
		var s: String = d[key]
		if s.contains("{{"):
			return
		if TextUtil.parse_time(s) < 0:
			errs.append("%s: '%s' is not a time like 2031-03-12 08:00" % [where, key])


## Validates a parsed mission. Returns {"ok": bool, "errors": PackedStringArray, "mission": Dictionary}
## where "mission" is a sanitised copy (multi-line fields given as lists of lines are joined).
static func validate(raw: Variant) -> Dictionary:
	var v := _V.new()
	if typeof(raw) != TYPE_DICTIONARY:
		return {"ok": false, "errors": PackedStringArray(["the mission must be a JSON object"]), "mission": {}}
	var m: Dictionary = _sanitize_deep(TextUtil.normalize(raw))
	if m.get("format", "") != FORMAT:
		v.errs.append("not a Ronin: Zero Day mission ('format' must be '%s')" % FORMAT)
		return {"ok": false, "errors": v.errs, "mission": {}}
	if typeof(m.get("format_version")) != TYPE_INT:
		v.errs.append("'format_version' must be a whole number")
		return {"ok": false, "errors": v.errs, "mission": {}}
	if int(m["format_version"]) > VERSION:
		v.errs.append("this mission was made for a newer version of the game (format %d, this game reads %d)" % [m["format_version"], VERSION])
		return {"ok": false, "errors": v.errs, "mission": {}}
	if int(m["format_version"]) < 1:
		v.errs.append("'format_version' must be 1 or more")
		return {"ok": false, "errors": v.errs, "mission": {}}

	var mid := v.req_str(m, "id", "mission", 40)
	if not _is_id(mid):
		v.errs.append("mission: 'id' must be 1-40 characters of a-z, 0-9, '_' or '-'")
	v.req_str(m, "title", "mission", 80)
	v.req_str(m, "client", "mission", 80)
	v.opt_str(m, "summary", "mission", 800, false)
	v.opt_int(m, "order", "mission", 0, 999, 100)
	v.opt_bool(m, "final", "mission")
	v.time_str(m, "start_time", "mission", true)
	v.opt_int(m, "deadline_minutes", "mission", 30, 2880, 480)
	if m.has("requires"):
		var rq := v.obj(m["requires"], "requires")
		for key in rq:
			if not ["completed", "any_completed", "rank", "rep"].has(str(key)):
				v.errs.append("requires: unknown key '%s'" % key)
		for key in ["completed", "any_completed"]:
			for item in v.list(rq, key, "requires", 0, 20):
				if typeof(item) != TYPE_STRING or not _is_id(item):
					v.errs.append("requires: '%s' must list mission ids" % key)
		v.opt_int(rq, "rank", "requires", 0, Campaign.RANKS.size() - 1, 0)
		v.rep(rq, "rep", "requires")

	# Variables -----------------------------------------------------------------------------------
	var var_names := {}
	for i in v.list(m, "vars", "mission", 0, 60).size():
		var where := "vars[%d]" % i
		var d := v.obj(m["vars"][i], where)
		var name := v.req_str(d, "name", where, 31)
		if not _is_id(name, 31) or name.contains("-"):
			v.errs.append("%s: 'name' must be a-z, 0-9 or '_'" % where)
		if var_names.has(name) or name == "t":
			v.errs.append("%s: variable '%s' is defined twice or reserved" % [where, name])
		var kinds := 0
		for k in ["choose", "int", "ip", "time", "encode", "value", "sha256"]:
			if d.has(k):
				kinds += 1
		if kinds != 1:
			v.errs.append("%s: give exactly one of choose, int, ip, time, encode, value, sha256" % where)
		if d.has("choose"):
			var opts := v.list(d, "choose", where, 1, 40)
			for o in opts:
				if typeof(o) != TYPE_STRING or o.length() > 200:
					v.errs.append("%s: 'choose' entries must be short text" % where)
		elif d.has("int"):
			var r: Variant = d["int"]
			if typeof(r) != TYPE_ARRAY or r.size() != 2 or typeof(r[0]) != TYPE_INT or typeof(r[1]) != TYPE_INT or r[0] > r[1]:
				v.errs.append("%s: 'int' must be [low, high]" % where)
		elif d.has("ip"):
			if typeof(d["ip"]) != TYPE_STRING or not is_doc_range(d["ip"]):
				v.errs.append("%s: 'ip' must be one of the documentation ranges 192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24" % where)
		elif d.has("time"):
			var t: Variant = d["time"]
			if typeof(t) != TYPE_ARRAY or t.size() != 2 or typeof(t[0]) != TYPE_STRING or typeof(t[1]) != TYPE_STRING \
					or TextUtil.parse_time(t[0]) < 0 or TextUtil.parse_time(t[1]) < TextUtil.parse_time(t[0]):
				v.errs.append("%s: 'time' must be [from, to] times" % where)
		elif d.has("encode"):
			var e := v.obj(d["encode"], where + ".encode")
			var cipher := v.req_str(e, "cipher", where + ".encode", 20)
			if not ["caesar", "rot13", "vigenere", "xor", "base64", "hex"].has(cipher):
				v.errs.append("%s: unknown cipher '%s'" % [where, cipher])
			v.opt_str(e, "key", where + ".encode", 64)
			v.req_str(e, "text", where + ".encode", 4000, false)
		elif d.has("value"):
			v.opt_str(d, "value", where, 8000, false)
		elif d.has("sha256"):
			v.opt_str(d, "sha256", where, 400, false)
		var_names[name] = true

	# Hosts and files ----------------------------------------------------------------------------
	var host_files := {}  # host id -> {path: true}
	var host_names := {}
	var noise_total := 0
	for i in v.list(m, "hosts", "mission", 1, 12).size():
		var where := "hosts[%d]" % i
		var h := v.obj(m["hosts"][i], where)
		var hid := v.req_str(h, "id", where, 30)
		if not _is_id(hid, 30):
			v.errs.append("%s: 'id' must be a-z, 0-9, '_' or '-'" % where)
		if hid == HOME_HOST or host_files.has(hid):
			v.errs.append("%s: host id '%s' is reserved or used twice" % [where, hid])
		var hname := v.req_str(h, "name", where, 40)
		if not is_valid_hostname(hname) or host_names.has(hname) or hname == HOME_HOST:
			v.errs.append("%s: 'name' must be a unique host name of a-z, 0-9, '.' or '-'" % where)
		host_names[hname] = true
		var addr := v.req_str(h, "address", where, 40)
		if not addr.begins_with("{{") and not is_doc_address(addr):
			v.errs.append("%s: 'address' must be in 192.0.2.0/24, 198.51.100.0/24 or 203.0.113.0/24 (documentation ranges)" % where)
		var scope := v.req_str(h, "scope", where, 10)
		if not SCOPES.has(scope):
			v.errs.append("%s: 'scope' must be in, consent or out" % where)
		if scope == "consent" and v.req_str(h, "consent_flag", where, 40).is_empty():
			v.errs.append("%s: a 'consent' host needs 'consent_flag'" % where)
		v.opt_str(h, "role", where, 60)
		v.opt_str(h, "desc", where, 400, false)
		var paths := {}
		for j in v.list(h, "files", where, 0, 200).size():
			var fw := "%s.files[%d]" % [where, j]
			var f := v.obj(h["files"][j], fw)
			var path := v.req_str(f, "path", fw, 200)
			if not is_valid_path(path):
				v.errs.append("%s: 'path' must look like /dir/name with a-z, A-Z, 0-9, '.', '_' or '-'" % fw)
			if paths.has(path):
				v.errs.append("%s: '%s' is listed twice" % [fw, path])
			paths[path] = true
			v.opt_str(f, "text", fw, MAX_FILE_TEXT, false)
			v.opt_str(f, "owner", fw, 24)
			v.time_str(f, "mtime", fw, false)
			v.time_str(f, "ctime", fw, false)
			v.opt_int(f, "expires_at", fw, 1, 2880, 1)
			v.opt_bool(f, "sort_lines", fw)
			if f.has("meta"):
				var meta := v.obj(f["meta"], fw + ".meta")
				if meta.size() > 8:
					v.errs.append("%s: at most 8 metadata fields" % fw)
				for k in meta:
					if typeof(meta[k]) != TYPE_STRING or meta[k].length() > 120 or str(k).length() > 24:
						v.errs.append("%s: metadata values must be short text" % fw)
			if f.has("noise"):
				var nz := v.obj(f["noise"], fw + ".noise")
				var count := v.opt_int(nz, "count", fw + ".noise", 1, MAX_NOISE_PER_FILE, 0)
				noise_total += count
				v.time_str(nz, "from", fw + ".noise", true)
				v.time_str(nz, "to", fw + ".noise", true)
				var lines := v.list(nz, "lines", fw + ".noise", 1, 40)
				for line in lines:
					if typeof(line) != TYPE_STRING or line.length() > 300:
						v.errs.append("%s: noise lines must be text up to 300 characters" % fw)
				if nz.has("pools"):
					var pools := v.obj(nz["pools"], fw + ".noise.pools")
					for pname in pools:
						var pv: Variant = pools[pname]
						var ok_pool := false
						if typeof(pv) == TYPE_ARRAY and pv.size() >= 1 and pv.size() <= 60:
							ok_pool = true
							for item in pv:
								if typeof(item) != TYPE_STRING:
									ok_pool = false
						elif typeof(pv) == TYPE_DICTIONARY and pv.size() == 1:
							if pv.has("ip"):
								ok_pool = typeof(pv["ip"]) == TYPE_STRING and is_doc_range(pv["ip"])
							elif pv.has("int"):
								ok_pool = typeof(pv["int"]) == TYPE_ARRAY and pv["int"].size() == 2 and typeof(pv["int"][0]) == TYPE_INT and typeof(pv["int"][1]) == TYPE_INT
						if not ok_pool:
							v.errs.append("%s: pool '%s' must be a list of text, {\"ip\": documentation range} or {\"int\": [low, high]}" % [fw, pname])
		host_files[hid] = paths
	if noise_total > MAX_NOISE_TOTAL:
		v.errs.append("mission: more than %d noise lines in total" % MAX_NOISE_TOTAL)
	for i in v.list(m, "links", "mission", 0, 40).size():
		var l: Variant = m["links"][i]
		if typeof(l) != TYPE_ARRAY or l.size() != 2 or not (host_files.has(str(l[0])) or str(l[0]) == HOME_HOST) or not (host_files.has(str(l[1])) or str(l[1]) == HOME_HOST):
			v.errs.append("links[%d]: must be [host id, host id]" % i)

	# Events (checked before evidence, which may point at files that events create) -------------
	for i in v.list(m, "events", "mission", 0, 40).size():
		var where := "events[%d]" % i
		var e := v.obj(m["events"][i], where)
		v.req_str(e, "id", where, 40)
		v.opt_int(e, "at", where, 0, 2880, 0)
		v.errs.append_array(Conditions.check(e.get("when"), where + ".when"))
		for j in v.list(e, "do", where, 1, 10).size():
			var aw := "%s.do[%d]" % [where, j]
			var a := v.obj(e["do"][j], aw)
			if a.size() != 1:
				v.errs.append("%s: one action per entry" % aw)
				continue
			var kind := str(a.keys()[0])
			match kind:
				"add_file", "delete_file":
					var spec := v.obj(a[kind], aw)
					var hid := v.req_str(spec, "host", aw, 30)
					var path := v.req_str(spec, "path", aw, 200)
					if not host_files.has(hid):
						v.errs.append("%s: unknown host '%s'" % [aw, hid])
					elif not is_valid_path(path):
						v.errs.append("%s: bad path '%s'" % [aw, path])
					elif kind == "add_file":
						v.opt_str(spec, "text", aw, MAX_FILE_TEXT, false)
						v.opt_str(spec, "owner", aw, 24)
						host_files[hid][path] = true
				"set_flag":
					var sf := v.obj(a[kind], aw)
					v.req_str(sf, "name", aw, 40)
				"notice":
					if typeof(a[kind]) != TYPE_STRING or a[kind].length() > 300:
						v.errs.append("%s: 'notice' must be text up to 300 characters" % aw)
				_:
					v.errs.append("%s: unknown action '%s'" % [aw, kind])

	# Messages ------------------------------------------------------------------------------------
	var msg_ids := {}
	var msg_choices := {}
	for i in v.list(m, "messages", "mission", 1, 60).size():
		var where := "messages[%d]" % i
		var msg := v.obj(m["messages"][i], where)
		var id := v.req_str(msg, "id", where, 40)
		if not _is_id(id) or msg_ids.has(id):
			v.errs.append("%s: 'id' must be a unique id" % where)
		msg_ids[id] = true
		v.req_str(msg, "thread", where, 40)
		var ch := v.opt_str(msg, "channel", where, 10)
		if ch != "" and not CHANNELS.has(ch):
			v.errs.append("%s: 'channel' must be mail or chat" % where)
		v.req_str(msg, "from", where, 60)
		v.opt_str(msg, "subject", where, 100)
		v.opt_int(msg, "at", where, 0, 2880, 0)
		v.req_str(msg, "body", where, 4000, false)
		v.errs.append_array(Conditions.check(msg.get("when"), where + ".when"))
		var cids := {}
		for j in v.list(msg, "choices", where, 0, 4).size():
			var cw := "%s.choices[%d]" % [where, j]
			var c := v.obj(msg["choices"][j], cw)
			var cid := v.req_str(c, "id", cw, 40)
			if not _is_id(cid) or cids.has(cid):
				v.errs.append("%s: 'id' must be a unique id" % cw)
			cids[cid] = true
			v.req_str(c, "label", cw, 140)
			v.opt_str(c, "reply", cw, 1200, false)
			v.opt_int(c, "minutes", cw, 0, 120, 2)
			v.rep(c, "rep", cw)
			if c.has("set"):
				var s := v.obj(c["set"], cw + ".set")
				for k in s:
					if not [TYPE_BOOL, TYPE_INT].has(typeof(s[k])):
						v.errs.append("%s: flags are true, false or whole numbers" % cw)
		msg_choices[id] = cids

	# Evidence ------------------------------------------------------------------------------------
	var ev_ids := {}
	for i in v.list(m, "evidence", "mission", 0, 60).size():
		var where := "evidence[%d]" % i
		var e := v.obj(m["evidence"][i], where)
		var id := v.req_str(e, "id", where, 40)
		if not _is_id(id) or ev_ids.has(id):
			v.errs.append("%s: 'id' must be a unique id" % where)
		ev_ids[id] = true
		var hid := v.req_str(e, "host", where, 30)
		var path := v.req_str(e, "path", where, 200)
		if not host_files.has(hid):
			v.errs.append("%s: unknown host '%s'" % [where, hid])
		elif not host_files[hid].has(path):
			v.errs.append("%s: '%s' is not a file of host '%s'" % [where, path, hid])
		v.opt_str(e, "line_contains", where, 200)
		v.req_str(e, "label", where, 90)
		var kind := v.opt_str(e, "kind", where, 10)
		if kind != "" and not EVIDENCE_KINDS.has(kind):
			v.errs.append("%s: 'kind' must be one of %s" % [where, ", ".join(EVIDENCE_KINDS)])

	# Questions -------------------------------------------------------------------------------------
	var q_ids := {}
	for i in v.list(m, "questions", "mission", 1, 10).size():
		var where := "questions[%d]" % i
		var q := v.obj(m["questions"][i], where)
		var id := v.req_str(q, "id", where, 40)
		if not _is_id(id) or q_ids.has(id):
			v.errs.append("%s: 'id' must be a unique id" % where)
		q_ids[id] = true
		v.req_str(q, "prompt", where, 220)
		var kind := v.req_str(q, "kind", where, 10)
		if not QUESTION_KINDS.has(kind):
			v.errs.append("%s: 'kind' must be text, choice, time or number" % where)
		var answers := v.list(q, "answer", where, 1, 8)
		for a in answers:
			if typeof(a) != TYPE_STRING or a.strip_edges().is_empty() or a.length() > 200:
				v.errs.append("%s: answers must be non-empty text" % where)
		if kind == "choice":
			var opts := v.list(q, "options", where, 2, 6)
			for o in opts:
				if typeof(o) != TYPE_STRING or o.strip_edges().is_empty() or o.length() > 160:
					v.errs.append("%s: options must be non-empty text" % where)
			for a in answers:
				if typeof(a) == TYPE_STRING and not a.contains("{{") and not opts.has(a):
					v.errs.append("%s: the answer '%s' is not one of the options" % [where, a])
		for ev in v.list(q, "evidence", where, 0, 8):
			if not ev_ids.has(str(ev)):
				v.errs.append("%s: unknown evidence '%s'" % [where, ev])
		v.opt_int(q, "points", where, 1, 50, 10)
		v.opt_bool(q, "fatal", where)
		v.opt_str(q, "hint", where, 200)

	# Outcomes ------------------------------------------------------------------------------------
	var outcomes := v.list(m, "outcomes", "mission", 1, 10)
	var out_ids := {}
	for i in outcomes.size():
		var where := "outcomes[%d]" % i
		var o := v.obj(outcomes[i], where)
		var id := v.req_str(o, "id", where, 40)
		if not _is_id(id) or out_ids.has(id):
			v.errs.append("%s: 'id' must be a unique id" % where)
		out_ids[id] = true
		v.req_str(o, "title", where, 80)
		v.req_str(o, "text", where, 2400, false)
		v.opt_str(o, "stamp", where, 24)
		v.opt_str(o, "ending", where, 40)
		v.rep(o, "rep", where)
		v.opt_int(o, "xp", where, 0, 300, 0)
		v.opt_bool(o, "failed", where)
		v.errs.append_array(Conditions.check(o.get("when"), where + ".when"))
		if o.has("campaign_flags"):
			var cf := v.obj(o["campaign_flags"], where + ".campaign_flags")
			for k in cf:
				if typeof(cf[k]) != TYPE_BOOL:
					v.errs.append("%s: campaign flags are true or false" % where)
		var catch_all: bool = o.get("when") == null or (typeof(o.get("when")) == TYPE_DICTIONARY and o["when"].is_empty())
		if catch_all and i != outcomes.size() - 1:
			v.errs.append("%s: only the last outcome may have no condition" % where)
		if i == outcomes.size() - 1 and not catch_all:
			v.errs.append("%s: the last outcome must have no condition, so every case ends somewhere" % where)

	# Tutorial and walkthrough --------------------------------------------------------------------
	for i in v.list(m, "tutorial", "mission", 0, 16).size():
		var where := "tutorial[%d]" % i
		var t := v.obj(m["tutorial"][i], where)
		v.req_str(t, "text", where, 240, false)
		v.errs.append_array(Conditions.check(t.get("done_when"), where + ".done_when"))
	for i in v.list(m, "walkthrough", "mission", 0, 300).size():
		var where := "walkthrough[%d]" % i
		var s := v.obj(m["walkthrough"][i], where)
		if s.size() != 1:
			v.errs.append("%s: one step per entry" % where)
			continue
		var kind := str(s.keys()[0])
		var arg: Variant = s[kind]
		match kind:
			"cmd", "read", "expect":
				if typeof(arg) != TYPE_STRING or arg.length() > 400:
					v.errs.append("%s: '%s' needs text" % [where, kind])
				elif kind == "read" and not msg_ids.has(arg):
					v.errs.append("%s: unknown message '%s'" % [where, arg])
				elif kind == "expect" and not out_ids.has(arg):
					v.errs.append("%s: unknown outcome '%s'" % [where, arg])
			"choose":
				if typeof(arg) != TYPE_ARRAY or arg.size() != 2 or not msg_choices.has(str(arg[0])) or not msg_choices[str(arg[0])].has(str(arg[1])):
					v.errs.append("%s: 'choose' needs [message id, choice id] that exist" % where)
			"answer":
				if typeof(arg) != TYPE_ARRAY or arg.size() != 2 or not q_ids.has(str(arg[0])) or typeof(arg[1]) != TYPE_STRING:
					v.errs.append("%s: 'answer' needs [question id, text]" % where)
			"tag_grep":
				if typeof(arg) != TYPE_ARRAY or arg.size() != 2 or typeof(arg[0]) != TYPE_STRING or typeof(arg[1]) != TYPE_STRING:
					v.errs.append("%s: 'tag_grep' needs [path, text]" % where)
			"file":
				if typeof(arg) != TYPE_BOOL:
					v.errs.append("%s: 'file' needs true" % where)
			_:
				v.errs.append("%s: unknown step '%s'" % [where, kind])

	# Templates may only name declared variables (noise lines may also use "t" and their pools) ---
	_check_templates(m, var_names, v.errs)
	if v.text_total > MAX_TEXT_TOTAL:
		v.errs.append("mission: more than %d characters of text" % MAX_TEXT_TOTAL)
	return {"ok": v.errs.is_empty(), "errors": v.errs, "mission": m if v.errs.is_empty() else {}}


static func _check_templates(m: Dictionary, var_names: Dictionary, errs: PackedStringArray) -> void:
	var seen := {}
	_walk_strings(m, "mission", var_names, errs, seen, {})


static func _walk_strings(v: Variant, where: String, var_names: Dictionary, errs: PackedStringArray, seen: Dictionary, extra: Dictionary) -> void:
	match typeof(v):
		TYPE_STRING:
			for n in template_names(v, errs, where):
				if not var_names.has(n) and not extra.has(n) and not seen.has(where + n):
					seen[where + n] = true
					errs.append("%s: '{{%s}}' is not a declared variable" % [where, n])
		TYPE_ARRAY:
			for i in v.size():
				_walk_strings(v[i], where, var_names, errs, seen, extra)
		TYPE_DICTIONARY:
			var local := extra
			if v.has("lines") and v.has("pools") and typeof(v["pools"]) == TYPE_DICTIONARY:
				local = extra.duplicate()
				local["t"] = true
				for p in v["pools"]:
					local[str(p)] = true
			elif v.has("lines") and v.has("count"):
				local = extra.duplicate()
				local["t"] = true
			for k in v:
				var sub := where
				if k == "id" or k == "name":
					continue
				if typeof(v.get("id")) == TYPE_STRING:
					sub = where + "/" + str(v["id"])
				_walk_strings(v[k], sub, var_names, errs, seen, local)
