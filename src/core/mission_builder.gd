## Turns a validated mission and a seed into case data: seeded variables, filled templates, host file
## trees with generated benign log noise. Random numbers come from one RandomNumberGenerator used in a
## fixed order (variables, then hosts and files in data order), so a seed always gives the same case.
class_name MissionBuilder
extends RefCounted

const DEFAULT_FILE_AGE := 3600  ## files without an mtime were last changed an hour before the case starts


## Resolves the mission's variables in their declared order.
static func resolve_vars(mission: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var vars: Dictionary = {}
	for d in mission.get("vars", []):
		var name: String = d["name"]
		if d.has("choose"):
			var opts: Array = d["choose"]
			vars[name] = fill(str(opts[rng.randi_range(0, opts.size() - 1)]), vars)
		elif d.has("int"):
			vars[name] = str(rng.randi_range(int(d["int"][0]), int(d["int"][1])))
		elif d.has("ip"):
			vars[name] = random_address(str(d["ip"]), rng)
		elif d.has("time"):
			var t0 := TextUtil.parse_time(str(d["time"][0]))
			var t1 := TextUtil.parse_time(str(d["time"][1]))
			var span := maxi((t1 - t0) / 60, 0)
			var t := t0 + rng.randi_range(0, span) * 60 + rng.randi_range(0, 59)
			vars[name] = TextUtil.format_time(t)
		elif d.has("encode"):
			var e: Dictionary = d["encode"]
			var r := Ciphers.encode(str(e["cipher"]), fill(str(e.get("key", "")), vars), fill(str(e["text"]), vars))
			vars[name] = str(r["text"]) if r["ok"] else "[encode error: %s]" % r["error"]
		elif d.has("value"):
			vars[name] = fill(str(d["value"]), vars)
		elif d.has("sha256"):
			vars[name] = fill(str(d["sha256"]), vars).sha256_text()
	return vars


## "203.0.113.0/24" -> "203.0.113.<2..254>"
static func random_address(cidr: String, rng: RandomNumberGenerator) -> String:
	return cidr.get_slice("0/24", 0) + str(rng.randi_range(2, 254))


static func _apply_filter(value: String, f: String) -> String:
	var fname := f.get_slice(":", 0)
	match fname:
		"upper":
			return value.to_upper()
		"lower":
			return value.to_lower()
		"hm", "hms", "date", "plus", "minus":
			var t := TextUtil.parse_time(value)
			if t < 0:
				return value
			match fname:
				"hm":
					return TextUtil.format_time(t, false).substr(11, 5)
				"hms":
					return TextUtil.format_time(t).substr(11, 8)
				"date":
					return TextUtil.format_time(t).substr(0, 10)
				"plus":
					return TextUtil.format_time(t + f.get_slice(":", 1).to_int() * 60)
				"minus":
					return TextUtil.format_time(t - f.get_slice(":", 1).to_int() * 60)
	return value


## Fills "{{name}}" and "{{name|filter|filter:arg}}" from vars (then extra). Unknown names stay as written.
static func fill(template: String, vars: Dictionary, extra: Dictionary = {}) -> String:
	if not template.contains("{{"):
		return template
	var out := PackedStringArray()
	var pos := 0
	while true:
		var a := template.find("{{", pos)
		if a < 0:
			out.append(template.substr(pos))
			break
		var b := template.find("}}", a + 2)
		if b < 0:
			out.append(template.substr(pos))
			break
		out.append(template.substr(pos, a - pos))
		var inner := template.substr(a + 2, b - a - 2).strip_edges()
		var parts := inner.split("|")
		var key := parts[0].strip_edges()
		if extra.has(key) or vars.has(key):
			var value := str(extra[key]) if extra.has(key) else str(vars[key])
			for i in range(1, parts.size()):
				value = _apply_filter(value, parts[i].strip_edges())
			out.append(value)
		else:
			out.append(template.substr(a, b - a + 2))
		pos = b + 2
	return "".join(out)


## Deep template fill of strings in arrays and dictionaries (used for messages, questions, outcomes).
static func fill_deep(v: Variant, vars: Dictionary) -> Variant:
	match typeof(v):
		TYPE_STRING:
			return fill(v, vars)
		TYPE_ARRAY:
			var out: Array = []
			for item in v:
				out.append(fill_deep(item, vars))
			return out
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			for k in v:
				d[k] = fill_deep(v[k], vars)
			return d
	return v


## Builds one host's file tree. Noise lines are generated in file order with the shared rng.
static func build_host(host: Dictionary, vars: Dictionary, rng: RandomNumberGenerator, start_unix: int) -> VirtualFS:
	var fs := VirtualFS.new(str(host["id"]))
	for f in host.get("files", []):
		var text := fill(str(f.get("text", "")), vars)
		if f.has("noise"):
			text = _with_noise(text, f["noise"], vars, rng)
		if bool(f.get("sort_lines", false)):
			var lines := text.split("\n", false)
			lines.sort()
			text = "\n".join(lines)
		var mtime := start_unix - DEFAULT_FILE_AGE
		if f.has("mtime"):
			var t := TextUtil.parse_time(fill(str(f["mtime"]), vars))
			if t >= 0:
				mtime = t
		var ctime := mtime
		if f.has("ctime"):
			var t2 := TextUtil.parse_time(fill(str(f["ctime"]), vars))
			if t2 >= 0:
				ctime = t2
		var meta: Dictionary = {}
		for k in f.get("meta", {}):
			meta[k] = fill(str(f["meta"][k]), vars)
		fs.write_file(str(f["path"]), text, str(f.get("owner", "root")), mtime, ctime, meta, int(f.get("expires_at", -1)))
	return fs


static func _with_noise(text: String, nz: Dictionary, vars: Dictionary, rng: RandomNumberGenerator) -> String:
	var t0 := TextUtil.parse_time(fill(str(nz["from"]), vars))
	var t1 := TextUtil.parse_time(fill(str(nz["to"]), vars))
	if t0 < 0 or t1 < t0:
		return text
	var templates: Array = nz["lines"]
	var pools: Dictionary = nz.get("pools", {})
	var pool_names: Array = pools.keys()
	pool_names.sort()
	var lines := PackedStringArray()
	if not text.is_empty():
		lines = text.split("\n", false)
	var count := int(nz["count"])
	for i in count:
		var extra: Dictionary = {}
		extra["t"] = TextUtil.format_time(t0 + rng.randi_range(0, t1 - t0))
		for pname in pool_names:
			var pv: Variant = pools[pname]
			if typeof(pv) == TYPE_ARRAY:
				extra[pname] = fill(str(pv[rng.randi_range(0, pv.size() - 1)]), vars)
			elif pv.has("ip"):
				extra[pname] = random_address(str(pv["ip"]), rng)
			else:
				extra[pname] = str(rng.randi_range(int(pv["int"][0]), int(pv["int"][1])))
		var tpl: String = templates[rng.randi_range(0, templates.size() - 1)]
		lines.append(fill(tpl, vars, extra))
	return "\n".join(lines)
