## The capture tour. It runs only when the game is started with --ronin-shots=<dir> (see
## docs/screenshots/README.md). It plays a real career through the same calls the screens make
## (Main.new_career, TerminalApp.submit, MailApp.select and choose, ReportApp.set_answer and
## file_report, the editor's buttons, Main.act) and saves a frame at each stop. It also measures frame
## times and action times and prints them, for docs/PERFORMANCE.md.
class_name Tour
extends RefCounted

const SEED := 2031
const SHOT_SIZE := Vector2i(1600, 900)

var main: Main = null
var cap: Node = null
var problems := PackedStringArray()
var _frame_start := 0
var _scene_ms := PackedFloat64Array()


func _init(p_main: Main) -> void:
	main = p_main
	cap = p_main.capture


## Brings an app's sheet to the front (opening it if needed) and returns the app.
func _front(id: String) -> Control:
	if main.desktop.front_app() != id:
		main.desktop.open_app(id)
	return main.desktop.apps[id]


## Routes a walkthrough action through the screens, as a player's typing and clicks would.
func _ui_act(action: Dictionary) -> Dictionary:
	match str(action.get("type", "")):
		"cmd":
			main.sound.play("key")
			return (_front("terminal") as TerminalApp).submit(str(action["line"]))
		"read":
			(_front("mail") as MailApp).select(str(action["msg"]))
			return {"ok": true}
		"choose":
			return (_front("mail") as MailApp).choose(str(action["msg"]), str(action["choice"]))
		"answer":
			return (main.desktop.open_app("report") as ReportApp).set_answer(str(action["q"]), str(action["text"]))
		"file":
			return (main.desktop.open_app("report") as ReportApp).file_report(true)
	return main.act(action)


static func _steps(m: Dictionary) -> Array:
	var out: Array = []
	for s in m.get("walkthrough", []):
		if not s.has("expect"):
			out.append(s)
	return out


## Plays steps [from, to) of the open case's walkthrough through the screens.
func _play(steps: Array, from: int, to: int) -> void:
	for i in range(from, mini(to, steps.size())):
		var cs := main.session.case
		if cs == null:
			problems.append("no open case at step %d" % i)
			return
		var err := Walkthrough.step(_ui_act, cs, steps[i])
		if err != "":
			problems.append("step %d %s: %s" % [i, JSON.stringify(steps[i]), err])
		await cap.frames(3)


## Waits for the e-paper flash and any fades to finish (real time, whatever the frame rate), then
## saves the frame.
func _shot(shot_name: String) -> void:
	# Windows can shrink a window while the tour runs (a display or work-area change). The captures
	# are meant to be 1600x900, so the size is put back first, and the change is reported.
	var size := DisplayServer.window_get_size()
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and size != SHOT_SIZE:
		print("[tour] window was %dx%d before %s; set back to %dx%d" % [size.x, size.y, shot_name, SHOT_SIZE.x, SHOT_SIZE.y])
		DisplayServer.window_set_size(SHOT_SIZE)
		await main.get_tree().create_timer(0.3).timeout
	await main.get_tree().create_timer(0.45).timeout
	await cap.shot(shot_name)


