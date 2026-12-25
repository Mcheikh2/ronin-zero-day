## QUIRE/OS, the fictional e-paper desktop: a status strip (case, case clock, deadline, mail), an app
## rail on the left, sheets (windows) that open, focus, move and close, a tutorial card from Ines,
## and notices that appear like fresh print. Every app reads the Session through Main.
class_name Desktop
extends Control

const APPS := [
	["terminal", "Terminal", "Ctrl+T"],
	["mail", "Mail", "Ctrl+M"],
	["evidence", "Evidence", "Ctrl+E"],
	["timeline", "Timeline", "Ctrl+L"],
	["report", "Report", "Ctrl+R"],
	["cases", "Cases", "Ctrl+K"],
	["editor", "Editor", "Ctrl+D"],
	["guide", "Guide", "F1"],
]
const DEFAULT_RECTS := {
	"terminal": Rect2(170, 66, 860, 560),
	"mail": Rect2(560, 92, 900, 600),
	"evidence": Rect2(210, 120, 1180, 560),
	"timeline": Rect2(520, 80, 900, 640),
	"report": Rect2(760, 70, 760, 720),
	"cases": Rect2(300, 70, 900, 720),
	"editor": Rect2(150, 54, 1380, 790),
	"guide": Rect2(640, 60, 880, 740),
}

var main: Node = null
var layer: Control = null
var sheets: Dictionary = {}       ## app id -> Sheet
var apps: Dictionary = {}         ## app id -> app Control
var rail_buttons: Dictionary = {}
var status_left: Label = null
var status_mid: Label = null
var status_right: Label = null
var tutorial_card: PanelContainer = null
var tutorial_label: Label = null
var tutorial_step_label: Label = null
var toast_box: VBoxContainer = null
var _ghosts: Array = []           ## [rect, time left]
var _order: Array = []            ## app ids, back to front


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	layer = Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.fill(layer))
	layer.offset_left = 132
	layer.offset_top = 40
	_build_status()
	_build_rail()
	_build_tutorial()
	# Notices print at the bottom left, under the sheets' title bars and away from Ines's card.
	toast_box = UiKit.vbox(6)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.anchor_top = 1.0
	toast_box.anchor_bottom = 1.0
	toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_box.offset_left = 146
	toast_box.offset_right = 566
	toast_box.offset_top = -16
	toast_box.offset_bottom = -16
	add_child(toast_box)
	main.acted.connect(func(_a: Dictionary, _r: Dictionary, _p: String, notices: PackedStringArray) -> void:
		for n in notices:
			toast(n)
		refresh())
	refresh()


func _build_status() -> void:
	var bar := Control.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.offset_left = 0
	bar.offset_right = 0
	bar.offset_top = 0
	bar.offset_bottom = 34
	add_child(bar)
	var bg := ColorRect.new()
	bg.color = Palette.INK
	UiKit.fill(bg)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(bg)
	var h := UiKit.hbox(24)
	bar.add_child(UiKit.fill(UiKit.margin(h, 14, 7, 14, 4)))
	status_left = UiKit.label("QUIRE/OS 4.2", 14, Palette.PAPER, true)
	h.add_child(status_left)
	status_mid = UiKit.label("", 14, Palette.PAPER)
	status_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_mid.clip_text = true
	h.add_child(status_mid)
	status_right = UiKit.label("", 14, Palette.PAPER, true)
	h.add_child(status_right)


func _build_rail() -> void:
	var rail := UiKit.vbox(6)
	rail.position = Vector2(12, 50)
	rail.custom_minimum_size = Vector2(108, 0)
	for a in APPS:
		var id: String = a[0]
		var b := UiKit.button(a[1], func() -> void: toggle_app(id), 108)
		b.tooltip_text = "%s (%s)" % [a[1], a[2]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 14)
		rail.add_child(b)
		rail_buttons[id] = b
	rail.add_child(UiKit.spacer(10))
	var pause := UiKit.button("Menu  Esc", func() -> void: main.open_pause(), 108)
	pause.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pause.add_theme_font_size_override("font_size", 13)
	rail.add_child(pause)
	add_child(rail)


