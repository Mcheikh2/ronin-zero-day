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
