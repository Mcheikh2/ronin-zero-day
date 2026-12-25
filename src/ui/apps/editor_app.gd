## The mission editor: build a case on the workstation itself. Tabs edit the case details, hosts and
## their files, mail with replies, evidence, questions and the walkthrough; Validate builds the case
## over three seeds and plays the walkthrough; Save writes it to the player's missions folder; Play opens it as a
## practice case. Every change goes through MissionDraft, the same model the editor test drives.
class_name EditorApp
extends Control

var main: Node = null
var draft: MissionDraft = null
var tabs: TabContainer = null
var out: RichTextLabel = null
var opener: OptionButton = null
var _open_ids: Array = []
var _last_valid := false

# header
var f_id: LineEdit
var f_title: LineEdit
var f_client: LineEdit
var f_start: LineEdit
var f_deadline: LineEdit
var f_summary: LineEdit
# hosts and files
var host_list: ItemList
var h_id: LineEdit
var h_name: LineEdit
var h_addr: LineEdit
var h_scope: OptionButton
var h_flag: LineEdit
var file_list: ItemList
var file_path: LineEdit
var file_text: TextEdit
# mail
var msg_list: ItemList
var m_id: LineEdit
var m_from: LineEdit
var m_subject: LineEdit
var m_at: LineEdit
var m_channel: OptionButton
var m_body: TextEdit
var c_id: LineEdit
var c_label: LineEdit
var c_reply: LineEdit
var c_flag: LineEdit
# evidence
var ev_list: ItemList
var e_id: LineEdit
var e_host: LineEdit
var e_path: LineEdit
var e_line: LineEdit
var e_label: LineEdit
var e_kind: OptionButton
# questions
var q_list: ItemList
var q_id: LineEdit
var q_prompt: LineEdit
var q_kind: OptionButton
var q_answer: LineEdit
var q_options: TextEdit
var q_evidence: LineEdit
var q_points: SpinBox
var q_fatal: CheckBox
# walkthrough and json
var w_text: TextEdit
var j_text: TextEdit


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	var v := UiKit.vbox(8)
	add_child(UiKit.fill(UiKit.margin(v, 12, 10, 12, 10)))
	var bar := UiKit.hbox(8)
	bar.add_child(UiKit.button("New", func() -> void: new_draft("my_case", "My Case")))
	opener = OptionButton.new()
	opener.custom_minimum_size.x = 260
	opener.item_selected.connect(_on_open_selected)
	bar.add_child(opener)
	bar.add_child(UiKit.expand(UiKit.spacer()))
	bar.add_child(UiKit.button("Validate", func() -> void: validate_draft()))
	bar.add_child(UiKit.button("Save", func() -> void: save_draft()))
	bar.add_child(UiKit.button("Play as practice", func() -> void: play_draft()))
	v.add_child(bar)

	var head := GridContainer.new()
	head.columns = 6
	head.add_theme_constant_override("h_separation", 8)
	head.add_theme_constant_override("v_separation", 6)
	f_id = _field(head, "id", "my_case")
	f_title = _field(head, "title", "Case title")
	f_client = _field(head, "client", "Client")
	f_start = _field(head, "starts", "2031-04-01 09:00")
	f_deadline = _field(head, "minutes", "480")
	f_summary = _field(head, "summary", "One line for the cases board")
	v.add_child(head)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_child(_hosts_tab())
	tabs.add_child(_mail_tab())
	tabs.add_child(_evidence_tab())
	tabs.add_child(_questions_tab())
	tabs.add_child(_walk_tab())
	tabs.add_child(_json_tab())
	tabs.tab_changed.connect(func(_i: int) -> void: _pull_text_tabs())
	v.add_child(tabs)

	out = UiKit.rich(false, 13)
	out.custom_minimum_size.y = 96
	out.add_theme_stylebox_override("normal", ThemeFactory.box(Palette.PAPER_SHADE, Palette.INK, 1, Vector4(10, 6, 10, 6)))
	v.add_child(out)
	_fill_opener()
	new_draft("my_case", "My Case")


