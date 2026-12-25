## The game's only file access. Every path must start with user:// or res:// and may not contain "..";
## anything else is refused before the engine sees it. Writes are atomic: a temporary file is written,
## read back and checked, the previous file is kept as a .bak backup, then the temporary file is
## renamed into place.
class_name FileIO
extends RefCounted

const MAX_READ := 4 * 1024 * 1024


## True for paths this game may touch: user:// or res://, no "..", no backslashes, no drive letters.
static func is_sandboxed(path: String) -> bool:
	if not (path.begins_with("user://") or path.begins_with("res://")):
		return false
	var rest := path.substr(path.find("://") + 3)
	if rest.contains("..") or rest.contains("\\") or rest.contains(":") or rest.begins_with("/"):
		return false
	for i in path.length():
		if path.unicode_at(i) < 32:
			return false
	return true


## Reads a text file. Returns {"ok", "text", "error"}; refuses files that are not valid UTF-8.
static func read_text(path: String) -> Dictionary:
	if not is_sandboxed(path):
		return {"ok": false, "text": "", "error": "refused path"}
	if not FileAccess.file_exists(path):
		return {"ok": false, "text": "", "error": "missing"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "text": "", "error": "cannot open (error %d)" % FileAccess.get_open_error()}
	var size := f.get_length()
	if size > MAX_READ:
		return {"ok": false, "text": "", "error": "too large (%d bytes)" % size}
	var bytes := f.get_buffer(size)
	f.close()
	if not TextUtil.is_valid_utf8(bytes):
		return {"ok": false, "text": "", "error": "not UTF-8 text (damaged)"}
	return {"ok": true, "text": bytes.get_string_from_utf8(), "error": ""}


static func exists(path: String) -> bool:
	return is_sandboxed(path) and FileAccess.file_exists(path)


static func ensure_dir(dir: String) -> bool:
	if not is_sandboxed(dir) or not dir.begins_with("user://"):
		return false
	if DirAccess.dir_exists_absolute(dir):
		return true
	return DirAccess.make_dir_recursive_absolute(dir) == OK


## Atomic write with backup. Returns {"ok", "error"}.
static func write_atomic(path: String, text: String, keep_backup: bool = true) -> Dictionary:
	if not is_sandboxed(path) or not path.begins_with("user://"):
		return {"ok": false, "error": "refused path"}
	if not ensure_dir(path.get_base_dir()):
		return {"ok": false, "error": "cannot create " + path.get_base_dir()}
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "cannot write (error %d)" % FileAccess.get_open_error()}
	f.store_string(text)
	f.flush()
	f.close()
	var back := read_text(tmp)
	if not back["ok"] or back["text"] != text:
		DirAccess.remove_absolute(tmp)
		return {"ok": false, "error": "the written file did not read back the same"}
	var bak := path + ".bak"
	if FileAccess.file_exists(path):
		if keep_backup:
			if FileAccess.file_exists(bak):
				DirAccess.remove_absolute(bak)
			if DirAccess.rename_absolute(path, bak) != OK:
				DirAccess.remove_absolute(tmp)
				return {"ok": false, "error": "cannot keep the backup"}
		else:
			DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(tmp, path) != OK:
		if keep_backup and FileAccess.file_exists(bak) and not FileAccess.file_exists(path):
			DirAccess.rename_absolute(bak, path)
		return {"ok": false, "error": "cannot move the new file into place"}
	return {"ok": true, "error": ""}


static func remove(path: String) -> bool:
	if not is_sandboxed(path) or not path.begins_with("user://") or not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


## File names (not paths) in a directory with the given extension, sorted.
static func list(dir: String, ext: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not is_sandboxed(dir) or not DirAccess.dir_exists_absolute(dir):
		return out
	for name in DirAccess.get_files_at(dir):
		if name.get_extension() == ext:
			out.append(name)
	out.sort()
	return out
