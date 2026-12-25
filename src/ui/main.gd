## The game's root. It owns the Session (the simulation), the settings, the sound and the screens:
## boot, title, the QUIRE desk, the debrief, the ending and the overlays (pause, settings, saves).
## Every change to a case goes through act(), which emits `acted` so the open sheets redraw: a typed
## command, a click on a reply, the UI tests and the capture tour all take this one path.
class_name Main
extends Control

signal acted(action: Dictionary, result: Dictionary, prompt_before: String, notices: PackedStringArray)

const AUTOSAVE_EVERY := 5
## [action, key, ctrl, app]
const SHORTCUTS := [
	["rz_terminal", KEY_T, true, "terminal"], ["rz_mail", KEY_M, true, "mail"], ["rz_evidence", KEY_E, true, "evidence"],
	["rz_timeline", KEY_L, true, "timeline"], ["rz_report", KEY_R, true, "report"], ["rz_cases", KEY_K, true, "cases"],
	["rz_editor", KEY_D, true, "editor"], ["rz_guide", KEY_F1, false, "guide"],
	["rz_next_sheet", KEY_TAB, true, ""], ["rz_close_sheet", KEY_W, true, ""],
]

var session: Session = null
var settings: Dictionary = {}
var sound: Sound = null
var desktop: Desktop = null
var current: Control = null          ## the screen on show
var screen_root: Control = null
var overlay_root: Control = null
var overlays: Array = []
var flash_rect: ColorRect = null
var career_active := false           ## false behind the title and in the editor opened from it
var load_problems := PackedStringArray()
var act_usec := PackedInt64Array()   ## time of every act(), for the performance notes
var capture: Node = null
var tour: Tour = null                ## kept here so the coroutine outlives _ready
var _since_save := 0
var _debrief_pending := false
var _flash_tween: Tween = null


func _ready() -> void:
	UiKit.fill(self)
	theme = ThemeFactory.build()
	capture = get_node_or_null("/root/RoninCapture")
	if touring():
		StorageProfile.use_fresh("capture")
	_ensure_actions()
	var sr := SettingsStore.load_settings()
	settings = sr["settings"]
	for r in sr["rejected"]:
		load_problems.append("settings: " + r)
	if sr["error"] != "":
		load_problems.append("settings: " + str(sr["error"]))
	var b := MissionStore.load_bundled()
	var u := MissionStore.load_user()
	for e in b["errors"]:
		load_problems.append(e)
	for e in u["errors"]:
		load_problems.append("editor mission " + e)
	session = Session.new(b["missions"], u["missions"])
	for p in load_problems:
		print("[ronin-zero-day] ", p)
	screen_root = Control.new()
	screen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.fill(screen_root))
	overlay_root = Control.new()
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.fill(overlay_root))
	flash_rect = ColorRect.new()
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(Palette.PAPER, 0.0)
	add_child(UiKit.fill(flash_rect))
	sound = Sound.new()
	add_child(sound)
	apply_settings()
	if touring():
		tour = Tour.new(self)
		tour.run()
	else:
		show_boot()


func touring() -> bool:
	return capture != null and bool(capture.get("enabled"))


static func _ensure_actions() -> void:
	for s in SHORTCUTS:
		var action: String = s[0]
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.keycode = s[1]
		ev.ctrl_pressed = s[2]
		InputMap.action_add_event(action, ev)


# --- Screens -------------------------------------------------------------------------------------

func _set_screen(c: Control) -> void:
	for ch in screen_root.get_children():
		if ch != desktop and ch != c:
			screen_root.remove_child(ch)
			ch.queue_free()
	if c.get_parent() == null:
		screen_root.add_child(c)
	if desktop != null:
		desktop.visible = c == desktop
	current = c


func show_boot() -> BootScreen:
	var b := BootScreen.new()
	b.done.connect(show_title)
	_set_screen(b)
	b.grab_focus.call_deferred()
	return b


## The title. Leaving a career for the title saves it first; the session behind the title is empty.
func show_title() -> TitleScreen:
	_close_overlays()
	if career_active:
		autosave()
	career_active = false
	session.new_campaign(0, false)
	if desktop != null:
		desktop.close_all()
	var t := TitleScreen.new(self)
	_set_screen(t)
	sound.music(true)
	return t


func _enter_desk() -> void:
	_close_overlays()
	if desktop == null:
		desktop = Desktop.new(self)
		screen_root.add_child(desktop)
	_set_screen(desktop)
	desktop.case_changed()
	sound.music(true)


func show_debrief() -> void:
	_debrief_pending = false
	if session.case == null or not session.case.filed:
		return
	_close_overlays()
	_set_screen(DebriefScreen.new(self, session.last_result, session.last_deltas, session.case.mission))


func show_ending() -> void:
	_close_overlays()
	_set_screen(EndingScreen.new(self))