func _field(grid: GridContainer, label: String, placeholder: String) -> LineEdit:
	grid.add_child(UiKit.caps(label, 11, Palette.INK_SOFT))
	var e := UiKit.line_edit(placeholder)
	e.custom_minimum_size.x = 150
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(e)
	return e


func _labeled(parent: Control, label: String, c: Control) -> Control:
	var row := UiKit.hbox(6)
	var l := UiKit.caps(label, 11, Palette.INK_SOFT)
	l.custom_minimum_size.x = 92
	row.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(c)
	parent.add_child(row)
	return c


func _option(items: PackedStringArray) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	return o


func _list() -> ItemList:
	var l := ItemList.new()
	l.custom_minimum_size = Vector2(200, 120)
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 13)
	return l


func _hosts_tab() -> Control:
	var h := UiKit.hbox(12)
	h.name = "Hosts and files"
	var left := UiKit.vbox(6)
	left.custom_minimum_size.x = 300
	host_list = _list()
	host_list.item_selected.connect(func(i: int) -> void: _show_host(i))
	left.add_child(host_list)
	h_id = _labeled(left, "id", UiKit.line_edit("srv")) as LineEdit
	h_name = _labeled(left, "name", UiKit.line_edit("files.lab")) as LineEdit
	h_addr = _labeled(left, "address", UiKit.line_edit("198.51.100.20")) as LineEdit
	h_scope = _labeled(left, "scope", _option(PackedStringArray(["in", "consent", "out"]))) as OptionButton
	h_flag = _labeled(left, "consent flag", UiKit.line_edit("flag set by a reply")) as LineEdit
	var hb := UiKit.hbox(6)
	hb.add_child(UiKit.button("Add / update host", func() -> void: add_host_from_form()))
	hb.add_child(UiKit.button("Remove", func() -> void: _remove_selected("hosts", host_list)))
	left.add_child(hb)
	h.add_child(left)
	var mid := UiKit.vbox(6)
	mid.custom_minimum_size.x = 260
	file_list = _list()
	file_list.item_selected.connect(func(i: int) -> void: _show_file(i))
	mid.add_child(file_list)
	file_path = _labeled(mid, "path", UiKit.line_edit("/var/log/access.log")) as LineEdit
	var fb := UiKit.hbox(6)
	fb.add_child(UiKit.button("Save file", func() -> void: save_file_from_form()))
	fb.add_child(UiKit.button("Remove", func() -> void: _remove_file()))
	mid.add_child(fb)
	h.add_child(mid)
	file_text = TextEdit.new()
	file_text.placeholder_text = "File contents. {{variables}} are filled per seed."
	file_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	file_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	file_text.add_theme_font_size_override("font_size", 13)
	h.add_child(file_text)
	return h


func _mail_tab() -> Control:
	var h := UiKit.hbox(12)
	h.name = "Mail"
	msg_list = _list()
	msg_list.custom_minimum_size.x = 260
	msg_list.item_selected.connect(func(i: int) -> void: _show_message(i))
	h.add_child(msg_list)
	var form := UiKit.vbox(6)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_id = _labeled(form, "id", UiKit.line_edit("brief")) as LineEdit
	m_from = _labeled(form, "from", UiKit.line_edit("Ines Okafor")) as LineEdit
	m_subject = _labeled(form, "subject", UiKit.line_edit("New case")) as LineEdit
	m_at = _labeled(form, "at minute", UiKit.line_edit("0")) as LineEdit
	m_channel = _labeled(form, "channel", _option(PackedStringArray(["mail", "chat"]))) as OptionButton
	m_body = TextEdit.new()
	m_body.custom_minimum_size.y = 90
	m_body.placeholder_text = "Message body"
	_labeled(form, "body", m_body)
	form.add_child(UiKit.button("Add / update message", func() -> void: add_message_from_form()))
	form.add_child(UiKit.rule(1))
	form.add_child(UiKit.caps("A reply the player can choose (for the selected message)", 11, Palette.INK_SOFT))
	c_id = _labeled(form, "choice id", UiKit.line_edit("agree")) as LineEdit
	c_label = _labeled(form, "label", UiKit.line_edit("What the button says")) as LineEdit
	c_reply = _labeled(form, "reply", UiKit.line_edit("What the analyst writes")) as LineEdit
	c_flag = _labeled(form, "sets flag", UiKit.line_edit("optional flag name")) as LineEdit
	form.add_child(UiKit.button("Add reply", func() -> void: add_choice_from_form()))
	h.add_child(form)
	return h


