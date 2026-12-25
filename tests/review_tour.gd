## The independent review's windowed tour (verify agent, wave 2). Not a test suite: the runner does not
## load it. It drives the real screens in a window, mostly with synthetic key events, checks what each
## step should do, saves a few screenshots and measures the terminal with a full screen of output.
##
##   godot --path . -s res://tests/review_tour.gd -- --out=<absolute folder for the PNGs>
##
## Storage goes to the emptied profile user://profiles/review/, never a player's saves or settings.
## It ends by pressing "Save and quit the game" in the pause menu, so the process exits by itself.
extends SceneTree

const H := preload("res://tests/helpers.gd")
const SEED := 4242

var main: Main = null
var out_dir := ""
var passed := 0
var failed := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	if ok:
		passed += 1
		print("[review] ok    ", what)
	else:
		failed += 1
		print("[review] FAIL  ", what)
	return ok


func _frames(n: int = 2) -> void:
	for i in n:
		await process_frame


func _shot(file_name: String) -> void:
	await create_timer(1.0).timeout   # lets the e-ink refresh flash finish
	await RenderingServer.frame_post_draw
	if out_dir == "":
		return
	var img := root.get_texture().get_image()
	var err := img.save_png(out_dir.path_join(file_name))
	_check(err == OK, "screenshot %s (%dx%d)" % [file_name, img.get_width(), img.get_height()])


func _key(keycode: Key, ctrl: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.ctrl_pressed = ctrl
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	root.push_input(up)


func _type(text: String) -> void:
	for i in text.length():
		var ev := InputEventKey.new()
		ev.unicode = text.unicode_at(i)
		ev.pressed = true
		root.push_input(ev)
		var up := ev.duplicate() as InputEventKey
		up.pressed = false
		root.push_input(up)


## Brings the terminal to the front with Ctrl+T, types a command and presses Enter.
## Returns the time Enter took (the shell and the terminal printing the result), in microseconds.
func _command(line: String) -> int:
	if main.desktop.front_app() != "terminal":
		_key(KEY_T, true)
		await _frames(3)
	var term := main.desktop.apps["terminal"] as TerminalApp
	_check(term.input.has_focus(), "the terminal prompt has the keyboard for: " + line.left(60))
	_type(line)
	var t0 := Time.get_ticks_usec()
	_key(KEY_ENTER)
	var took := Time.get_ticks_usec() - t0
	await _frames(2)
	return took


func _find_button(n: Node, prefix: String) -> Button:
	if n is Button and (n as Button).is_visible_in_tree() and (n as Button).text.begins_with(prefix):
		return n as Button
	for c in n.get_children():
		var b := _find_button(c, prefix)
		if b != null:
			return b
	return null


## Presses a visible button by giving it the keyboard and pressing Enter, as a keyboard player would.
func _press(prefix: String) -> bool:
	var b := _find_button(root, prefix)
	if not _check(b != null, "button '%s' is on screen" % prefix):
		return false
	b.grab_focus()
	await _frames(1)
	_key(KEY_ENTER)
	await _frames(3)
	return true


## Buttons and text fields that are visible but reach outside the window (not clipped by a scroll view).
func _outside(n: Node, area: Rect2, out: PackedStringArray) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is ScrollContainer:
		return
	if n is Button or n is LineEdit:
		var r := (n as Control).get_global_rect()
		if r.size.x > 0 and not area.grow(1.0).encloses(r):
			var label := (n as Button).text if n is Button else (n as LineEdit).placeholder_text
			out.append("%s '%s' at %s" % [n.get_class(), label.left(30), r])
	for c in n.get_children():
		_outside(c, area, out)


func _worst_frames(n: int) -> int:
	var worst := 0
	var prev := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - prev)
		prev = now
	return worst


