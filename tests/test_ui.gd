## The screens, run headless through the same calls the buttons, keys and the capture tour make:
## boot and title, a new career, the terminal, a mail reply, the report and its debrief, Esc and the
## pause menu, settings written to disk, save slots (including damaged and newer files), keyboard
## shortcuts, the editor's create-validate-save-play loop from the title, Continue, and an ending.
## Files go to user://test-tmp/ui, never to a player's own folders.
extends RefCounted

const H := preload("res://tests/helpers.gd")
const DIR := "user://test-tmp/ui"

var t
var main: Main = null


func _frames(n: int = 2) -> void:
	for i in n:
		await t.process_frame


func _setup() -> void:
	H.wipe(DIR)
	SaveStore.dir = DIR + "/saves"
	MissionStore.user_dir = DIR + "/missions"
	SettingsStore.path = DIR + "/settings.cfg"
	var scene: PackedScene = load("res://scenes/main.tscn")
	main = scene.instantiate() as Main
	t.root.add_child(main)
	await _frames(3)


func cleanup() -> void:
	if main != null and is_instance_valid(main):
		main.get_parent().remove_child(main)
		main.free()
	main = null
	t.root.content_scale_factor = 1.0
	H.wipe(DIR)
	StorageProfile.use_default()


func _key(keycode: Key, ctrl: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.ctrl_pressed = ctrl
	ev.pressed = true
	t.root.push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	t.root.push_input(up)


static func _collect_text(n: Node, out: PackedStringArray) -> void:
	if n is Label:
		out.append((n as Label).text)
	elif n is Button:
		out.append((n as Button).text)
	elif n is RichTextLabel:
		out.append((n as RichTextLabel).get_parsed_text())
	for c in n.get_children():
		_collect_text(c, out)


static func _text_of(n: Node) -> String:
	var out := PackedStringArray()
	if n != null:
		_collect_text(n, out)
	return "\n".join(out)


static func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_boot_title_and_a_new_career() -> void:
	await _setup()
	t.ok(main.current is BootScreen, "the game starts on the boot screen")
	_key(KEY_SPACE)
	await _frames(2)
	_key(KEY_SPACE)
	await _frames(3)
	t.ok(main.current is TitleScreen, "two key presses reach the title")
	var title := main.current as TitleScreen
	t.ok(title != null and title.continue_btn.disabled, "no Continue without a saved career")
	main.new_career(77, true)
	await _frames(3)
	t.ok(main.current == main.desktop, "the desk is shown")
	var cs := main.session.case
	t.ok(cs != null and cs.mission_id == "m1_flour_invoice", "the first case opens by itself")
	t.ok(main.desktop.sheets.has("terminal") and main.desktop.sheets.has("mail"), "terminal and mail are open")
	t.ok(main.desktop.tutorial_card.visible, "Ines's first note is shown")
	t.ok(main.has_continue(), "the new career was autosaved")
	t.ok(main.desktop.status_mid.text.contains(str(cs.mission["title"])), "the status strip names the case")


func test_a_case_played_through_the_screens() -> void:
	await _setup()
	main.new_career(77, true)
	await _frames(2)
	var term := main.desktop.apps["terminal"] as TerminalApp
	term.submit("net")
	await _frames(1)
	t.ok(term.scrollback_text().contains("mail.pell"), "net prints the case network in the terminal")
	term.submit("cat C:/Windows/win.ini")
	t.ok(not term.scrollback_text().contains("[fonts]"), "a host path reads nothing real")
	var cs := main.session.case
	var tour := Tour.new(main)
	var r := Walkthrough.run(tour._ui_act, cs, Tour._steps(cs.mission))
	t.ok(r["ok"], "walkthrough through the screens: " + "; ".join(r["errors"]))
	t.ok(cs.flags.get("bank_called", false), "the reply picked in Mail set its flag")
	t.ok(main.desktop.apps.has("evidence") or cs.tags.size() > 0, "tags were made")
	await _frames(3)
	t.ok(main.current is DebriefScreen, "filing the report opens the debrief")
	var text := _text_of(main.current)
	t.eq(main.session.last_result.get("outcome"), "recovered", "the best outcome")
	t.ok(text.contains("+%d experience" % int(main.session.last_deltas["xp"])), "the debrief shows the experience earned")
	t.ok(text.contains("Clients") and text.contains("City of Varrow") and text.contains("Press"), "the debrief lists reputation")
	t.ok(text.contains("RIGHT"), "the debrief marks findings")
	_key(KEY_ENTER)
	await _frames(3)
	t.ok(main.current == main.desktop, "Enter leaves the debrief")
	t.ok(main.desktop.sheets.has("cases"), "the Cases sheet opens with the next offers")
	t.ok(main.session.campaign.completed.has("m1_flour_invoice"), "the career recorded the case")
	var saved := SaveStore.load_slot("autosave")
	t.ok(saved["ok"] and saved["payload"]["case"] == null, "autosaved with the case closed")


func test_pause_settings_and_save_slots() -> void:
	await _setup()
	main.new_career(78, true)
	await _frames(2)
	_key(KEY_ESCAPE)
	await _frames(1)
	t.ok(main.top_overlay() is Overlays.PauseMenu, "Esc pauses")
	_key(KEY_ESCAPE)
	await _frames(1)
	t.ok(main.top_overlay() == null, "Esc again resumes")
	main.open_pause()
	main.open_settings()
	await _frames(1)
	t.ok(main.top_overlay() is Overlays.SettingsPanel, "settings open over the pause menu")
	t.ok(main.set_setting("audio/music", 0.25), "music volume set")
	t.ok(FileAccess.get_file_as_string(SettingsStore.path).contains("music=0.250"), "written to settings.cfg")
	var music_bus := AudioServer.get_bus_index("Music")
	t.ok(music_bus > 0 and absf(AudioServer.get_bus_volume_db(music_bus) - linear_to_db(0.25)) < 0.01, "the Music bus follows in decibels")
	t.ok(main.set_setting("audio/sfx", 0.0) and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "volume 0 mutes the bus")
	main.set_setting("audio/sfx", 0.8)
	t.ok(main.set_setting("video/ui_scale", 1.15) and is_equal_approx(t.root.content_scale_factor, 1.15), "interface size applies")
	main.set_setting("video/ui_scale", 1.0)
	t.ok(not main.set_setting("video/resolution", "999x1"), "an unknown resolution is refused")
	t.ok(main.set_setting("video/window_mode", "fullscreen"), "window mode is stored (not applied headless)")
	main.set_setting("video/window_mode", "windowed")
	t.eq(SettingsStore.load_settings()["settings"]["audio/music"], 0.25, "settings reload from disk")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	await _frames(1)
	t.ok(main.top_overlay() == null, "Esc closes settings, then the pause menu")

	var term := main.desktop.apps["terminal"] as TerminalApp
	term.submit("net")
	term.submit("connect mail.pell")
	var clock := main.session.case.clock
	var hist := main.session.case.history.size()
	t.eq(main.save_to_slot("slot1"), "", "saved to slot 1")
	var sum: Dictionary = main.slot_summary("slot1")
	t.ok(sum["ok"] and str(sum["text"]).contains("Trainee") and str(sum["text"]).contains("Flour"), "the slot line names rank and case: " + str(sum["text"]))
	term.submit("ls")
	term.submit("pwd")
	t.eq(main.load_from_slot("slot1"), "", "slot 1 loads")
	t.eq(main.session.case.clock, clock, "the case clock is restored")
	t.eq(main.session.case.history.size(), hist, "the command history is restored")

	_write(SaveStore.path_of("slot2"), "{\"format\": \"ronin-zero-day-save\", \"version\": 1, \"payl")
	var before := main.session.case.state_hash()
	var err := main.load_from_slot("slot2")
	t.ok(err.contains("damaged"), "a damaged save is refused: " + err)
	t.eq(main.session.case.state_hash(), before, "a refused load changes nothing")
	t.ok(str(main.slot_summary("slot2")["text"]).begins_with("refused"), "the slot list says it was refused")
	var newer := SaveStore.encode(main.session.to_save(), "2031-03-01 10:00:00").replace("\"version\": 1", "\"version\": 9")
	_write(SaveStore.path_of("slot3"), newer)
	var err3 := main.load_from_slot("slot3")
	t.ok(err3.contains("newer"), "a save from a newer version is refused: " + err3)
	t.eq(main.save_to_slot("slot1"), "", "saved over slot 1")
	t.ok(SaveStore.has_backup("slot1"), "the previous file is kept as a backup")
	t.eq(main.load_from_slot("slot1", true), "", "the backup loads")
	main.open_slots(false)
	await _frames(1)
	var listing := _text_of(main.top_overlay())
	t.ok(listing.contains("slot1") and listing.contains("refused") and listing.contains("Backup"), "the load sheet lists slots, refusals and backups")
	main.close_overlay(main.top_overlay())
	main.open_slots(true)
	await _frames(1)
	t.ok(not _text_of(main.top_overlay()).contains("autosave"), "the save sheet does not offer the autosave slot")
	main.close_overlay(main.top_overlay())


func test_keyboard_shortcuts_open_and_close_sheets() -> void:
	await _setup()
	main.new_career(79, true)
	await _frames(2)
	_key(KEY_E, true)
	await _frames(1)
	t.eq(main.desktop.front_app(), "evidence", "Ctrl+E opens the evidence board")
	_key(KEY_W, true)
	await _frames(1)
	t.ok(not main.desktop.sheets.has("evidence"), "Ctrl+W closes the front sheet")
	_key(KEY_F1)
	await _frames(1)
	t.eq(main.desktop.front_app(), "guide", "F1 opens the guide")
	_key(KEY_K, true)
	await _frames(1)
	t.eq(main.desktop.front_app(), "cases", "Ctrl+K opens the Cases sheet")
	_key(KEY_L, true)
	await _frames(1)
	t.eq(main.desktop.front_app(), "timeline", "Ctrl+L opens the timeline")
	var before := main.desktop.front_app()
	_key(KEY_TAB, true)
	await _frames(1)
	t.ok(main.desktop.front_app() != before, "Ctrl+Tab brings another sheet forward")
	main.desktop.open_app("terminal")
	_key(KEY_E)
	await _frames(1)
	t.eq(main.desktop.front_app(), "terminal", "a plain letter is typing, not a shortcut")


func test_editor_round_trip_from_the_title() -> void:
	await _setup()
	main.show_title()
	await _frames(1)
	main.open_editor_only()
	await _frames(2)
	var ed := main.desktop.apps["editor"] as EditorApp
	ed.new_draft("ui_lab", "The UI Lab")
	t.ok(ed.validate_draft()["ok"], "the starter draft validates: " + ed.message_text())
	t.ok(ed.save_draft()["ok"], "the draft saves")
	t.ok(FileAccess.file_exists(MissionStore.user_path("ui_lab")), "written to the missions folder")
	t.ok(not main.session.find_mission("ui_lab", "user").is_empty(), "listed as a mission of mine")
	t.eq(ed.play_draft(), "", "Play opens it")
	var cs := main.session.case
	t.ok(cs != null and cs.practice and main.session.case_source == "user", "as a practice case")
	var r := Walkthrough.run(main.act, cs, Tour._steps(cs.mission))
	t.ok(r["ok"] and r["outcome"] == "solved", "its walkthrough plays through: %s %s" % [r["outcome"], "; ".join(r["errors"])])
	await _frames(3)
	t.ok(main.current is DebriefScreen, "a debrief after the test play")
	t.ok(_text_of(main.current).contains("Practice case"), "the career is untouched")
	main.leave_debrief()
	await _frames(2)
	t.ok(main.desktop.sheets.has("editor"), "back to the editor")
	t.ok(not SaveStore.exists("autosave"), "test plays from the title never write a career save")
	ed = main.desktop.apps["editor"] as EditorApp
	ed.f_id.text = "Bad Id!"
	t.ok(not ed.validate_draft()["ok"] and ed.message_text().contains("Not valid"), "a bad id is refused with a message")

	# The route examples/README.md gives a player: paste a case into the JSON tab, press "Import this
	# text", then Validate, Save and Play as practice.
	ed.j_text.text = "{ \"id\": \"half a case\""
	t.ok(not ed.import_json(ed.j_text.text) and ed.message_text().contains("Not imported"), "broken JSON is refused with a message")
	var src := FileIO.read_text("res://examples/ex_regatta_board.json")
	t.ok(src["ok"], "the example file reads")
	ed.j_text.text = str(src.get("text", ""))
	t.ok(ed.import_json(ed.j_text.text), "the example imports: " + ed.message_text())
	t.ok(ed.message_text().begins_with("Imported 'The Regatta Board'"), "the editor says it imported: " + ed.message_text())
	t.eq(ed.f_id.text, "ex_regatta_board", "the editor shows the imported case, id kept")
	t.ok(ed.save_draft()["ok"], "the imported example validates and saves: " + ed.message_text())
	t.ok(not main.session.find_mission("ex_regatta_board", "user").is_empty(), "listed as a mission of mine")
	t.eq(ed.play_draft(), "", "the imported example plays as practice")
	cs = main.session.case
	r = Walkthrough.run(main.act, cs, Tour._steps(cs.mission))
	t.ok(r["ok"] and r["outcome"] == "restored", "its walkthrough reaches its best outcome: %s %s" % [r["outcome"], "; ".join(r["errors"])])
	await _frames(3)
	t.ok(main.current is DebriefScreen, "a debrief after the example's play")
	main.leave_debrief()
	await _frames(2)
	t.ok(not SaveStore.exists("autosave"), "still no career save")


func test_continue_and_a_career_to_its_ending() -> void:
	await _setup()
	main.new_career(2031, true)
	await _frames(2)
	(main.desktop.apps["terminal"] as TerminalApp).submit("net")
	var clock := main.session.case.clock
	var hist := main.session.case.history.size()
	main.show_title()
	await _frames(2)
	var title := main.current as TitleScreen
	t.ok(title != null and not title.continue_btn.disabled, "Continue is offered")
	main.continue_game()
	await _frames(2)
	t.ok(main.current == main.desktop and main.session.case != null, "Continue returns to the open case")
	t.eq(main.session.case.clock, clock, "at the same case time")
	t.eq(main.session.case.history.size(), hist, "with the same history")
	for id in ["m1_flour_invoice", "m2_low_tide", "m3_quiet_ward", "m4_ink_and_source", "m5_zero_day"]:
		if main.session.case == null:
			t.eq(main.start_case(id), "", "offered: " + id)
		var r := Walkthrough.run(main.act, main.session.case, Tour._steps(main.session.case.mission))
		t.ok(r["ok"], "%s: %s" % [id, "; ".join(r["errors"])])
		await _frames(2)
		t.ok(main.current is DebriefScreen, id + " ends in a debrief")
		main.leave_debrief()
		await _frames(2)
	t.ok(main.current is EndingScreen, "the career reaches its ending screen")
	t.eq(main.session.campaign.ending, "zero_day", "the best ending on this route")
	t.ok(_text_of(main.current).contains("ZERO DAY"), "the ending is named")
	main.show_title()
	await _frames(1)
	main.continue_game()
	await _frames(2)
	t.ok(main.current is EndingScreen, "an ended career continues to its ending")


# --- The first case played with input events only ------------------------------------------------
# After the title, nothing below calls a game function: keys are typed into the terminal, messages
# are opened with a click (reads) or with Ctrl+M and the arrow keys (replies), a number key picks the
# reply, an answer is typed into a report field and "File the report" is clicked twice. The steps are
# the mission's own walkthrough, turned into those events.

var _last: Dictionary = {}
var _typed_field := false


func _type(text: String) -> void:
	for i in text.length():
		var ev := InputEventKey.new()
		ev.unicode = text.unicode_at(i)
		ev.pressed = true
		t.root.push_input(ev)
		var up := ev.duplicate() as InputEventKey
		up.pressed = false
		t.root.push_input(up)


## Mouse events are pushed in the viewport's own coordinates: headless, the window is 0x0 and the
## stretch transform would scale window coordinates far off the screen.
func _click_at(pos: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	t.root.push_input(move, true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	ev.position = pos
	ev.global_position = pos
	ev.pressed = true
	t.root.push_input(ev, true)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	up.button_mask = 0
	t.root.push_input(up, true)


func _click(c: Control) -> void:
	_click_at(c.get_global_rect().get_center())


## Brings an app's sheet to the front with its Ctrl shortcut (the shortcuts toggle, so only when needed).
func _front(id: String, key: Key) -> void:
	if main.desktop.front_app() != id:
		_key(key, true)
	await _frames(3)


func _type_command(line: String) -> String:
	await _front("terminal", KEY_T)
	var term := main.desktop.apps["terminal"] as TerminalApp
	if not term.input.has_focus():
		return "the terminal prompt does not have the keyboard"
	_last = {}
	_type(line)
	_key(KEY_ENTER)
	await _frames(1)
	if _last.is_empty():
		return "Enter ran nothing for: " + line
	return "" if _last.get("ok", false) else "command failed: %s: %s" % [line, " / ".join(_last.get("lines", PackedStringArray()))]


func _click_message(mid: String) -> String:
	await _front("mail", KEY_M)
	var mail := main.desktop.apps["mail"] as MailApp
	var i := mail._ids.find(mid)
	if i < 0:
		return "message %s is not in the inbox" % mid
	_click_at(mail.list.get_global_rect().position + mail.list.get_item_rect(i).get_center())
	await _frames(2)
	if mail.selected_id != mid:
		return "the click did not select %s" % mid
	return "" if main.session.case.message(mid)["read"] else "the click did not open %s" % mid


## Ctrl+M, then Up and Down to the message: the keyboard alone, as a player who never touches the mouse.
func _select_by_keys(mid: String) -> String:
	await _front("mail", KEY_M)
	var mail := main.desktop.apps["mail"] as MailApp
	var target := mail._ids.find(mid)
	if target < 0:
		return "message %s is not in the inbox" % mid
	for i in 20:
		if mail.selected_id == mid:
			break
		_key(KEY_UP if target < mail._ids.find(mail.selected_id) else KEY_DOWN)
		await _frames(1)
	if mail.selected_id != mid:
		return "Up and Down did not reach %s" % mid
	return "" if main.session.case.message(mid)["read"] else "reaching %s with the keys did not open it" % mid


func _play_by_input(s: Dictionary) -> String:
	var cs := main.session.case
	if s.has("cmd"):
		return await _type_command(MissionBuilder.fill(str(s["cmd"]), cs.vars))
	if s.has("tag_grep"):
		var path := MissionBuilder.fill(str(s["tag_grep"][0]), cs.vars)
		var needle := MissionBuilder.fill(str(s["tag_grep"][1]), cs.vars).replace("\"", "\\\"")
		var err := await _type_command("grep -n \"%s\" %s" % [needle, path])
		if err != "":
			return err
		var lines: PackedStringArray = _last.get("lines", PackedStringArray())
		var num := lines[0].get_slice(":", 0) if lines.size() > 0 else ""
		if not num.is_valid_int():
			return "no line number in the grep output"
		return await _type_command("tag %s:%s" % [path, num])
	if s.has("read"):
		return await _click_message(str(s["read"]))
	if s.has("choose"):
		var mid := str(s["choose"][0])
		var err2 := await _select_by_keys(mid)
		if err2 != "":
			return err2
		var choices: Array = cs.message(mid)["choices"]
		var idx := -1
		for i in choices.size():
			if choices[i]["id"] == str(s["choose"][1]):
				idx = i
		_key((KEY_1 + idx) as Key)
		await _frames(2)
		return "" if cs.message(mid)["chosen"] == str(s["choose"][1]) else "key %d did not pick the reply" % (idx + 1)
	if s.has("answer"):
		var qid := str(s["answer"][0])
		var text := MissionBuilder.fill(str(s["answer"][1]), cs.vars)
		if cs.question(qid)["kind"] == "choice" or _typed_field:
			return await _type_command("report answer %s %s" % [qid, text])
		_typed_field = true
		await _front("report", KEY_R)
		var field := (main.desktop.apps["report"] as ReportApp)._fields[qid] as LineEdit
		_click(field)
		await _frames(1)
		if not field.has_focus():
			return "a click on the answer field did not focus it"
		_type(text)
		_key(KEY_ENTER)
		await _frames(2)
		return "" if str(cs.answers.get(qid, "")) == text else "typing into the field did not record the answer"
	if s.has("file"):
		await _front("report", KEY_R)
		var report := main.desktop.apps["report"] as ReportApp
		_click(report.file_btn)
		await _frames(2)
		if cs.filed:
			return "one click filed without asking again"
		_click(report.file_btn)
		await _frames(3)
		return "" if cs.filed else "the second click did not file"
	return "unknown step"


func test_input_events_alone_play_the_first_case() -> void:
	await _setup()
	main.acted.connect(func(_a: Dictionary, r: Dictionary, _p: String, _n: PackedStringArray) -> void: _last = r)
	_typed_field = false
	_key(KEY_SPACE)
	await _frames(2)
	_key(KEY_SPACE)
	await _frames(3)
	if not t.ok(main.current is TitleScreen, "two key presses reach the title"):
		return
	var focused := main.get_viewport().gui_get_focus_owner()
	t.ok(focused is Button and (focused as Button).text == "New career", "the title puts the keyboard on New career")
	_key(KEY_ENTER)
	await _frames(4)
	if not t.ok(main.current == main.desktop and main.session.case != null, "Enter on New career starts the first case"):
		return
	var cs := main.session.case
	var keys_before := cs.history.size()
	for s in Tour._steps(cs.mission):
		var err := await _play_by_input(s)
		if not t.ok(err == "", "%s by input: %s" % [JSON.stringify(s), err]):
			return
	t.ok(cs.history.size() - keys_before >= 15, "%d command lines were typed key by key" % (cs.history.size() - keys_before))
	t.eq(cs.answers.size(), cs.questions.size(), "every question answered")
	await _frames(3)
	t.ok(main.current is DebriefScreen, "the second click on File the report opens the debrief")
	t.eq(main.session.last_result.get("outcome"), "recovered", "played by input, the case reaches its best outcome")
	_key(KEY_ENTER)
	await _frames(3)
	t.ok(main.current == main.desktop and main.session.campaign.completed.has("m1_flour_invoice"), "Enter on the debrief returns to the desk with the case recorded")


## Presses the left button at a, moves to b in four steps with the button held, and releases at b, all
## as viewport events (see _click_at for the coordinates).
func _drag_mouse(a: Vector2, b: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = a
	move.global_position = a
	t.root.push_input(move, true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	ev.position = a
	ev.global_position = a
	ev.pressed = true
	t.root.push_input(ev, true)
	for k in range(1, 5):
		var mm := InputEventMouseMotion.new()
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		mm.position = a.lerp(b, k / 4.0)
		mm.global_position = mm.position
		mm.relative = (b - a) / 4.0
		t.root.push_input(mm, true)
	var up := ev.duplicate() as InputEventMouseButton
	up.position = b
	up.global_position = b
	up.pressed = false
	up.button_mask = 0
	t.root.push_input(up, true)


## Sheets move when their title bar is dragged and grow from their corner grip, by mouse events alone.
func test_sheets_drag_and_resize_with_the_mouse() -> void:
	await _setup()
	main.new_career(80, true)
	await _frames(4)
	for pair in [["mail", KEY_M], ["terminal", KEY_T]]:
		var id: String = pair[0]
		await _front(id, pair[1])
		var s: Sheet = main.desktop.sheets[id]
		var pos0 := s.position
		var size0 := s.size
		var g := s.get_global_rect().position
		_drag_mouse(g + Vector2(80, 12), g + Vector2(80 - 90, 12 + 40))
		await _frames(2)
		t.eq(s.position, pos0 + Vector2(-90, 40), id + ": dragging the title bar moves the sheet")
		t.eq(s.size, size0, id + ": dragging keeps the size")
		var corner := s.get_global_rect().end - Vector2(5, 5)
		_drag_mouse(corner, corner + Vector2(70, 30))
		await _frames(2)
		t.eq(s.size, size0 + Vector2(70, 30), id + ": the corner grip resizes the sheet")
		t.eq(s.position, pos0 + Vector2(-90, 40), id + ": resizing keeps the position")