func _evidence_tab() -> Control:
	var h := UiKit.hbox(12)
	h.name = "Evidence"
	ev_list = _list()
	ev_list.custom_minimum_size.x = 300
	ev_list.item_selected.connect(func(i: int) -> void: _show_evidence(i))
	h.add_child(ev_list)
	var form := UiKit.vbox(6)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_id = _labeled(form, "id", UiKit.line_edit("ev_login")) as LineEdit
	e_host = _labeled(form, "host id", UiKit.line_edit("srv")) as LineEdit
	e_path = _labeled(form, "path", UiKit.line_edit("/var/log/access.log")) as LineEdit
	e_line = _labeled(form, "line contains", UiKit.line_edit("text that marks the line (empty: whole file)")) as LineEdit
	e_label = _labeled(form, "label", UiKit.line_edit("What it proves")) as LineEdit
	e_kind = _labeled(form, "kind", _option(MissionSchema.EVIDENCE_KINDS)) as OptionButton
	form.add_child(UiKit.button("Add / update evidence", func() -> void: add_evidence_from_form()))
	h.add_child(form)
	return h


func _questions_tab() -> Control:
	var h := UiKit.hbox(12)
	h.name = "Questions"
	q_list = _list()
	q_list.custom_minimum_size.x = 300
	q_list.item_selected.connect(func(i: int) -> void: _show_question(i))
	h.add_child(q_list)
	var form := UiKit.vbox(6)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_id = _labeled(form, "id", UiKit.line_edit("q_ip")) as LineEdit
	q_prompt = _labeled(form, "prompt", UiKit.line_edit("The question")) as LineEdit
	q_kind = _labeled(form, "kind", _option(MissionSchema.QUESTION_KINDS)) as OptionButton
	q_answer = _labeled(form, "answer", UiKit.line_edit("The right answer (choice: one of the options)")) as LineEdit
	q_options = TextEdit.new()
	q_options.custom_minimum_size.y = 70
	q_options.placeholder_text = "Options, one per line (choice questions)"
	_labeled(form, "options", q_options)
	q_evidence = _labeled(form, "evidence ids", UiKit.line_edit("ev_login, ev_other")) as LineEdit
	q_points = SpinBox.new()
	q_points.min_value = 1
	q_points.max_value = 50
	q_points.value = 10
	_labeled(form, "points", q_points)
	q_fatal = CheckBox.new()
	q_fatal.text = "an accusation: a wrong answer fails the case"
	form.add_child(q_fatal)
	form.add_child(UiKit.button("Add / update question", func() -> void: add_question_from_form()))
	h.add_child(form)
	return h


func _walk_tab() -> Control:
	var v := UiKit.vbox(6)
	v.name = "Walkthrough"
	v.add_child(UiKit.label("One step per line: read MSG | cmd LINE | tag_grep PATH | TEXT | choose MSG CHOICE | answer Q TEXT | file | expect OUTCOME", 12, Palette.INK_SOFT))
	w_text = TextEdit.new()
	w_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w_text.add_theme_font_size_override("font_size", 13)
	v.add_child(w_text)
	v.add_child(UiKit.button("Apply walkthrough", func() -> void: apply_walkthrough_text()))
	return v


func _json_tab() -> Control:
	var v := UiKit.vbox(6)
	v.name = "JSON"
	v.add_child(UiKit.label("The mission file. Paste a shared mission here and import it; nothing runs, it is validated as data.", 12, Palette.INK_SOFT))
	j_text = TextEdit.new()
	j_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	j_text.add_theme_font_size_override("font_size", 12)
	v.add_child(j_text)
	var row := UiKit.hbox(8)
	row.add_child(UiKit.button("Refresh from the draft", func() -> void: j_text.text = draft.to_json()))
	row.add_child(UiKit.button("Import this text", func() -> void: import_json(j_text.text)))
	v.add_child(row)
	return v


# --- Model sync ---------------------------------------------------------------------------------