func run() -> void:
	await cap.frames(4)
	var boot := main.show_boot()
	await main.get_tree().create_timer(1.25).timeout
	await cap.shot("01-boot")
	boot.finish_now()
	await cap.frames(8)
	main.show_title()
	await _shot("02-title")

	# A new career: the title's "New career" button makes this call.
	main.new_career(SEED, true)
	await cap.frames(8)
	var steps := _steps(main.session.case.mission)
	await _play(steps, 0, 3)          # read the brief, help, net
	(_front("mail") as MailApp).select("brief")
	await _shot("03-desktop")

	await _play(steps, 3, 5)          # connect mail.pell, ls the inbox: Rosa writes at 6 minutes
	(_front("mail") as MailApp).select("rosa1")
	await _shot("04-mail-choice")

	await _play(steps, 5, 9)          # reply to Rosa, read the invoice mail, tag it, decode the attachment
	_front("terminal")
	await _shot("05-terminal")

	await _play(steps, 9, 18)         # tag lines, grep -n, Theo's request, the till
	_front("evidence")
	await _shot("06-evidence")
	_front("timeline")
	await _shot("07-timeline")

	await _play(steps, 18, 24)        # the report's answers
	_front("report")
	await _shot("08-report")
	await _measure("desk, five sheets open, idle", 240)

	await _play(steps, 24, 25)        # file the report
	await cap.frames(10)
	if not (main.current is DebriefScreen):
		problems.append("the debrief did not open after filing")
	await _shot("09-debrief")

	main.leave_debrief()
	await cap.frames(6)
	await _shot("10-cases")

	var ed := main.desktop.open_app("editor") as EditorApp
	ed.new_draft("harbour_lab", "The Harbour Lab")
	var v := ed.validate_draft()
	if not v["ok"]:
		problems.append("editor starter draft did not validate")
	ed.select_host_file(0, 0)
	await _shot("11-editor")
	main.desktop.close_app("editor")

	main.open_pause()
	await _shot("12-pause")
	main.open_settings()
	await _shot("13-settings")
	while main.top_overlay() != null:
		main.close_overlay(main.top_overlay())
	await cap.frames(4)

	# The rest of the career through Main.act, the path every screen uses.
	for id in ["m2_low_tide", "m3_quiet_ward", "m4_ink_and_source", "m5_zero_day"]:
		var err := main.start_case(id, false)
		if err != "":
			problems.append("%s: %s" % [id, err])
			continue
		await cap.frames(3)
		if id == "m2_low_tide":
			await _measure("terminal typing, five sheets open", 180, true)
		var r := Walkthrough.run(main.act, main.session.case, _steps(main.session.case.mission))
		if not r["ok"]:
			problems.append("%s: %s" % [id, "; ".join(r["errors"])])
		print("[tour] %s -> %s" % [id, r["outcome"]])
		await cap.frames(6)
		main.leave_debrief()
		await cap.frames(4)
	if not (main.current is EndingScreen):
		problems.append("the career did not reach an ending")
	await _shot("14-ending")

	_print_act_times()
	print("[tour] ending: %s; rank %s; rep %s; xp %d" % [main.session.campaign.ending, main.session.campaign.rank_name(), JSON.stringify(main.session.campaign.rep), main.session.campaign.xp])
	for p in problems:
		print("[tour] PROBLEM ", p)
	print("[tour] %d problem(s)" % problems.size())
	cap.finish()


## Measures n frames: the frame interval (paced by vsync), the scene's CPU time per frame (from the
## start of the process step to the moment drawing starts: scripts, signals, GUI layout) and the
## viewport's measured render time on the CPU and GPU. With typing on, a command that takes no case
## time is typed into the terminal every sixth frame, inside the measured window.
func _measure(label: String, n: int, typing: bool = false) -> void:
	var lines := ["help", "pwd", "whoami", "date", "history", "notes", "evidence", "timeline", "mail"]
	var term: TerminalApp = _front("terminal") as TerminalApp if typing else null
	var vp := main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)
	_scene_ms = PackedFloat64Array()
	var frame_ms := PackedFloat64Array()
	var cpu_ms := PackedFloat64Array()
	var gpu_ms := PackedFloat64Array()
	await main.get_tree().process_frame
	var last := Time.get_ticks_usec()
	var typed := 0
	for i in n:
		await main.get_tree().process_frame
		var now := Time.get_ticks_usec()
		_frame_start = now
		frame_ms.append((now - last) / 1000.0)
		last = now
		if typing and i % 6 == 0:
			term.submit(lines[typed % lines.size()])
			typed += 1
		cpu_ms.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
		gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	await main.get_tree().process_frame
	RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)
	RenderingServer.viewport_set_measure_render_time(vp, false)
	_frame_start = 0
	print("[perf] %s: %d frames%s | frame interval %s | scene cpu %s | render cpu %s | render gpu %s" % [label, n,
		(", %d commands typed" % typed) if typing else "", _stats(frame_ms), _stats(_scene_ms), _stats(cpu_ms), _stats(gpu_ms)])


func _on_pre_draw() -> void:
	if _frame_start > 0:
		_scene_ms.append((Time.get_ticks_usec() - _frame_start) / 1000.0)


func _print_act_times() -> void:
	var a := PackedFloat64Array()
	for us in main.act_usec:
		a.append(us / 1000.0)
	print("[perf] Main.act (one player action, simulation only): %d actions | %s" % [a.size(), _stats(a)])


static func _stats(values: PackedFloat64Array) -> String:
	if values.is_empty():
		return "no samples"
	var s := Array(values)
	s.sort()
	var total := 0.0
	for v in s:
		total += v
	return "mean %.2f / p95 %.2f / max %.2f ms" % [total / s.size(), s[int(0.95 * (s.size() - 1))], s[-1]]
