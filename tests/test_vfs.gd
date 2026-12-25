## The in-memory filesystem.
extends RefCounted

var t


func test_normalize_clamps_at_root() -> void:
	t.eq(VirtualFS.normalize("/a/b", "../c"), "/a/c", "parent")
	t.eq(VirtualFS.normalize("/", "../../x"), "/x", "cannot climb above /")
	t.eq(VirtualFS.normalize("/a", "./b/./c"), "/a/b/c", "dots")
	t.eq(VirtualFS.normalize("/a", "/abs"), "/abs", "absolute")
	t.eq(VirtualFS.normalize("/a/b", ".."), "/a", "dot dot")
	t.eq(VirtualFS.normalize("/a", "//x///y/"), "/x/y", "repeated slashes")
	t.eq(VirtualFS.normalize("/", "C:/Windows/win.ini"), "/C:/Windows/win.ini", "a host path is just a fictional name")


func test_write_list_remove() -> void:
	var fs := VirtualFS.new("h")
	t.ok(fs.write_file("/var/log/b.log", "two", "root", 10) > 0, "write")
	fs.write_file("/var/log/a.log", "one\nline", "root", 20)
	fs.write_file("/var/log/.hidden", "h", "root", 30)
	var names := PackedStringArray()
	for k in fs.children(fs.lookup("/var/log")):
		names.append(fs.names[k])
	t.eq(names, PackedStringArray([".hidden", "a.log", "b.log"]), "children sorted")
	t.eq(fs.text_of(fs.lookup("/var/log/a.log")), "one\nline", "read")
	t.eq(fs.size_of(fs.lookup("/var/log/a.log")), 8, "size in bytes")
	t.eq(fs.write_file("/var/log", "x"), -1, "cannot write a file over a directory")
	t.eq(fs.write_file("/var/log/a.log/x", "x"), -1, "cannot put a file under a file")
	t.ok(fs.remove("/var/log/b.log"), "remove")
	t.eq(fs.lookup("/var/log/b.log"), -1, "removed file is gone")
	t.eq(fs.file_paths(), PackedStringArray(["/var/log/.hidden", "/var/log/a.log"]), "file list")
	fs.write_file("/var/log/b.log", "back", "root", 40)
	t.eq(fs.text_of(fs.lookup("/var/log/b.log")), "back", "a removed path can be written again")
	t.ok(not fs.remove("/"), "root cannot be removed")
	t.eq(fs.path_of(fs.lookup("/var/log/a.log")), "/var/log/a.log", "path_of")


func test_volatile_files_expire() -> void:
	var fs := VirtualFS.new("h")
	fs.write_file("/run/sessions", "s-1", "root", 0, -1, {}, 30)
	fs.write_file("/etc/keep", "k")
	t.eq(fs.expire(29).size(), 0, "not yet")
	t.eq(fs.expire(30), PackedStringArray(["/run/sessions"]), "gone at its minute")
	t.eq(fs.lookup("/run/sessions"), -1, "no longer visible")
	t.ok(fs.lookup("/etc/keep") > 0, "others stay")


func test_hash_follows_content() -> void:
	var a := VirtualFS.new("h")
	var b := VirtualFS.new("h")
	for fs in [a, b]:
		fs.write_file("/x/1", "one", "root", 5, -1, {"author": "z"})
		fs.write_file("/x/2", "two", "root", 6)
	t.eq(a.content_hash(), b.content_hash(), "same tree, same hash")
	b.write_file("/x/2", "TWO", "root", 6)
	t.ok(a.content_hash() != b.content_hash(), "content change changes the hash")
	t.eq(a.file_count(), 2, "file count")