func _fill_opener() -> void:
	opener.clear()
	_open_ids.clear()
	opener.add_item("Open a mission as a template...")
	_open_ids.append(null)
	for m in main.session.catalog:
		opener.add_item("campaign: " + str(m["title"]))
		_open_ids.append(m)
	for m in main.session.user_missions:
		opener.add_item("mine: " + str(m["title"]))
		_open_ids.append(m)


func _on_open_selected(i: int) -> void:
	if i > 0 and i < _open_ids.size() and _open_ids[i] != null:
		open_mission(_open_ids[i])
	opener.select(0)


func new_draft(id: String, title: String) -> void:
	draft = MissionDraft.starter(id, title)
	_load_into_forms()
	_say("New case from the starter template: it validates as it stands. Change it, then Validate and Save.", false)


func open_mission(m: Dictionary) -> void:
	draft = MissionDraft.from_mission(m)
	_load_into_forms()
	_say("Opened '%s' as a template. Give it a new id before saving." % m.get("title", ""), false)


func _load_into_forms() -> void:
	var d := draft.data
	f_id.text = str(d.get("id", ""))
	f_title.text = str(d.get("title", ""))
	f_client.text = str(d.get("client", ""))
	f_start.text = str(d.get("start_time", ""))
	f_deadline.text = str(d.get("deadline_minutes", 480))
	f_summary.text = str(d.get("summary", ""))
	w_text.text = MissionDraft.steps_to_text(d.get("walkthrough", []))
	j_text.text = draft.to_json()
	_refresh_lists()


func _refresh_lists() -> void:
	host_list.clear()
	for h in draft.data.get("hosts", []):
		host_list.add_item("%s  %s  [%s]" % [h.get("id", ""), h.get("address", ""), h.get("scope", "")])
	file_list.clear()
	msg_list.clear()
	for m in draft.data.get("messages", []):
		msg_list.add_item("%s  @%s  %s (%d replies)" % [m.get("id", ""), m.get("at", 0), m.get("from", ""), (m.get("choices", []) as Array).size()])
	ev_list.clear()
	for e in draft.data.get("evidence", []):
		ev_list.add_item("%s  %s:%s" % [e.get("id", ""), e.get("host", ""), e.get("path", "")])
	q_list.clear()
	for q in draft.data.get("questions", []):
		q_list.add_item("%s  %s%s" % [q.get("id", ""), q.get("kind", ""), "  (accusation)" if q.get("fatal", false) else ""])


func apply_header() -> void:
	draft.set_field("id", f_id.text.strip_edges())
	draft.set_field("title", f_title.text.strip_edges())
	draft.set_field("client", f_client.text.strip_edges())
	draft.set_field("start_time", f_start.text.strip_edges())
	draft.set_field("summary", f_summary.text.strip_edges())
	draft.set_field("deadline_minutes", int(f_deadline.text) if f_deadline.text.strip_edges().is_valid_int() else 480)


func _pull_text_tabs() -> void:
	if draft != null:
		j_text.text = draft.to_json()


func _selected_host_id() -> String:
	var sel := host_list.get_selected_items()
	if sel.is_empty():
		return ""
	return str(draft.data["hosts"][sel[0]].get("id", ""))


func _show_host(i: int) -> void:
	var h: Dictionary = draft.data["hosts"][i]
	h_id.text = str(h.get("id", ""))
	h_name.text = str(h.get("name", ""))
	h_addr.text = str(h.get("address", ""))
	h_scope.select(maxi(0, ["in", "consent", "out"].find(str(h.get("scope", "in")))))
	h_flag.text = str(h.get("consent_flag", ""))
	file_list.clear()
	for f in h.get("files", []):
		file_list.add_item(str(f.get("path", "")))
	file_path.text = ""
	file_text.text = ""


func _show_file(i: int) -> void:
	var hid := _selected_host_id()
	var files := draft.files_of(hid)
	if i < files.size():
		file_path.text = str(files[i].get("path", ""))
		file_text.text = str(files[i].get("text", ""))


