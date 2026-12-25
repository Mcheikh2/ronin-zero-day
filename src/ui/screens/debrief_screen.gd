## After filing: the stamp (SOLVED, CLOSED or, in red, FAILED), what happened next, every finding with
## whether it was right and supported by the case file, and what the case did to the career.
class_name DebriefScreen
extends Control

var main: Node = null
var result: Dictionary = {}
var deltas: Dictionary = {}
var mission: Dictionary = {}
var continue_btn: Button = null


func _init(p_main: Node, p_result: Dictionary, p_deltas: Dictionary, p_mission: Dictionary) -> void:
	main = p_main
	result = p_result
	deltas = p_deltas
	mission = p_mission


func _ready() -> void:
	UiKit.fill(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(UiKit.fill(scroll))
	var page := UiKit.vbox(14)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var page_margin := UiKit.margin(page, 170, 60, 170, 50)
	page_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(page_margin)

	page.add_child(UiKit.caps("Case report  ·  " + str(mission.get("client", "")), 14, Palette.INK_SOFT))
	var head := UiKit.hbox(30)
	var titles := UiKit.vbox(6)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(UiKit.label(str(mission.get("title", "")), 40, Palette.INK, true))
	titles.add_child(UiKit.label(str(result.get("title", "")), 24, Palette.INK, false))
	head.add_child(titles)
	var stamp := Stamp.new()
	stamp.text = str(result.get("stamp", "CLOSED"))
	stamp.custom_minimum_size = Vector2(280, 120)
	head.add_child(stamp)
	page.add_child(head)
	page.add_child(UiKit.rule(3))
	var body := UiKit.prose(str(result.get("text", "")), 19)
	page.add_child(body)
	if result.get("timed_out", false):
		page.add_child(UiKit.label("The deadline passed: the report was filed as it stood.", 15, Palette.RED, true))

	var cols := UiKit.hbox(40)
	var left := UiKit.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(UiKit.caps("Findings  ·  score %d / 100" % int(result.get("score", 0)), 14, Palette.INK))
	left.add_child(UiKit.rule(2))
	for q in result.get("questions", []):
		left.add_child(_finding(q))
	left.add_child(UiKit.label("Evidence linked: %d of %d  ·  case time used: %d min" % [int(result.get("evidence", 0)), int(result.get("evidence_total", 0)), int(result.get("minutes", 0))], 13, Palette.INK_SOFT))
	cols.add_child(left)

	var right := UiKit.vbox(10)
	right.custom_minimum_size.x = 360
	right.add_child(UiKit.caps("Career", 14, Palette.INK))
	right.add_child(UiKit.rule(2))
	if deltas.get("practice", false):
		right.add_child(UiKit.prose("Practice case: the career does not change.", 16, 400, Palette.INK_SOFT))
	else:
		for g in Campaign.GROUPS:
			var d: int = int(deltas.get("rep", {}).get(g, 0))
			var row := UiKit.hbox(10)
			var name_l := UiKit.label(Campaign.GROUP_NAMES[g], 16, Palette.INK)
			name_l.custom_minimum_size.x = 170
			row.add_child(name_l)
			var mark := "no change" if d == 0 else ("%+d  %s" % [d, "up" if d > 0 else "down"])
			row.add_child(UiKit.label(mark, 16, Palette.RED if d < 0 else Palette.INK, d != 0))
			right.add_child(row)
		right.add_child(UiKit.rule(1, Palette.FAINT))
		right.add_child(UiKit.label("+%d experience" % int(deltas.get("xp", 0)), 18, Palette.INK, true))
		var c: Campaign = main.session.campaign
		right.add_child(UiKit.label("%s  ·  %d xp" % [c.rank_name(), c.xp], 15, Palette.INK))
		if int(deltas.get("rank_after", 0)) > int(deltas.get("rank_before", 0)):
			right.add_child(UiKit.panel(UiKit.label("PROMOTED: " + c.rank_name().to_upper(), 16, Palette.PAPER, true), Palette.INK, 2, 10))
		for k in result.get("campaign_flags", {}):
			if k == "meridian_seen":
				right.add_child(UiKit.prose("A name for the Desk's notes: Meridian.", 15, 600))
	cols.add_child(right)
	page.add_child(cols)
	continue_btn = UiKit.button("Back to the desk  (Enter)", func() -> void: main.leave_debrief(), 320)
	page.add_child(continue_btn)
	continue_btn.grab_focus.call_deferred()
	main.sound.play("stamp")


func _finding(q: Dictionary) -> Control:
	var v := UiKit.vbox(2)
	var h := UiKit.hbox(10)
	var verdict := "RIGHT" if q["correct"] and q["supported"] else ("RIGHT, UNSUPPORTED" if q["correct"] else ("WRONG" if str(q["given"]) != "" else "NOT ANSWERED"))
	var col := Palette.INK if q["correct"] else (Palette.RED if str(q["given"]) != "" else Palette.GREY)
	var vl := UiKit.label(verdict, 12, col, true)
	vl.custom_minimum_size.x = 170
	h.add_child(vl)
	var p := UiKit.prose(str(q["prompt"]), 15, 600)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(p)
	h.add_child(UiKit.label("%d/%d" % [q["points"], q["max"]], 13, Palette.INK_SOFT))
	v.add_child(h)
	if str(q["given"]) != "":
		var g := UiKit.label("    you wrote: " + str(q["given"]), 13, Palette.INK_SOFT)
		g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(g)
	return v


class Stamp extends Control:
	var text := "CLOSED"

	func _draw() -> void:
		var col := Palette.RED if text == "FAILED" else Palette.INK
		var font := Palette.mono_bold()
		var fs := 46
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var center := size / 2.0
		draw_set_transform(center, deg_to_rad(-8.0), Vector2.ONE)
		var box := Rect2(Vector2(-tw / 2.0 - 22, -42), Vector2(tw + 44, 84))
		draw_rect(box, col, false, 5.0)
		draw_rect(box.grow(-9), col, false, 2.0)
		draw_string(font, Vector2(-tw / 2.0, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
