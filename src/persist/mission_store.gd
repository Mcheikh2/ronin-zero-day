## Mission files: the bundled campaign (res://missions, listed in index.json) and missions made in
## the editor (user://missions/<id>.json). Every file goes through MissionSchema before use.
class_name MissionStore
extends RefCounted

const BUNDLED_INDEX := "res://missions/index.json"
const BUNDLED_DIR := "res://missions"
const USER_DIR := "user://missions"
const MAX_TEXT := 1500000

## Where editor missions live. Tests point this at a scratch folder.
static var user_dir: String = USER_DIR


## Returns {"ok", "errors": PackedStringArray, "mission": Dictionary}.
static func parse_text(text: String) -> Dictionary:
	if text.length() > MAX_TEXT:
		return {"ok": false, "errors": PackedStringArray(["the mission file is larger than %d characters" % MAX_TEXT]), "mission": {}}
	var p := TextUtil.parse_json(text)
	if not p["ok"]:
		return {"ok": false, "errors": PackedStringArray([p["error"]]), "mission": {}}
	return MissionSchema.validate(p["data"])


## Returns {"missions": Array, "errors": PackedStringArray}.
static func load_bundled() -> Dictionary:
	var out: Array = []
	var errors := PackedStringArray()
	var idx := FileIO.read_text(BUNDLED_INDEX)
	if not idx["ok"]:
		errors.append("missions/index.json: " + str(idx["error"]))
		return {"missions": out, "errors": errors}
	var p := TextUtil.parse_json(idx["text"])
	if not p["ok"] or typeof(p["data"]) != TYPE_DICTIONARY or typeof(p["data"].get("missions")) != TYPE_ARRAY:
		errors.append("missions/index.json is malformed")
		return {"missions": out, "errors": errors}
	for name in p["data"]["missions"]:
		if typeof(name) != TYPE_STRING or not MissionSchema._is_id(str(name).get_basename()) or str(name).get_extension() != "json":
			errors.append("missions/index.json lists a bad file name")
			continue
		var r := FileIO.read_text(BUNDLED_DIR + "/" + str(name))
		if not r["ok"]:
			errors.append("%s: %s" % [name, r["error"]])
			continue
		var v := parse_text(r["text"])
		if v["ok"]:
			out.append(v["mission"])
		else:
			for e in v["errors"]:
				errors.append("%s: %s" % [name, e])
	return {"missions": out, "errors": errors}


static func user_path(id: String) -> String:
	return "%s/%s.json" % [user_dir, id]


## Returns {"missions": Array, "errors": PackedStringArray}.
static func load_user() -> Dictionary:
	var out: Array = []
	var errors := PackedStringArray()
	for name in FileIO.list(user_dir, "json"):
		var r := FileIO.read_text(user_dir + "/" + name)
		if not r["ok"]:
			errors.append("%s: %s" % [name, r["error"]])
			continue
		var v := parse_text(r["text"])
		if v["ok"]:
			out.append(v["mission"])
		else:
			errors.append("%s: %s" % [name, v["errors"][0] if v["errors"].size() > 0 else "invalid"])
	return {"missions": out, "errors": errors}


## Saves a validated mission as user://missions/<id>.json. Returns {"ok", "error", "path"}.
static func save_user(mission: Dictionary) -> Dictionary:
	var v := MissionSchema.validate(mission)
	if not v["ok"]:
		return {"ok": false, "error": "the mission does not validate: " + str(v["errors"][0]), "path": ""}
	var id := str(v["mission"]["id"])
	var path := user_path(id)
	var r := FileIO.write_atomic(path, JSON.stringify(mission, "  ", false), true)
	return {"ok": r["ok"], "error": r["error"], "path": path}
