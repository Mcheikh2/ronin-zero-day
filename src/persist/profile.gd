## Where the game keeps a player's files. A normal run uses user://saves, user://missions and
## user://settings.cfg. The capture tour switches to a named profile under user://profiles/<name>/
## that is emptied first, so taking screenshots never reads or changes a player's own files.
class_name StorageProfile
extends RefCounted

const ROOT := "user://profiles"


static func use_default() -> void:
	SaveStore.dir = SaveStore.DIR
	MissionStore.user_dir = MissionStore.USER_DIR
	SettingsStore.path = SettingsStore.PATH


## Switches to an emptied profile. The name is lower-case letters, digits and dashes. Returns false
## (and changes nothing) for any other name.
static func use_fresh(profile: String) -> bool:
	if profile.is_empty() or profile.length() > 32:
		return false
	for i in profile.length():
		var c := profile.unicode_at(i)
		if not ((c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 45):
			return false
	var root := ROOT + "/" + profile
	for sub in ["saves", "missions"]:
		var d: String = root + "/" + sub
		for ext in ["json", "bak", "tmp"]:
			for f in FileIO.list(d, ext):
				FileIO.remove(d + "/" + f)
	for f in ["settings.cfg", "settings.cfg.tmp", "settings.cfg.bak"]:
		FileIO.remove(root + "/" + f)
	SaveStore.dir = root + "/saves"
	MissionStore.user_dir = root + "/missions"
	SettingsStore.path = root + "/settings.cfg"
	return true