## Selects a host and one of its files, as clicking them in the two lists does.
func select_host_file(host_index: int, file_index: int) -> void:
	if host_index < 0 or host_index >= host_list.item_count:
		return
	host_list.select(host_index)
	_show_host(host_index)
	if file_index >= 0 and file_index < file_list.item_count:
		file_list.select(file_index)
		_show_file(file_index)


func _show_message(i: int) -> void:
	var m: Dictionary = draft.data["messages"][i]
	m_id.text = str(m.get("id", ""))
	m_from.text = str(m.get("from", ""))
	m_subject.text = str(m.get("subject", ""))
	m_at.text = str(m.get("at", 0))
	m_channel.select(1 if m.get("channel", "mail") == "chat" else 0)
	m_body.text = str(m.get("body", ""))


func _show_evidence(i: int) -> void:
	var e: Dictionary = draft.data["evidence"][i]
	e_id.text = str(e.get("id", ""))
	e_host.text = str(e.get("host", ""))
	e_path.text = str(e.get("path", ""))
	e_line.text = str(e.get("line_contains", ""))
	e_label.text = str(e.get("label", ""))
	e_kind.select(maxi(0, Array(MissionSchema.EVIDENCE_KINDS).find(str(e.get("kind", "other")))))


func _show_question(i: int) -> void:
	var q: Dictionary = draft.data["questions"][i]
	q_id.text = str(q.get("id", ""))
	q_prompt.text = str(q.get("prompt", ""))
	q_kind.select(maxi(0, Array(MissionSchema.QUESTION_KINDS).find(str(q.get("kind", "text")))))
	q_answer.text = str((q.get("answer", [""]) as Array)[0]) if not (q.get("answer", []) as Array).is_empty() else ""
	q_options.text = "\n".join(PackedStringArray(q.get("options", [])))
	q_evidence.text = ", ".join(PackedStringArray(q.get("evidence", [])))
	q_points.value = int(q.get("points", 10))
	q_fatal.button_pressed = bool(q.get("fatal", false))


# --- Actions (buttons call these; so do the tests and the tour) -----------------------------------

func add_host_from_form() -> void:
	var h := {"id": h_id.text.strip_edges(), "name": h_name.text.strip_edges(), "address": h_addr.text.strip_edges(),
		"scope": h_scope.get_item_text(h_scope.selected), "role": "", "desc": ""}
	if h["scope"] == "consent":
		h["consent_flag"] = h_flag.text.strip_edges()
	draft.upsert("hosts", h)
	_refresh_lists()
	_say("Host '%s' saved in the draft." % h["id"], false)


func save_file_from_form() -> void:
	var hid := _selected_host_id()
	if hid == "":
		_say("Select a host first.", true)
		return
	var err := draft.add_file(hid, file_path.text.strip_edges(), file_text.text)
	if err != "":
		_say(err, true)
		return
	var keep := host_list.get_selected_items()[0]
	_refresh_lists()
	host_list.select(keep)
	_show_host(keep)
	_say("File saved in the draft.", false)


func _remove_file() -> void:
	var hid := _selected_host_id()
	if hid != "":
		draft.remove_file(hid, file_path.text.strip_edges())
		var keep := host_list.get_selected_items()[0]
		_refresh_lists()
		host_list.select(keep)
		_show_host(keep)


func _remove_selected(key: String, l: ItemList) -> void:
	var sel := l.get_selected_items()
	if sel.is_empty():
		return
	draft.remove_item(key, str(draft.data[key][sel[0]].get("id", "")))
	_refresh_lists()


func add_message_from_form() -> void:
	var m := {"id": m_id.text.strip_edges(), "thread": m_id.text.strip_edges(), "from": m_from.text.strip_edges(),
		"subject": m_subject.text.strip_edges(), "at": int(m_at.text) if m_at.text.strip_edges().is_valid_int() else 0,
		"channel": m_channel.get_item_text(m_channel.selected), "body": m_body.text}
	draft.upsert("messages", m)
	_refresh_lists()
	_say("Message '%s' saved in the draft." % m["id"], false)


