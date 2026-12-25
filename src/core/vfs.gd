## One fictional host's file tree, held in memory as parallel packed arrays.
##
## Paths are fictional Unix-like strings ("/var/log/mail.log"). This class never touches a real file:
## it is plain data, and the isolation test checks that no file API appears in src/core.
class_name VirtualFS
extends RefCounted

const DIR := 0
const FILE := 1

var host_id: String = ""
var names := PackedStringArray()
var parents := PackedInt32Array()
var kinds := PackedByteArray()
var contents := PackedStringArray()
var owners := PackedStringArray()
var mtimes := PackedInt64Array()
var ctimes := PackedInt64Array()
var expires := PackedInt32Array()   ## case minute at which a volatile file disappears; -1 = never
var alive := PackedByteArray()      ## 1 = present, 0 = deleted or expired
var metas: Dictionary = {}          ## node index -> document metadata (author, producer, ...)
var _index: Dictionary = {}         ## path -> node index (deleted nodes stay indexed and can be revived)
var _children: Dictionary = {}      ## node index -> PackedInt32Array of child indices


func _init(p_host_id: String = "") -> void:
	host_id = p_host_id
	_add_node("", -1, DIR, "", "root", 0, 0, -1)
	_index["/"] = 0


## Joins `path` to `cwd` and resolves "." and "..", never climbing above "/".
static func normalize(cwd: String, path: String) -> String:
	var p := path if path.begins_with("/") else cwd + "/" + path
	var out := PackedStringArray()
	for seg in p.split("/", false):
		if seg == ".":
			continue
		if seg == "..":
			if out.size() > 0:
				out.remove_at(out.size() - 1)
			continue
		out.append(seg)
	return "/" + "/".join(out)


static func parent_path(path: String) -> String:
	var i := path.rfind("/")
	if i <= 0:
		return "/"
	return path.substr(0, i)


static func base_name(path: String) -> String:
	if path == "/":
		return "/"
	return path.substr(path.rfind("/") + 1)


func _add_node(node_name: String, parent: int, kind: int, text: String, owner: String, mtime: int, ctime: int, expires_at: int) -> int:
	var i := names.size()
	names.append(node_name)
	parents.append(parent)
	kinds.append(kind)
	contents.append(text)
	owners.append(owner)
	mtimes.append(mtime)
	ctimes.append(ctime)
	expires.append(expires_at)
	alive.append(1)
	if parent >= 0:
		var kids: PackedInt32Array = _children.get(parent, PackedInt32Array())
		kids.append(i)
		_children[parent] = kids
	return i


## Node index of a present file or directory, or -1.
func lookup(path: String) -> int:
	var i: int = _index.get(path, -1)
	if i < 0 or alive[i] == 0:
		return -1
	return i


func is_dir(i: int) -> bool:
	return i >= 0 and kinds[i] == DIR


func is_file(i: int) -> bool:
	return i >= 0 and kinds[i] == FILE


## Creates every missing directory on the way to `path`. Returns the directory's index, or -1 when a
## file is in the way.
func mkdirs(path: String, owner: String = "root", t: int = 0) -> int:
	if path == "/":
		return 0
	var cur := 0
	var built := ""
	for seg in path.split("/", false):
		built += "/" + seg
		var i: int = _index.get(built, -1)
		if i >= 0:
			if kinds[i] != DIR:
				return -1
			if alive[i] == 0:
				alive[i] = 1
			cur = i
			continue
		cur = _add_node(seg, cur, DIR, "", owner, t, t, -1)
		_index[built] = cur
	return cur


## Writes (or overwrites) a file, creating parent directories. Returns the index, or -1 when a
## directory is in the way.
func write_file(path: String, text: String, owner: String = "root", mtime: int = 0, ctime: int = -1, meta: Dictionary = {}, expires_at: int = -1) -> int:
	var parent := mkdirs(parent_path(path), owner, mtime)
	if parent < 0:
		return -1
	var c := mtime if ctime < 0 else ctime
	var i: int = _index.get(path, -1)
	if i >= 0:
		if kinds[i] != FILE:
			return -1
		contents[i] = text
		owners[i] = owner
		mtimes[i] = mtime
		expires[i] = expires_at
		alive[i] = 1
	else:
		i = _add_node(base_name(path), parent, FILE, text, owner, mtime, c, expires_at)
		_index[path] = i
	if meta.is_empty():
		metas.erase(i)
	else:
		metas[i] = meta.duplicate()
	return i


## Marks a file or directory (and everything under it) as deleted.
func remove(path: String) -> bool:
	var i := lookup(path)
	if i <= 0:
		return false
	_mark_deleted(i)
	return true


func _mark_deleted(i: int) -> void:
	alive[i] = 0
	for k in _children.get(i, PackedInt32Array()):
		_mark_deleted(k)


## Present children of a directory, sorted by name.
func children(i: int) -> PackedInt32Array:
	var kids: PackedInt32Array = _children.get(i, PackedInt32Array())
	var present: Array[int] = []
	for k in kids:
		if alive[k] == 1:
			present.append(k)
	present.sort_custom(func(a: int, b: int) -> bool: return names[a] < names[b])
	return PackedInt32Array(present)


func path_of(i: int) -> String:
	if i == 0:
		return "/"
	var segs := PackedStringArray()
	var cur := i
	while cur > 0:
		segs.append(names[cur])
		cur = parents[cur]
	segs.reverse()
	return "/" + "/".join(segs)


func text_of(i: int) -> String:
	return contents[i]


func size_of(i: int) -> int:
	if kinds[i] == DIR:
		return 0
	return contents[i].to_utf8_buffer().size()


func meta_of(i: int) -> Dictionary:
	return metas.get(i, {})


## Deletes volatile files whose expiry minute has come. Returns the paths that vanished.
func expire(minute: int) -> PackedStringArray:
	var gone := PackedStringArray()
	for i in names.size():
		if alive[i] == 1 and expires[i] >= 0 and expires[i] <= minute:
			_mark_deleted(i)
			gone.append(path_of(i))
	return gone


## Every present file path, depth-first in name order.
func file_paths(root: int = 0) -> PackedStringArray:
	var out := PackedStringArray()
	_walk(root, out, false)
	return out


## Every present path (files and directories) under root, depth-first in name order.
func all_paths(root: int = 0) -> PackedStringArray:
	var out := PackedStringArray()
	_walk(root, out, true)
	return out


func _walk(i: int, out: PackedStringArray, include_dirs: bool) -> void:
	for k in children(i):
		if kinds[k] == DIR:
			if include_dirs:
				out.append(path_of(k))
			_walk(k, out, include_dirs)
		else:
			out.append(path_of(k))


func file_count() -> int:
	var n := 0
	for i in names.size():
		if alive[i] == 1 and kinds[i] == FILE:
			n += 1
	return n


## Hash of the whole visible tree: paths, owners, times, contents and metadata.
func content_hash() -> String:
	var rows := PackedStringArray()
	for p in all_paths():
		var i := lookup(p)
		rows.append("%s|%d|%s|%d|%d|%s|%s" % [p, kinds[i], owners[i], mtimes[i], expires[i], contents[i].sha256_text(), TextUtil.canonical_json(meta_of(i))])
	return "\n".join(rows).sha256_text()