func _run() -> void:
	print("[review] Ronin: Zero Day review tour, Godot ", Engine.get_version_info()["string"], ", window ", DisplayServer.window_get_size())
	_check(StorageProfile.use_fresh("review"), "storage switched to the emptied review profile")
	var scene: PackedScene = load("res://scenes/main.tscn")
	main = scene.instantiate() as Main
	root.add_child(main)
	await _frames(10)
	main.show_title()
	await _frames(5)
	main.new_career(SEED, false)
	await _frames(5)
	_check(main.session.case != null and main.session.case.mission_id == "m1_flour_invoice", "a new career opens The Flour Invoice")

	# 1. Commands typed into the terminal: the two review fixes that the terminal reaches.
	await _command("pwd > ~/" + "a".repeat(64))
	var find_usec := await _command("find ~ -name '" + "*a".repeat(7) + "b'")
	_check(find_usec < 250000, "find with seven stars on a 64-letter name: %.1f ms (3.5 s before the fix)" % (find_usec / 1000.0))
	await _command("report answer q_who 99")
	_check(not main.session.case.answers.has("q_who"), "'report answer q_who 99' is refused, nothing recorded")
	await _command("report answer q_who 1")
	_check(str(main.session.case.answers.get("q_who", "")).begins_with("An outside impostor"), "'report answer q_who 1' records the first option's text")
	await _shot("review-terminal-refusal.png")

	# 2. A full screen of output: eight copies of the mail server's log, cut at 2,000 lines by the shell.
	await _command("connect mail.pell")
	var small := await _command("pwd")
	var small_frames := await _worst_frames(10)
	var big := await _command("cat " + "/var/log/mail.log ".repeat(8).strip_edges())
	var big_frames := await _worst_frames(10)
	var term := main.desktop.apps["terminal"] as TerminalApp
	print("[review] note  'pwd': Enter took %.1f ms, worst of the next 10 frames %.1f ms" % [small / 1000.0, small_frames / 1000.0])
	print("[review] note  'cat' x8 (2,000 lines): Enter took %.1f ms, worst of the next 10 frames %.1f ms, %d paragraphs kept" % [big / 1000.0, big_frames / 1000.0, term.out.get_paragraph_count()])
	_check(term.out.get_paragraph_count() <= TerminalApp.MAX_PARAGRAPHS, "the scrollback stays within %d paragraphs" % TerminalApp.MAX_PARAGRAPHS)

	# 3. Close the case by its walkthrough, then a practice case from the editor while the career runs.
	Walkthrough.run(main.act, main.session.case, H.steps(main.session.case.mission))
	await _frames(5)
	_check(main.current is DebriefScreen, "filing the report opens the debrief")
	main.leave_debrief()
	await _frames(5)
	var xp := main.session.campaign.xp
	_check(xp > 0, "the career has %d xp after the first case" % xp)
	var ed := main.desktop.open_app("editor") as EditorApp
	await _frames(3)
	_check(ed.import_json(MissionDraft.starter("rv_lab", "Review Lab").to_json()), "the editor imports a starter case")
	_check(ed.play_draft() == "", "Play saves it and opens it as practice")
	await _frames(3)
	await _command("net")
	ed = main.desktop.open_app("editor") as EditorApp
	await _frames(3)
	ed.f_title.text = "Review Lab, retitled"
	_check(ed.save_draft().get("ok", false), "the case is retitled and saved again while its practice is open")
	_check(main.save_to_slot("slot1") == "", "the career is saved to slot 1")
	main.quit_to_title()
	await _frames(5)
	_check(main.current is TitleScreen, "Save and quit to title shows the title")
	await _press("Continue")
	await _frames(5)
	_check(main.current == main.desktop, "Continue loads the autosave (it was refused before the fix)")
	_check(main.session.case == null and main.session.campaign.xp == xp, "the career is back with its %d xp; the practice case is set aside" % xp)
	_check(main.session.load_notice.contains("set aside"), "the notice says why: " + main.session.load_notice)
	await _shot("review-load-notice.png")

	# 4. Interface size 130 % in a 1280 x 720 window, with sheets and the pause and settings sheets open.
	_check(main.set_setting("video/resolution", "1280x720"), "resolution 1280x720 accepted")
	_check(main.set_setting("video/ui_scale", 1.3), "interface size 130 % accepted")
	await _frames(10)
	print("[review] note  window now ", DisplayServer.window_get_size(), ", visible area ", root.get_visible_rect())
	_check(main.start_case("m2_low_tide") == "", "Low Tide opens from the career")
	await _frames(3)
	_key(KEY_R, true)
	await _frames(3)
	_key(KEY_E, true)
	await _frames(5)
	var bad := PackedStringArray()
	_outside(root, root.get_visible_rect(), bad)
	_check(bad.is_empty(), "130 %% at 1280x720: no button or field outside the window%s" % ("" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 6))))
	await _shot("review-130-percent-720p.png")
	_key(KEY_ESCAPE)
	await _frames(3)
	await _press("Settings")
	bad.clear()
	_outside(root, root.get_visible_rect(), bad)
	_check(bad.is_empty(), "130 %% at 1280x720, settings sheet: nothing outside the window%s" % ("" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 6))))
	await _shot("review-settings-130-percent.png")
	_key(KEY_ESCAPE)
	await _frames(3)

	# 5. Save and quit the game from the pause menu: the autosave is written and the process exits.
	# Nothing awaits after Enter, so no coroutine of this script is left hanging when the tree quits.
	var quit_btn := _find_button(root, "Save and quit the game")
	if quit_btn == null:
		_key(KEY_ESCAPE)
		await _frames(3)
		quit_btn = _find_button(root, "Save and quit the game")
	_check(quit_btn != null, "the pause menu offers 'Save and quit the game'")
	print("[review] %d checks passed, %d failed; pressing 'Save and quit the game'" % [passed, failed])
	if quit_btn == null:
		quit(1)
		return
	quit_btn.grab_focus()
	await _frames(1)
	create_timer(5.0).timeout.connect(func() -> void:
		print("[review] FAIL  the game did not quit")
		quit(1))
	_key(KEY_ENTER)
