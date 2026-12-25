## Shared helpers for the test suites (not part of the game).
extends RefCounted


## The fixture mission, loaded through the game's own loader and validator.
static func fixture() -> Dictionary:
	var r := FileIO.read_text("res://tests/fixtures/fixture_mission.json")
	assert(r["ok"])
	var v := MissionStore.parse_text(r["text"])
	if not v["ok"]:
		push_error("fixture does not validate: " + "; ".join(v["errors"]))
		return {}
	return v["mission"]


static func bundled() -> Array:
	return MissionStore.load_bundled()["missions"]


static func mission(id: String) -> Dictionary:
	for m in bundled():
		if m["id"] == id:
			return m
	return {}


## Runs a command line on a case and returns the result dictionary.
static func run(cs: CaseState, line: String) -> Dictionary:
	return cs.apply({"type": "cmd", "line": line})


## Output lines of a command joined by newlines.
static func out(cs: CaseState, line: String) -> String:
	return "\n".join(run(cs, line)["lines"])


## Deletes a scratch folder under user://test-tmp (tests only; never a player's data).
static func wipe(dir: String) -> void:
	assert(dir.begins_with("user://test-tmp"))
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		wipe(dir + "/" + sub)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)


## A mission's walkthrough without its final expectation, with steps swapped by their JSON text.
static func steps(m: Dictionary, swap: Dictionary = {}) -> Array:
	var out: Array = []
	for s in m["walkthrough"]:
		if s.has("expect"):
			continue
		var key := JSON.stringify(s)
		if swap.has(key):
			if swap[key] != null:
				out.append(swap[key])
		else:
			out.append(s)
	return out
