## Player settings in user://settings.cfg, an INI file read by a small parser of our own that accepts
## only numbers, true/false and quoted text (no engine object syntax). Every value is type- and
## range-checked; anything invalid falls back to its default and is reported.
class_name SettingsStore
extends RefCounted

const PATH := "user://settings.cfg"
## The settings file in use. Tests point this at a scratch file.
static var path: String = PATH
const RESOLUTIONS: PackedStringArray = ["1280x720", "1600x900", "1920x1080", "2560x1440"]
const WINDOW_MODES: PackedStringArray = ["windowed", "fullscreen"]
const UI_SCALES: PackedFloat32Array = [0.9, 1.0, 1.15, 1.3]
const DEFAULTS := {
	"audio/master": 0.8, "audio/music": 0.5, "audio/sfx": 0.8,
	"video/window_mode": "windowed", "video/resolution": "1600x900", "video/ui_scale": 1.0,
	"game/refresh_flash": true, "game/tutorial_hints": true,
}
const ORDER: PackedStringArray = ["audio/master", "audio/music", "audio/sfx", "video/window_mode", "video/resolution", "video/ui_scale", "game/refresh_flash", "game/tutorial_hints"]


static func defaults() -> Dictionary:
	return DEFAULTS.duplicate()


static func is_valid(key: String, v: Variant) -> bool:
	match key:
		"audio/master", "audio/music", "audio/sfx":
			return (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and float(v) >= 0.0 and float(v) <= 1.0
		"video/window_mode":
			return typeof(v) == TYPE_STRING and WINDOW_MODES.has(v)
		"video/resolution":
			return typeof(v) == TYPE_STRING and RESOLUTIONS.has(v)
		"video/ui_scale":
			if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
				return false
			for s in UI_SCALES:
				if absf(float(v) - s) < 0.001:
					return true
			return false
		"game/refresh_flash", "game/tutorial_hints":
			return typeof(v) == TYPE_BOOL
	return false


## Parses settings text. Returns {"settings": Dictionary (complete), "rejected": PackedStringArray}.
static func parse(text: String) -> Dictionary:
	var s := defaults()
	var rejected := PackedStringArray()
	var section := ""
	var n := 0
	for raw in text.split("\n"):
		n += 1
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with(";") or line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			section = line.substr(1, line.length() - 2).strip_edges()
			continue
		var eq := line.find("=")
		if eq <= 0:
			rejected.append("line %d is not key=value" % n)
			continue
		var key := section + "/" + line.substr(0, eq).strip_edges()
		var vs := line.substr(eq + 1).strip_edges()
		var v: Variant = null
		if vs == "true" or vs == "false":
			v = vs == "true"
		elif vs.length() >= 2 and vs.begins_with("\"") and vs.ends_with("\"") and not vs.substr(1, vs.length() - 2).contains("\""):
			v = vs.substr(1, vs.length() - 2)
		elif vs.is_valid_float():
			v = vs.to_float()
		if not DEFAULTS.has(key):
			rejected.append("unknown setting '%s'" % key)
			continue
		if v == null or not is_valid(key, v):
			rejected.append("'%s' has an invalid value" % key)
			continue
		s[key] = float(v) if typeof(DEFAULTS[key]) == TYPE_FLOAT else v
	return {"settings": s, "rejected": rejected}


static func serialize(s: Dictionary) -> String:
	var lines := PackedStringArray(["; Ronin: Zero Day settings"])
	var section := ""
	for key in ORDER:
		var sec := key.get_slice("/", 0)
		if sec != section:
			lines.append("")
			lines.append("[%s]" % sec)
			section = sec
		var v: Variant = s.get(key, DEFAULTS[key])
		var vs := ""
		match typeof(v):
			TYPE_BOOL:
				vs = "true" if v else "false"
			TYPE_STRING:
				vs = "\"%s\"" % v
			_:
				vs = "%.3f" % float(v)
		lines.append("%s=%s" % [key.get_slice("/", 1), vs])
	return "\n".join(lines) + "\n"


## Returns {"settings", "rejected", "error"}; a missing file gives the defaults without an error.
static func load_settings() -> Dictionary:
	var r := FileIO.read_text(path)
	if not r["ok"]:
		return {"settings": defaults(), "rejected": PackedStringArray(), "error": "" if r["error"] == "missing" else str(r["error"])}
	var p := parse(r["text"])
	p["error"] = ""
	return p


static func save_settings(s: Dictionary) -> Dictionary:
	var clean := defaults()
	for key in DEFAULTS:
		if s.has(key) and is_valid(key, s[key]):
			clean[key] = s[key]
	return FileIO.write_atomic(path, serialize(clean), false)