func _build_tutorial() -> void:
	var v := UiKit.vbox(6)
	var head := UiKit.hbox(8)
	head.add_child(UiKit.caps("Ines's notes", 12, Palette.INK))
	tutorial_step_label = UiKit.label("", 12, Palette.GREY)
	head.add_child(tutorial_step_label)
	head.add_child(UiKit.expand(UiKit.spacer()))
	var hide_btn := UiKit.button("hide", func() -> void: main.set_setting("game/tutorial_hints", false))
	hide_btn.add_theme_font_size_override("font_size", 11)
	head.add_child(hide_btn)
	v.add_child(head)
	tutorial_label = UiKit.prose("", 15)
	tutorial_label.custom_minimum_size = Vector2(380, 0)
	v.add_child(tutorial_label)
	tutorial_card = UiKit.panel(v, Palette.PAPER, 2, 12)
	tutorial_card.anchor_left = 1.0
	tutorial_card.anchor_right = 1.0
	tutorial_card.anchor_top = 1.0
	tutorial_card.anchor_bottom = 1.0
	tutorial_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tutorial_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tutorial_card.offset_left = -440
	tutorial_card.offset_right = -24
	tutorial_card.offset_top = -24
	tutorial_card.offset_bottom = -24
	add_child(tutorial_card)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.PAPER)
	for x in range(132, int(size.x), 28):
		for y in range(56, int(size.y), 28):
			draw_rect(Rect2(x, y, 2, 2), Palette.FAINT)
	draw_line(Vector2(126, 34), Vector2(126, size.y), Palette.INK, 2.0)
	for g in _ghosts:
		var r: Rect2 = g[0]
		var a: float = g[1]
		draw_rect(Rect2(r.position + layer.position, r.size), Color(Palette.INK, 0.16 * a), false, 2.0)


func _process(delta: float) -> void:
	if _ghosts.is_empty():
		return
	for g in _ghosts:
		g[1] -= delta * 1.6
	_ghosts = _ghosts.filter(func(g: Array) -> bool: return g[1] > 0.0)
	queue_redraw()


func _make_app(id: String) -> Control:
	match id:
		"terminal":
			return TerminalApp.new(main)
		"mail":
			return MailApp.new(main)
		"evidence":
			return EvidenceApp.new(main)
		"timeline":
			return TimelineApp.new(main)
		"report":
			return ReportApp.new(main)
		"cases":
			return CasesApp.new(main)
		"editor":
			return EditorApp.new(main)
		"guide":
			return GuideApp.new(main)
	return Control.new()


func _title_of(id: String) -> Array:
	for a in APPS:
		if a[0] == id:
			return a
	return [id, id, ""]


## Opens (or brings to front) an app's sheet. Returns its app control.
func open_app(id: String) -> Control:
	if sheets.has(id):
		focus_sheet(sheets[id])
		return apps[id]
	var app := _make_app(id)
	var info := _title_of(id)
	var rect: Rect2 = DEFAULT_RECTS.get(id, Rect2(200, 80, 800, 560))
	var room := layer.size if layer.size.x > 0 else Vector2(1468, 860)
	rect.size = Vector2(minf(rect.size.x, room.x - 20), minf(rect.size.y, room.y - 20))
	rect.position = Vector2(clampf(rect.position.x - 132, 4, maxf(4, room.x - rect.size.x - 12)), clampf(rect.position.y - 40, 4, maxf(4, room.y - rect.size.y - 12)))
	var s := Sheet.new().setup(id, info[1], app, rect, info[2])
	s.close_requested.connect(func(sh: Sheet) -> void: close_app(sh.app_id))
	s.focused.connect(func(sh: Sheet) -> void: focus_sheet(sh))
	s.moved.connect(func(_sh: Sheet, old: Rect2) -> void: _ghosts.append([old, 1.0]))
	layer.add_child(s)
	sheets[id] = s
	apps[id] = app
	main.sound.play("refresh")
	main.flash()
	focus_sheet(s)
	return app


func close_app(id: String) -> void:
	if not sheets.has(id):
		return
	var s: Sheet = sheets[id]
	_ghosts.append([Rect2(s.position, s.size), 1.0])
	sheets.erase(id)
	apps.erase(id)
	_order.erase(id)
	s.queue_free()
	if not _order.is_empty():
		focus_sheet(sheets[_order[-1]])
	_update_rail()


func toggle_app(id: String) -> void:
	if sheets.has(id) and _order.size() > 0 and _order[-1] == id:
		close_app(id)
	else:
		open_app(id)


