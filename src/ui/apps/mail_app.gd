## Mail and chat: the cast's messages (newest first) and, for the selected one, its whole thread.
## Replies that need a decision show numbered choices (keys 1-4 or click); choosing sends the reply,
## sets the case's flags and can change reputation and what happens next.
class_name MailApp
extends Control

var main: Node = null
var list: ItemList = null
var thread_box: VBoxContainer = null
var scroll: ScrollContainer = null
var selected_id: String = ""
var _ids: PackedStringArray = []


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	var split := HSplitContainer.new()
	split.split_offset = 300
	add_child(UiKit.fill(split))
	var left := UiKit.vbox(6)
	left.custom_minimum_size.x = 260
	left.add_child(UiKit.margin(UiKit.caps("Inbox"), 10, 8, 6, 0))
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_font_size_override("font_size", 14)
	list.item_selected.connect(func(i: int) -> void: select(_ids[i]))
	list.max_text_lines = 2
	list.auto_height = false
	# Typing in the list must not search it: the number keys choose replies (see _unhandled_key_input).
	list.allow_search = false
	# A click on the message already shown still opens it, so a new message is marked read.
	list.allow_reselect = true
	var list_margin := UiKit.margin(list, 8, 0, 0, 8)
	list_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(list_margin)
	split.add_child(left)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thread_box = UiKit.vbox(14)
	thread_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var thread_margin := UiKit.margin(thread_box, 18, 14, 18, 14)
	thread_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(thread_margin)
	split.add_child(scroll)
	refresh()


func refresh() -> void:
	if list == null:
		return
	list.clear()
	_ids = PackedStringArray()
	var cs: CaseState = main.session.case
	if cs == null:
		_show_empty("No case open.")
		return
	var inbox := cs.inbox()
	inbox.reverse()
	for m in inbox:
		if m["reply_of"] != "":
			continue
		var mark := "  "
		if not m.get("choices", []).is_empty() and m["chosen"] == "":
			mark = "? "
		elif not m["read"]:
			mark = "* "
		var kind := "chat" if m["channel"] == "chat" else "mail"
		list.add_item("%s%s  %s: %s" % [mark, _time(cs, m), m["from"], m.get("subject", "")])
		list.set_item_tooltip(list.item_count - 1, "%s from %s: %s" % [kind, m["from"], m.get("subject", "")])
		_ids.append(m["id"])
		if not m["read"]:
			list.set_item_custom_fg_color(list.item_count - 1, Palette.INK)
	if selected_id == "" and _ids.size() > 0:
		selected_id = _ids[0]
	var idx := _ids.find(selected_id)
	if idx >= 0:
		list.select(idx)
		_show_thread(selected_id)
	else:
		_show_empty("Nothing selected.")


## Gives the keyboard to the message list (Up and Down move through it; 1-4 choose a reply).
func focus_list() -> void:
	if list != null and list.is_visible_in_tree():
		list.grab_focus()


static func _time(cs: CaseState, m: Dictionary) -> String:
	return TextUtil.format_time(cs.start_unix + int(m["at_clock"]) * 60, false).substr(11, 5)


## Opens a message (marks it read: reading costs a case minute the first time).
func select(id: String) -> void:
	selected_id = id
	var cs: CaseState = main.session.case
	if cs == null:
		return
	var m := cs.message(id)
	if not m.is_empty() and m["delivered"] and not m["read"]:
		main.act({"type": "read", "msg": id})
	else:
		_show_thread(id)


## Sends one of a message's replies (the same call the buttons and number keys make).
func choose(msg_id: String, choice_id: String) -> Dictionary:
	selected_id = msg_id
	main.sound.play("key")
	return main.act({"type": "choose", "msg": msg_id, "choice": choice_id})


func _show_empty(text: String) -> void:
	for c in thread_box.get_children():
		c.queue_free()
	thread_box.add_child(UiKit.label(text, 15, Palette.GREY))


func _show_thread(id: String) -> void:
	for c in thread_box.get_children():
		thread_box.remove_child(c)
		c.queue_free()
	var cs: CaseState = main.session.case
	var m := cs.message(id)
	if m.is_empty():
		return
	var thread: Array = []
	for x in cs.inbox():
		if x["thread"] == m["thread"]:
			thread.append(x)
	thread_box.add_child(UiKit.label(str(m.get("subject", "")), 22, Palette.INK, true))
	thread_box.add_child(UiKit.rule(2))
	for x in thread:
		var block := UiKit.vbox(6)
		var head := UiKit.hbox(10)
		var who := UiKit.label(str(x["from"]).to_upper(), 13, Palette.PAPER if x["from"] == "You" else Palette.INK, true)
		if x["from"] == "You":
			var tag := UiKit.panel(who, Palette.INK, 0, 3)
			head.add_child(tag)
		else:
			head.add_child(who)
		head.add_child(UiKit.label("%s  %s" % [x["channel"], _time(cs, x)], 13, Palette.GREY))
		block.add_child(head)
		var body := UiKit.prose(str(x["body"]), 17)
		body.custom_minimum_size.x = 200
		block.add_child(body)
		thread_box.add_child(block)
		thread_box.add_child(UiKit.rule(1, Palette.FAINT))
	var pending: Dictionary = {}
	for x in thread:
		if not x.get("choices", []).is_empty() and x["chosen"] == "":
			pending = x
	if not pending.is_empty() and not cs.filed:
		thread_box.add_child(UiKit.caps("Your reply (1-%d)" % pending["choices"].size(), 13, Palette.RED))
		var n := 1
		for c in pending["choices"]:
			var b := UiKit.button("%d   %s" % [n, c["label"]])
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var mid: String = pending["id"]
			var cid: String = c["id"]
			b.pressed.connect(func() -> void: choose(mid, cid))
			thread_box.add_child(b)
			n += 1


## Number keys pick a reply while the mail sheet has focus.
func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or main.session.case == null:
		return
	var k := event as InputEventKey
	if k == null or k.keycode < KEY_1 or k.keycode > KEY_4:
		return
	var sheet := get_parent() as Sheet
	if sheet == null or not sheet.active:
		return
	var cs: CaseState = main.session.case
	var m := cs.message(selected_id)
	if m.is_empty():
		return
	for x in cs.inbox():
		if x["thread"] == m["thread"] and not x.get("choices", []).is_empty() and x["chosen"] == "":
			var i := k.keycode - KEY_1
			if i < x["choices"].size():
				choose(x["id"], x["choices"][i]["id"])
				get_viewport().set_input_as_handled()
			return
