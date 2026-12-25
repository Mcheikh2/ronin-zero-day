## The cases board: rank and experience, standing with clients, the City and the press, and the cases
## on offer (with what each still needs). Closed cases can be replayed as practice with a new seed,
## and missions made in the editor are played here too.
class_name CasesApp
extends Control

var main: Node = null
var top: VBoxContainer = null
var list: VBoxContainer = null


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	var v := UiKit.vbox(12)
	add_child(UiKit.fill(UiKit.margin(v, 16, 12, 16, 12)))
	top = UiKit.vbox(8)
	v.add_child(top)
	v.add_child(UiKit.rule(2))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list = UiKit.vbox(12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	v.add_child(scroll)
	refresh()


func refresh() -> void:
	if list == null:
		return
	for ch in top.get_children() + list.get_children():
		ch.get_parent().remove_child(ch)
		ch.queue_free()
	var s: Session = main.session
	var c: Campaign = s.campaign
	var head := UiKit.hbox(16)
	var rank := UiKit.vbox(2)
	rank.add_child(UiKit.caps("Rank"))
	rank.add_child(UiKit.label(c.rank_name(), 20, Palette.INK, true))
	head.add_child(rank)
	var xpbox := UiKit.vbox(4)
	xpbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nxt := c.next_rank_xp()
	xpbox.add_child(UiKit.caps("Experience  %d%s" % [c.xp, "" if nxt < 0 else " / %d for %s" % [nxt, c.rank_name(c.rank() + 1)]]))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(200, 14)
	var lo: int = int(Campaign.RANKS[c.rank()][1])
	bar.min_value = 0
	bar.max_value = 1 if nxt < 0 else nxt - lo
	bar.value = 1 if nxt < 0 else c.xp - lo
	xpbox.add_child(bar)
	head.add_child(xpbox)
	top.add_child(head)
	var reps := UiKit.hbox(18)
	for g in Campaign.GROUPS:
		reps.add_child(_rep_meter(Campaign.GROUP_NAMES[g], int(c.rep[g])))
	top.add_child(reps)
	if c.ending != "":
		top.add_child(UiKit.label("The campaign is over (%s). Start a new career from the title screen." % c.ending, 14, Palette.RED))

	var open_case := s.case_open()
	for o in s.offers():
		list.add_child(_offer_row(o, open_case))
	if not s.user_missions.is_empty():
		list.add_child(UiKit.caps("Made in the editor (practice)", 13, Palette.INK))
		for m in s.user_missions:
			var o2 := {"id": m["id"], "title": m["title"], "client": m["client"], "summary": m.get("summary", ""),
				"available": false, "done": false, "reason": "practice", "final": false, "user": true}
			list.add_child(_offer_row(o2, open_case))


func _rep_meter(group_name: String, value: int) -> Control:
	var box := UiKit.vbox(3)
	box.add_child(UiKit.caps("%s  %+d" % [group_name, value]))
	var meter := RepMeter.new()
	meter.value = value
	meter.custom_minimum_size = Vector2(150, 12)
	box.add_child(meter)
	return box


class RepMeter extends Control:
	var value := 0
	func _draw() -> void:
		var w := size.x
		var mid := w / 2.0
		draw_rect(Rect2(Vector2.ZERO, size), Palette.PAPER)
		draw_rect(Rect2(Vector2.ZERO, size), Palette.INK, false, 1.0)
		var span := clampf(value / float(Campaign.REP_LIMIT), -1.0, 1.0) * (w / 2.0 - 2)
		var r := Rect2(Vector2(mid, 2), Vector2(span, size.y - 4)).abs()
		draw_rect(r, Palette.RED if value < 0 else Palette.INK)
		draw_line(Vector2(mid, 0), Vector2(mid, size.y), Palette.INK, 1.0)


func _offer_row(o: Dictionary, open_case: bool) -> Control:
	var v := UiKit.vbox(4)
	var h := UiKit.hbox(10)
	var title := UiKit.label(str(o["title"]), 18, Palette.INK if (o["available"] or o["done"] or o.get("user", false)) else Palette.GREY, true)
	h.add_child(title)
	if o.get("final", false):
		h.add_child(UiKit.caps("final", 11, Palette.INK))
	var state := ""
	if o["done"]:
		state = str(main.session.campaign.completed.get(o["id"], {}).get("stamp", "CLOSED"))
	elif o["available"]:
		state = "OPEN"
	elif o.get("user", false):
		state = "PRACTICE"
	else:
		state = "LOCKED"
	var st := UiKit.caps(state, 12, Palette.RED if state == "FAILED" else Palette.INK)
	h.add_child(st)
	h.add_child(UiKit.expand(UiKit.spacer()))
	var id: String = o["id"]
	if o["available"]:
		var b := UiKit.button("Take the case", func() -> void: main.start_case(id, false))
		b.disabled = open_case
		h.add_child(b)
	elif o["done"] or o.get("user", false):
		var src := "user" if o.get("user", false) else "bundled"
		var p := UiKit.button("Practice (new seed)", func() -> void: main.start_case(id, true, src))
		p.disabled = open_case
		h.add_child(p)
	v.add_child(h)
	v.add_child(UiKit.label(str(o["client"]), 13, Palette.INK_SOFT))
	var sm := UiKit.prose(str(o["summary"]), 15, 400, Palette.INK if o["available"] else Palette.INK_SOFT)
	v.add_child(sm)
	if not o["available"] and not o["done"] and not o.get("user", false):
		v.add_child(UiKit.label(str(o["reason"]), 12, Palette.GREY))
	var p2 := UiKit.panel(v, Palette.PAPER if o["available"] else Palette.PAPER_SHADE, 2 if o["available"] else 1, 12)
	return p2
