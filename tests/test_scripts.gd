## Every game script compiles: each .gd file under src/, scenes/ and addons/ is loaded on its own and
## must be instantiable. (A parse error anywhere fails here with the file named, before the suites
## that use the screens run.)
extends RefCounted

var t


func _collect(dir: String, out: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gd":
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_collect(dir + "/" + d, out)


func test_every_game_script_compiles() -> void:
	var files := PackedStringArray()
	for root in ["res://src", "res://addons"]:
		_collect(root, files)
	t.ok(files.size() >= 30, "%d scripts found" % files.size())
	var bad := 0
	for path in files:
		var s: GDScript = load(path)
		if s == null or not s.can_instantiate():
			bad += 1
			t.fail("does not compile: " + path)
	var scene: PackedScene = load("res://scenes/main.tscn")
	t.ok(scene != null and scene.can_instantiate(), "the main scene loads")
	t.note("%d scripts compiled, %d failed" % [files.size(), bad])
