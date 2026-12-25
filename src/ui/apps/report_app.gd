## The report: the client's questions with an answer field each (text, time, number or one of the
## options). Ines can review a draft twice (30 case minutes each); filing closes the case. A finding
## earns full points only when the case file holds a record that supports it.
class_name ReportApp
extends Control

var main: Node = null
var form: VBoxContainer = null
var status: Label = null
var review_btn: Button = null
var file_btn: Button = null
var _fields: Dictionary = {}   ## question id -> LineEdit or OptionButton
var _confirm := false


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	var v := UiKit.vbox(10)
	add_child(UiKit.fill(UiKit.margin(v, 16, 12, 16, 12)))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	form = UiKit.vbox(14)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(form)
	v.add_child(scroll)
	v.add_child(UiKit.rule(2))
	var row := UiKit.hbox(10)
	status = UiKit.label("", 13, Palette.INK_SOFT)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(status)
	review_btn = UiKit.button("Ask Ines to review", request_review)
	row.add_child(review_btn)
	file_btn = UiKit.button("File the report", file_report)
	row.add_child(file_btn)
	v.add_child(row)
	rebuild()


## Rebuilds the form for the open case (called when a case opens).
func rebuild() -> void:
	if form == null:
		return
	for c in form.get_children():
		form.remove_child(c)
		c.queue_free()
	_fields.clear()
	_confirm = false
	var cs: CaseState = main.session.case
	if cs == null:
		form.add_child(UiKit.label("No case open.", 15, Palette.GREY))
		refresh()
		return
	form.add_child(UiKit.label("REPORT TO " + str(cs.mission.get("client", "")).to_upper(), 18, Palette.INK, true))
	form.add_child(UiKit.prose("Answer what the client asked. Name a person only when independent records agree: a wrong name fails the case.", 15, 400, Palette.INK_SOFT))
	var n := 1
	for q in cs.questions:
		var box := UiKit.vbox(6)
		var head := UiKit.hbox(8)
		head.add_child(UiKit.label("%d." % n, 15, Palette.INK, true))
		var prompt := UiKit.prose(str(q["prompt"]), 16, 600)
		prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(prompt)
		if q.get("fatal", false):
			head.add_child(UiKit.caps("accusation", 11, Palette.RED))
		box.add_child(head)
		var qid: String = q["id"]
		if q["kind"] == "choice":
			var ob := OptionButton.new()
			ob.add_item("(no answer)")
			for o in q.get("options", []):
				ob.add_item(str(o))
			ob.fit_to_longest_item = false
			ob.clip_text = true
			ob.item_selected.connect(func(i: int) -> void: set_answer(qid, "" if i == 0 else str(i)))
			box.add_child(ob)
			_fields[qid] = ob
		else:
			var hint := {"time": "time, e.g. 2031-03-12 06:14 or 06:14", "number": "a number", "text": "your answer"}
			var e := UiKit.line_edit(hint.get(q["kind"], "answer"))
			e.text_submitted.connect(func(text: String) -> void: set_answer(qid, text))
			e.focus_exited.connect(func() -> void: _commit(qid))
			box.add_child(e)
			_fields[qid] = e
		form.add_child(box)
		n += 1
	refresh()


func _commit(qid: String) -> void:
	var cs: CaseState = main.session.case
	if cs == null or cs.filed or not _fields.has(qid):
		return
	var e := _fields[qid] as LineEdit
	if e != null and str(cs.answers.get(qid, "")) != e.text.strip_edges():
		set_answer(qid, e.text)


## Records an answer (the same call the fields make). Choice answers may be the option number.
func set_answer(qid: String, text: String) -> Dictionary:
	_confirm = false
	return main.act({"type": "answer", "q": qid, "text": text})


func refresh() -> void:
	if status == null:
		return
	var cs: CaseState = main.session.case
	if cs == null:
		status.text = ""
		review_btn.disabled = true
		file_btn.disabled = true
		return
	for qid in _fields:
		var given := str(cs.answers.get(qid, ""))
		var f: Control = _fields[qid]
		if f is OptionButton:
			var ob := f as OptionButton
			var q := cs.question(qid)
			var idx: int = (q.get("options", []) as Array).find(given) + 1
			if ob.selected != idx:
				ob.select(idx)
			ob.disabled = cs.filed
		elif f is LineEdit:
			var e := f as LineEdit
			if not e.has_focus() and e.text != given:
				e.text = given
			e.editable = not cs.filed
	var answered := 0
	for q in cs.questions:
		if str(cs.answers.get(q["id"], "")) != "":
			answered += 1
	var left := CaseState.MAX_REVIEWS - cs.reviews
	status.text = "%d of %d answered  ·  case file %d items  ·  reviews left %d" % [answered, cs.questions.size(), cs.tags.size(), left]
	review_btn.disabled = cs.filed or left <= 0
	review_btn.text = "Ask Ines to review (30 min)"
	file_btn.disabled = cs.filed
	file_btn.text = "Click again to file" if _confirm else "File the report"


func request_review() -> Dictionary:
	var r: Dictionary = main.act({"type": "review"})
	if r.get("ok", false):
		main.desktop.toast("\n".join(r.get("lines", PackedStringArray())))
	return r


## First press asks for confirmation; the second files (the tour and tests pass force = true).
func file_report(force: bool = false) -> Dictionary:
	var cs: CaseState = main.session.case
	if cs == null or cs.filed:
		return {}
	for qid in _fields:
		_commit(qid)
	if not force and not _confirm:
		_confirm = true
		refresh()
		return {}
	_confirm = false
	return main.act({"type": "file"})