func focus_sheet(s: Sheet) -> void:
	_order.erase(s.app_id)
	_order.append(s.app_id)
	layer.move_child(s, -1)
	for id in sheets:
		(sheets[id] as Sheet).set_active(id == s.app_id)
	var app: Control = apps.get(s.app_id)
	# The keyboard follows the front sheet: a prompt left focused on a sheet behind would swallow
	# the keys meant for this one (the mail sheet's 1-4, for example).
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and not s.is_ancestor_of(focused):
		focused.release_focus()
	if app is TerminalApp:
		(app as TerminalApp).focus_input()
	elif app is MailApp:
		(app as MailApp).focus_list()
	_update_rail()


func focus_next() -> void:
	if _order.size() > 1:
		focus_sheet(sheets[_order[0]])


func close_front() -> void:
	if not _order.is_empty():
		close_app(_order[-1])


func front_app() -> String:
	return "" if _order.is_empty() else str(_order[-1])


func close_all() -> void:
	for id in sheets.keys():
		close_app(id)


func _update_rail() -> void:
	var front := front_app()
	for id in rail_buttons:
		var b: Button = rail_buttons[id]
		b.button_pressed = false
		b.add_theme_color_override("font_color", Palette.INK)
		if id == front:
			b.add_theme_stylebox_override("normal", ThemeFactory.box(Palette.INK))
			b.add_theme_color_override("font_color", Palette.PAPER)
			b.add_theme_color_override("font_hover_color", Palette.INK)
		elif sheets.has(id):
			b.add_theme_stylebox_override("normal", ThemeFactory.box(Palette.PAPER_SHADE))
		else:
			b.remove_theme_stylebox_override("normal")


## Rebuilds the report form after a case opens or closes.
func case_changed() -> void:
	if apps.has("report"):
		(apps["report"] as ReportApp).rebuild()
	refresh()


func refresh() -> void:
	var s: Session = main.session
	var cs: CaseState = s.case
	if status_mid == null:
		return
	if cs == null:
		status_mid.text = "No case open  ·  %s  ·  %d xp" % [s.campaign.rank_name(), s.campaign.xp]
		status_right.text = ""
	else:
		var left := cs.deadline - cs.clock
		status_mid.text = "%s  ·  %s%s" % [cs.mission.get("title", ""), cs.mission.get("client", ""), "  ·  PRACTICE" if cs.practice else ""]
		var unread := cs.unread_count()
		var pend := cs.pending_choice_count()
		status_right.text = "%s   deadline in %s   mail %d%s" % [TextUtil.format_clock(cs.now_unix()), TextUtil.format_duration(left), unread, " (reply needed)" if pend > 0 else ""]
		status_right.add_theme_color_override("font_color", Palette.PAPER)
	if rail_buttons.has("mail"):
		var mb: Button = rail_buttons["mail"]
		var n := 0 if cs == null else cs.unread_count() + cs.pending_choice_count()
		mb.text = "Mail" if n == 0 else "Mail  %d" % n
	for id in apps:
		var app: Control = apps[id]
		if app.has_method("refresh"):
			app.call("refresh")
	_refresh_tutorial()
	_update_rail()


func _refresh_tutorial() -> void:
	var cs: CaseState = main.session.case
	var wanted: bool = cs != null and not cs.tutorial.is_empty() and main.settings.get("game/tutorial_hints", true) and main.session.campaign.tutorial
	var step := -1 if cs == null else cs.tutorial_step()
	tutorial_card.visible = wanted and step >= 0
	if tutorial_card.visible:
		tutorial_label.text = str(cs.tutorial[step]["text"])
		tutorial_step_label.text = "step %d of %d" % [step + 1, cs.tutorial.size()]


## A notice that appears at the bottom left and fades, like fresh print on e-paper.
## force_alert prints it in red like the other alerts.
func toast(text: String, force_alert: bool = false) -> void:
	if text.strip_edges().is_empty():
		return
	var alert := force_alert or text.contains("gone") or text.contains("deadline") or text.contains("deleted") or text.contains("cleared") or text.contains("reinstalled")
	var l := UiKit.label(text, 13, Palette.PAPER if alert else Palette.INK, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 380
	var p := UiKit.panel(l, Palette.RED if alert else Palette.PAPER, 2, 10)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_child(p)
	main.sound.play("alert" if alert else ("chime" if text.begins_with("new ") else "refresh"))
	while toast_box.get_child_count() > 4:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