func add_choice_from_form() -> void:
	var sel := msg_list.get_selected_items()
	if sel.is_empty():
		_say("Select a message first.", true)
		return
	var mid := str(draft.data["messages"][sel[0]].get("id", ""))
	var err := draft.add_choice(mid, c_id.text.strip_edges(), c_label.text.strip_edges(), c_reply.text.strip_edges(), c_flag.text.strip_edges())
	_say(err if err != "" else "Reply added to '%s'." % mid, err != "")
	_refresh_lists()


func add_evidence_from_form() -> void:
	var e := {"id": e_id.text.strip_edges(), "host": e_host.text.strip_edges(), "path": e_path.text.strip_edges(),
		"label": e_label.text.strip_edges(), "kind": e_kind.get_item_text(e_kind.selected)}
	if e_line.text.strip_edges() != "":
		e["line_contains"] = e_line.text.strip_edges()
	draft.upsert("evidence", e)
	_refresh_lists()
	_say("Evidence '%s' saved in the draft." % e["id"], false)


func add_question_from_form() -> void:
	var kind := q_kind.get_item_text(q_kind.selected)
	var q := {"id": q_id.text.strip_edges(), "prompt": q_prompt.text.strip_edges(), "kind": kind,
		"answer": [q_answer.text.strip_edges()], "points": int(q_points.value), "fatal": q_fatal.button_pressed, "evidence": []}
	for ev in q_evidence.text.split(",", false):
		if ev.strip_edges() != "":
			q["evidence"].append(ev.strip_edges())
	if kind == "choice":
		var opts: Array = []
		for o in q_options.text.split("\n", false):
			if o.strip_edges() != "":
				opts.append(o.strip_edges())
		q["options"] = opts
	draft.upsert("questions", q)
	_refresh_lists()
	_say("Question '%s' saved in the draft." % q["id"], false)


func apply_walkthrough_text() -> bool:
	var p := MissionDraft.steps_from_text(w_text.text)
	if not p["errors"].is_empty():
		_say("\n".join(p["errors"]), true)
		return false
	draft.data["walkthrough"] = p["steps"]
	_say("Walkthrough: %d steps." % p["steps"].size(), false)
	return true


func import_json(text: String) -> bool:
	var p := MissionStore.parse_text(text)
	if not p["ok"]:
		_say("Not imported:\n" + "\n".join(p["errors"].slice(0, 12)), true)
		return false
	open_mission(p["mission"])
	_say("Imported '%s'. Validate it, then Save to keep it in your missions folder." % str(p["mission"].get("title", "")), false)
	return true


## Validates the draft (schema, three seeds, walkthrough). Returns MissionDraft.validate's result.
func validate_draft() -> Dictionary:
	apply_header()
	if not apply_walkthrough_text():
		return {"ok": false, "errors": PackedStringArray(["walkthrough text"]), "mission": {}}
	var v := draft.validate()
	_last_valid = v["ok"]
	if v["ok"]:
		var steps: Array = v["mission"].get("walkthrough", [])
		_say("Valid. Builds on seeds 1, 2 and 3%s." % (", and its walkthrough of %d steps plays through" % steps.size() if not steps.is_empty() else ""), false)
	else:
		_say("Not valid yet:\n" + "\n".join(v["errors"].slice(0, 14)), true)
	j_text.text = draft.to_json()
	return v


## Saves the draft to the player's missions folder when it validates. Returns {"ok", "error", "path"}.
func save_draft() -> Dictionary:
	var v := validate_draft()
	if not v["ok"]:
		return {"ok": false, "error": "not valid", "path": ""}
	var r := MissionStore.save_user(v["mission"])
	if r["ok"]:
		main.reload_user_missions()
		_fill_opener()
		_say("Saved to %s. Play it from here or from the Cases sheet (practice)." % r["path"], false)
	else:
		_say("Could not save: " + str(r["error"]), true)
	return r


func play_draft() -> String:
	var r := save_draft()
	if not r.get("ok", false):
		return "not saved"
	return main.start_case(str(draft.data["id"]), true, "user")


func _say(text: String, bad: bool) -> void:
	out.text = ""
	out.append_text("[color=%s]%s[/color]" % [UiKit.color_hex(Palette.RED if bad else Palette.INK), UiKit.esc(text)])


## Plain text of the editor's message line (tests read it).
func message_text() -> String:
	return out.get_parsed_text()
