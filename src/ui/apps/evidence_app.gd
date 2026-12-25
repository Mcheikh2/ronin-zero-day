## The evidence board: every tagged item as a card, pinned in a column by what it proves (who, how,
## what, when, where). Cards show the line, where it came from, its hash and when it was taken.
class_name EvidenceApp
extends Control

const COLUMNS: PackedStringArray = ["who", "how", "what", "when", "where", "other", ""]
const TITLES := {"who": "WHO", "how": "HOW", "what": "WHAT", "when": "WHEN", "where": "WHERE", "other": "OTHER", "": "UNLINKED"}

var main: Node = null
var header: Label = null
var board: HBoxContainer = null


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	var v := UiKit.vbox(8)
	add_child(UiKit.fill(UiKit.margin(v, 14, 10, 14, 10)))
	header = UiKit.label("", 14, Palette.INK_SOFT)
	v.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board = UiKit.hbox(12)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(board)
	v.add_child(scroll)
	refresh()


func refresh() -> void:
	if board == null:
		return
	for c in board.get_children():
		board.remove_child(c)
		c.queue_free()
	var cs: CaseState = main.session.case
	if cs == null:
		header.text = "No case open."
		return
	var linked := cs.evidence_found.size()
	header.text = "Case file: %d item%s  ·  %d of %d linked to the case questions  ·  tag FILE:LINE in the terminal" % [
		cs.tags.size(), "" if cs.tags.size() == 1 else "s", linked, cs.evidence_defs.size()]
	var by_col := {}
	for k in COLUMNS:
		by_col[k] = []
	for t in cs.tags:
		var kind := cs.evidence_kind(t["evidence"]) if t["evidence"] != "" else ""
		if not by_col.has(kind):
			kind = "other"
		by_col[kind].append(t)
	for k in COLUMNS:
		if by_col[k].is_empty() and k != "who" and k != "how" and k != "what":
			continue
		var col := UiKit.vbox(10)
		col.custom_minimum_size.x = 250
		col.add_child(UiKit.caps(TITLES[k], 14, Palette.INK))
		col.add_child(UiKit.rule(2))
		if by_col[k].is_empty():
			col.add_child(UiKit.label("nothing yet", 13, Palette.GREY))
		for t in by_col[k]:
			col.add_child(_card(cs, t))
		board.add_child(col)


func _card(cs: CaseState, t: Dictionary) -> Control:
	var v := UiKit.vbox(4)
	var top := UiKit.hbox(6)
	top.add_child(UiKit.label("E%d" % t["n"], 14, Palette.INK, true))
	var where := "%s:%s%s" % [cs.host_info[t["host"]]["name"], t["path"], (":%d" % t["line"]) if int(t["line"]) > 0 else ""]
	var w := UiKit.label(where, 12, Palette.GREY)
	w.clip_text = true
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(w)
	var n: int = t["n"]
	var x := UiKit.button("x", func() -> void: main.act({"type": "cmd", "line": "untag E%d" % n}))
	x.tooltip_text = "Remove from the case file"
	x.add_theme_font_size_override("font_size", 12)
	top.add_child(x)
	v.add_child(top)
	if t["evidence"] != "":
		v.add_child(UiKit.label(cs.evidence_label(t["evidence"]), 14, Palette.INK, true))
	var line := UiKit.label(str(t["text"]), 13, Palette.INK_SOFT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 220
	v.add_child(line)
	v.add_child(UiKit.label("sha256 %s  case min %d" % [str(t["sha256"]).left(10), t["at"]], 11, Palette.GREY))
	var p := UiKit.panel(v, Palette.PAPER, 2, 8)
	if t["evidence"] == "":
		p.add_theme_stylebox_override("panel", ThemeFactory.box(Palette.PAPER_SHADE, Palette.GREY, 1, Vector4(8, 8, 8, 8)))
	return p
