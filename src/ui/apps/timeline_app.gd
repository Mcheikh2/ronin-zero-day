## The timeline: every tagged line that starts with a time, in order, on an inked rule. Gaps of more
## than an hour are drawn as a break so the shape of the night is visible at a glance.
class_name TimelineApp
extends Control

var main: Node = null
var view: TimelineView = null
var header: Label = null


class TimelineView extends Control:
	var rows: Array = []
	var cs: CaseState = null
	const ROW := 46
	const LEFT := 190

	func set_rows(p_cs: CaseState, p_rows: Array) -> void:
		cs = p_cs
		rows = p_rows
		var gaps := 0
		for i in range(1, rows.size()):
			if int(rows[i]["unix"]) - int(rows[i - 1]["unix"]) > 3600:
				gaps += 1
		custom_minimum_size = Vector2(600, 40 + rows.size() * ROW + gaps * 24)
		queue_redraw()

	func _draw() -> void:
		var font := Palette.mono()
		var bold := Palette.mono_bold()
		if rows.is_empty():
			draw_string(font, Vector2(20, 30), "Tag lines that start with a time (grep -n, then tag FILE:LINE) to build the timeline.", HORIZONTAL_ALIGNMENT_LEFT, size.x - 40, 14, Palette.GREY)
			return
		var y := 30.0
		var x_rule := LEFT - 20.0
		var last_day := ""
		var y_start := y - 12
		for i in rows.size():
			var r: Dictionary = rows[i]
			if i > 0 and int(r["unix"]) - int(rows[i - 1]["unix"]) > 3600:
				var hours := (int(r["unix"]) - int(rows[i - 1]["unix"])) / 3600
				for k in 3:
					draw_circle(Vector2(x_rule, y - 8 + k * 6), 1.5, Palette.INK)
				draw_string(font, Vector2(x_rule + 18, y + 2), "%d h later" % hours, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.GREY)
				y += 24
			var stamp := TextUtil.format_time(int(r["unix"]))
			var day := stamp.substr(0, 10)
			if day != last_day:
				draw_string(bold, Vector2(16, y), day, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.INK)
				last_day = day
			draw_string(bold, Vector2(16, y + 18), stamp.substr(11, 8), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
			var linked: bool = str(r["evidence"]) != ""
			if linked:
				draw_circle(Vector2(x_rule, y + 12), 6, Palette.INK)
			else:
				draw_circle(Vector2(x_rule, y + 12), 6, Palette.PAPER)
				draw_arc(Vector2(x_rule, y + 12), 6, 0, TAU, 20, Palette.INK, 2.0)
			var host := str(cs.host_info[r["host"]]["name"]) if cs != null and cs.host_info.has(r["host"]) else str(r["host"])
			var label := "E%d  %s" % [r["n"], host]
			if linked and cs != null:
				label += "  -  " + cs.evidence_label(r["evidence"])
			draw_string(bold if linked else font, Vector2(LEFT, y + 4), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - LEFT - 16, 13, Palette.INK if linked else Palette.GREY)
			var text := str(r["text"])
			if text.length() > 20 and TextUtil.parse_time(text.substr(0, 19)) >= 0:
				text = text.substr(20)
			draw_string(font, Vector2(LEFT, y + 24), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - LEFT - 16, 14, Palette.INK)
			y += ROW
		draw_line(Vector2(x_rule, y_start), Vector2(x_rule, y - ROW + 18), Palette.INK, 2.0)


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	var v := UiKit.vbox(6)
	add_child(UiKit.fill(UiKit.margin(v, 14, 10, 14, 10)))
	header = UiKit.label("", 14, Palette.INK_SOFT)
	v.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	view = TimelineView.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(view)
	v.add_child(scroll)
	refresh()


func refresh() -> void:
	if view == null:
		return
	var cs: CaseState = main.session.case
	if cs == null:
		header.text = "No case open."
		view.set_rows(null, [])
		return
	var rows := cs.timeline()
	header.text = "%d timed item%s from the case file. Filled dots are linked to the case questions." % [rows.size(), "" if rows.size() == 1 else "s"]
	view.set_rows(cs, rows)
