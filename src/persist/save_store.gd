## Versioned save files in user://saves. A file holds {format, version, saved_at, checksum, payload};
## the checksum is the SHA-256 of the canonical JSON of everything else, so any edit is detected. Damaged, truncated, wrong-typed and
## newer files are refused with a message (Session.load_save then checks every field and replays the
## open case). Writes go through FileIO.write_atomic, which keeps the previous file as a .bak.
class_name SaveStore
extends RefCounted

const FORMAT := "ronin-zero-day-save"
const VERSION := 1
const DIR := "user://saves"
const SLOTS: PackedStringArray = ["autosave", "slot1", "slot2", "slot3"]

## Where slots live. Tests point this at a scratch folder so they never touch a player's saves.
static var dir: String = DIR


static func path_of(slot: String) -> String:
	return "%s/%s.json" % [dir, slot]


static func checksum(version: int, saved_at: String, payload: Dictionary) -> String:
	return TextUtil.canonical_json({"format": FORMAT, "version": version, "saved_at": saved_at, "payload": TextUtil.normalize(payload)}).sha256_text()


static func encode(payload: Dictionary, saved_at: String) -> String:
	var doc := {"format": FORMAT, "version": VERSION, "saved_at": saved_at,
		"checksum": checksum(VERSION, saved_at, payload), "payload": payload}
	return JSON.stringify(TextUtil.normalize(doc), "  ", true)


## Returns {"ok", "payload", "saved_at", "error"}.
static func decode(text: String) -> Dictionary:
	var fail := func(msg: String) -> Dictionary: return {"ok": false, "payload": {}, "saved_at": "", "error": msg}
	if text.strip_edges().is_empty():
		return fail.call("the file is empty")
	var p := TextUtil.parse_json(text)
	if not p["ok"]:
		return fail.call("the file is damaged or cut short (%s)" % p["error"])
	var doc: Variant = p["data"]
	if typeof(doc) != TYPE_DICTIONARY:
		return fail.call("the file is not a save (wrong type)")
	if doc.get("format") != FORMAT:
		return fail.call("the file is not a Ronin: Zero Day save")
	if typeof(doc.get("version")) != TYPE_INT:
		return fail.call("the save has no version number")
	if doc["version"] > VERSION:
		return fail.call("the save was made by a newer version of the game (save version %d, this game reads %d)" % [doc["version"], VERSION])
	if doc["version"] < 1:
		return fail.call("the save version is invalid")
	if typeof(doc.get("payload")) != TYPE_DICTIONARY or typeof(doc.get("checksum")) != TYPE_STRING or typeof(doc.get("saved_at")) != TYPE_STRING:
		return fail.call("the save is missing parts or has wrong types")
	if checksum(doc["version"], doc["saved_at"], doc["payload"]) != doc["checksum"]:
		return fail.call("the save's checksum does not match: it was damaged or edited")
	return {"ok": true, "payload": doc["payload"], "saved_at": doc["saved_at"], "error": ""}


static func save(slot: String, payload: Dictionary, saved_at: String) -> Dictionary:
	if not SLOTS.has(slot):
		return {"ok": false, "error": "unknown slot"}
	return FileIO.write_atomic(path_of(slot), encode(payload, saved_at), true)


## Reads and checks a slot (or its .bak backup). Returns {"ok", "payload", "saved_at", "error"}.
static func load_slot(slot: String, from_backup: bool = false) -> Dictionary:
	if not SLOTS.has(slot):
		return {"ok": false, "payload": {}, "saved_at": "", "error": "unknown slot"}
	var path := path_of(slot) + (".bak" if from_backup else "")
	var r := FileIO.read_text(path)
	if not r["ok"]:
		var why: String = "no save here" if r["error"] == "missing" else "the file cannot be read: " + str(r["error"])
		return {"ok": false, "payload": {}, "saved_at": "", "error": why}
	return decode(r["text"])


static func has_backup(slot: String) -> bool:
	return FileIO.exists(path_of(slot) + ".bak")


static func exists(slot: String) -> bool:
	return FileIO.exists(path_of(slot))


static func delete(slot: String) -> void:
	FileIO.remove(path_of(slot))
	FileIO.remove(path_of(slot) + ".bak")
