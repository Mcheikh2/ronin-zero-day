## RoninCapture - real in-engine screenshots for RONIN Labs Godot projects (Godot 4.5).
##
## Copy this file into the project (res://addons/ronin_capture/ronin_capture.gd) and register it as an
## autoload named "RoninCapture" (project.godot: [autoload] RoninCapture="*res://addons/ronin_capture/ronin_capture.gd").
## Normal play is unaffected. Capture mode starts only when the game is launched with user args:
##
##   "$GODOT" --path <project> --resolution 1600x900 -- --ronin-shots="<absolute output dir>"
##
## The game's own tour code then drives real gameplay and saves frames:
##
##   if RoninCapture.enabled:
##       await RoninCapture.shot("01-main-menu")
##       _on_new_game_pressed()                   # the same handler the button calls
##       await RoninCapture.frames(240)           # let the simulation really run
##       await RoninCapture.shot("02-gameplay")
##       RoninCapture.finish()
##
## Headless mode has no renderer, so capture needs a normal (windowed) run.
extends Node

var output_dir: String = ""
var enabled: bool = false
var quit_when_done: bool = true
var saved: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ronin-shots="):
			output_dir = arg.substr("--ronin-shots=".length()).strip_edges().trim_prefix("\"").trim_suffix("\"")
			enabled = true
		elif arg == "--ronin-keep-open":
			quit_when_done = false
	if enabled:
		DirAccess.make_dir_recursive_absolute(output_dir)
		print("[ronin-capture] capture mode on, writing to ", output_dir)


## Wait for the frame to settle, then save the current frame as <output_dir>/<shot_name>.png.
func shot(shot_name: String, settle_frames: int = 12) -> String:
	if not enabled:
		return ""
	for i in settle_frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path := output_dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	if err != OK:
		push_error("[ronin-capture] could not save %s (error %d)" % [path, err])
		return ""
	saved.append(path)
	print("[ronin-capture] saved ", path, " (", img.get_width(), "x", img.get_height(), ")")
	return path


## Let the game run for n rendered frames between shots.
func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Press and release an input action as the player would.
func tap(action: StringName, hold_frames: int = 2) -> void:
	Input.action_press(action)
	await frames(hold_frames)
	Input.action_release(action)


## End the tour: quits unless --ronin-keep-open was given.
func finish() -> void:
	if not enabled:
		return
	print("[ronin-capture] tour finished, %d shot(s)" % saved.size())
	if quit_when_done:
		get_tree().quit()