## Back from the debrief: to the ending when the career is over, else to the desk.
func leave_debrief() -> void:
	var from_editor := session.case_source == "user"
	session.close_case()
	if career_active:
		autosave()
	if career_active and session.campaign.ending != "":
		show_ending()
		return
	_enter_desk()
	desktop.open_app("editor" if from_editor else "cases")


# --- Careers and cases ---------------------------------------------------------------------------

func suggest_seed() -> int:
	return randi_range(1000, 999999)


func new_career(p_seed: int, tutorial: bool = true) -> void:
	session.new_campaign(p_seed, tutorial)
	career_active = true
	_enter_desk()
	desktop.close_all()
	var offers := session.offers()
	if not offers.is_empty() and offers[0]["available"]:
		start_case(str(offers[0]["id"]), false)
	autosave()


## The mission editor from the title: the desk with no career (test plays are practice, never saved).
func open_editor_only() -> void:
	career_active = false
	session.new_campaign(0, false)
	_enter_desk()
	desktop.close_all()
	desktop.open_app("editor")


## Opens a case (the Cases sheet, the editor's Play button, a new career). Returns "" or the reason.
func start_case(id: String, practice: bool = false, source: String = "") -> String:
	var err := session.start_case(id, practice, source)
	if err != "":
		if desktop != null and current == desktop:
			desktop.toast(err)
		return err
	_since_save = 0
	var notices := session.case.take_notices()
	if current != desktop:
		_enter_desk()
	desktop.case_changed()
	desktop.close_app("cases")
	desktop.open_app("terminal")
	desktop.open_app("mail")
	for n in notices:
		desktop.toast(n)
	if career_active:
		autosave()
	return ""


## The one path for every change to the open case.
func act(action: Dictionary) -> Dictionary:
	var cs := session.case
	var prompt_before := Shell.prompt(cs) if cs != null else "quire:~ $"
	var was_filed := cs != null and cs.filed
	var t0 := Time.get_ticks_usec()
	var r := session.act(action)
	act_usec.append(Time.get_ticks_usec() - t0)
	if act_usec.size() > 20000:
		act_usec = act_usec.slice(10000)
	var notices := PackedStringArray()
	if session.case != null:
		notices = session.case.take_notices()
	acted.emit(action, r, prompt_before, notices)
	if session.case != null and session.case.filed and not was_filed:
		if career_active:
			autosave()
		if not _debrief_pending:
			_debrief_pending = true
			show_debrief.call_deferred()
	else:
		_since_save += 1
		if career_active and _since_save >= AUTOSAVE_EVERY:
			autosave()
	return r


# --- Saves ---------------------------------------------------------------------------------------

static func _stamp() -> String:
	return Time.get_datetime_string_from_system(false, true)


func has_continue() -> bool:
	return SaveStore.exists("autosave")


func autosave() -> void:
	if not career_active:
		return
	_since_save = 0
	var r := SaveStore.save("autosave", session.to_save(), _stamp())
	if not r["ok"] and desktop != null:
		desktop.toast("autosave failed: " + str(r["error"]))


func save_to_slot(slot: String) -> String:
	if not career_active:
		return "there is no career to save (test plays from the editor are not saved)"
	var r := SaveStore.save(slot, session.to_save(), _stamp())
	if not r["ok"]:
		return "could not save: " + str(r["error"])
	if desktop != null and current == desktop:
		desktop.toast("saved to " + slot)
	return ""


## Loads a slot (or its backup). Returns "" or why the save was refused; a refusal changes nothing.
func load_from_slot(slot: String, from_backup: bool = false) -> String:
	var r := SaveStore.load_slot(slot, from_backup)
	var label := slot + (" backup" if from_backup else "")
	if not r["ok"]:
		return "%s: %s" % [label, r["error"]]
	var err := session.load_save(r["payload"])
	if err != "":
		return "%s: %s" % [label, err]
	career_active = true
	_since_save = 0
	_close_overlays()
	if session.case == null and session.campaign.ending != "":
		show_ending()
		return ""
	_enter_desk()
	desktop.close_all()
	desktop.case_changed()
	if session.case != null:
		desktop.open_app("terminal")
		desktop.open_app("mail")
	else:
		desktop.open_app("cases")
	if session.load_notice != "":
		# The open case could not be restored (its mission changed or is gone): say so plainly.
		desktop.toast("loaded %s, but %s" % [label, session.load_notice], true)
	else:
		desktop.toast("loaded " + label)
	return ""


func continue_game() -> void:
	var err := load_from_slot("autosave", false)
	if err != "" and current is TitleScreen:
		(current as TitleScreen).show_message(err)


## A line for the save and load sheet: {"ok", "text", "backup"}.
func slot_summary(slot: String) -> Dictionary:
	var backup := SaveStore.has_backup(slot)
	if not SaveStore.exists(slot):
		return {"ok": false, "text": "empty", "backup": backup}
	var r := SaveStore.load_slot(slot)
	if not r["ok"]:
		return {"ok": false, "text": "refused: " + str(r["error"]), "backup": backup}
	var p: Dictionary = r["payload"]
	var who := "?"
	var c := Campaign.from_dict(p.get("campaign"))
	if c["ok"]:
		var camp: Campaign = c["campaign"]
		who = "%s, %d xp, %d closed" % [camp.rank_name(), camp.xp, camp.completed.size()]
	var where := "at the desk"
	var cd: Variant = p.get("case")
	if typeof(cd) == TYPE_DICTIONARY:
		var m := session.find_mission(str(cd.get("mission_id", "")), str(cd.get("source", "")))
		where = "on " + str(m.get("title", cd.get("mission_id", "?")))
	return {"ok": true, "text": "%s  ·  %s  ·  %s" % [str(r["saved_at"]), who, where], "backup": backup}


func reload_user_missions() -> PackedStringArray:
	var u := MissionStore.load_user()
	session.user_missions = u["missions"]
	if desktop != null:
		desktop.refresh()
	return u["errors"]


# --- Settings ------------------------------------------------------------------------------------

func set_setting(key: String, value: Variant) -> bool:
	if not SettingsStore.is_valid(key, value):
		return false
	settings[key] = float(value) if typeof(SettingsStore.DEFAULTS[key]) == TYPE_FLOAT else value
	apply_settings()
	var r := SettingsStore.save_settings(settings)
	if desktop != null:
		desktop.refresh()
	return r["ok"]


func apply_settings() -> void:
	sound.set_volumes(float(settings["audio/master"]), float(settings["audio/music"]), float(settings["audio/sfx"]))
	get_tree().root.content_scale_factor = float(settings["video/ui_scale"])
	if DisplayServer.get_name() == "headless" or touring():
		return
	var parts := str(settings["video/resolution"]).split("x")
	var want := Vector2i(int(parts[0]), int(parts[1]))
	if settings["video/window_mode"] == "fullscreen":
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	want = Vector2i(mini(want.x, area.size.x), mini(want.y, area.size.y))
	if DisplayServer.window_get_size() != want:
		DisplayServer.window_set_size(want)
		DisplayServer.window_set_position(area.position + (area.size - want) / 2)


# --- Overlays and effects ------------------------------------------------------------------------

func _open_overlay(o: Control) -> Control:
	overlay_root.add_child(o)
	overlays.append(o)
	for other: Control in overlays:
		other.queue_redraw()
	sound.play("refresh")
	flash()
	return o


func top_overlay() -> Control:
	return null if overlays.is_empty() else overlays[-1]


func open_pause() -> void:
	if current != desktop or desktop == null:
		return
	for o in overlays:
		if o is Overlays.PauseMenu:
			return
	_open_overlay(Overlays.PauseMenu.new(self))


func open_settings() -> void:
	_open_overlay(Overlays.SettingsPanel.new(self, 620))


func open_slots(save_mode: bool) -> void:
	var p := Overlays.SlotsPanel.new(self, 820)
	p.saving = save_mode
	_open_overlay(p)


func close_overlay(o: Control) -> void:
	overlays.erase(o)
	o.hide()
	o.queue_free()
	for other: Control in overlays:
		other.queue_redraw()
	if current is TitleScreen:
		(current as TitleScreen).refresh()
	elif overlays.is_empty() and current == desktop and desktop.front_app() != "":
		desktop.focus_sheet(desktop.sheets[desktop.front_app()])


func _close_overlays() -> void:
	for o: Control in overlays:
		o.hide()
		o.queue_free()
	overlays.clear()


## The e-paper refresh: a quick ink flash, then clean paper.
func flash() -> void:
	if flash_rect == null or not bool(settings.get("game/refresh_flash", true)):
		return
	if _flash_tween != null:
		_flash_tween.kill()
	flash_rect.color = Color(Palette.INK, 0.35)
	_flash_tween = flash_rect.create_tween()
	_flash_tween.tween_property(flash_rect, "color", Color(Palette.PAPER, 0.55), 0.05)
	_flash_tween.tween_property(flash_rect, "color", Color(Palette.PAPER, 0.0), 0.12)


func quit_to_title() -> void:
	show_title()


func quit_game() -> void:
	if career_active:
		autosave()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and career_active:
		autosave()


# --- Keyboard ------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	var k := event as InputEventKey
	if k.keycode == KEY_ESCAPE:
		if not overlays.is_empty():
			close_overlay(overlays[-1])
			get_viewport().set_input_as_handled()
		elif desktop != null and current == desktop:
			open_pause()
			get_viewport().set_input_as_handled()
		return
	if desktop == null or current != desktop or not overlays.is_empty():
		return
	for s in SHORTCUTS:
		if event.is_action_pressed(s[0]):
			match s[0]:
				"rz_next_sheet":
					desktop.focus_next()
				"rz_close_sheet":
					desktop.close_front()
				_:
					desktop.toggle_app(s[3])
			get_viewport().set_input_as_handled()
			return
