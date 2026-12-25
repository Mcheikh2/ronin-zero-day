## The end of a career: which ending was reached, the cases closed on the way and the standing left
## behind. Endings come from the final case's outcome, or "dismissed" after two failed cases.
class_name EndingScreen
extends Control

const ENDINGS := {
	"zero_day": ["Zero Day", "The City and the Courier moved the same morning. The Desk's archive is the most trusted room in Port Varrow."],
	"front_page": ["Front Page", "The story broke in the Courier first. The City followed, embarrassed, and the harbour bids were withdrawn."],
	"ledger_closes": ["The Ledger Closes", "The City acted, quietly and completely. Few people will ever know how close the harbour came to being sold."],
	"buried": ["Buried", "You were right, and it did not matter enough. The rope works were sold in June."],
	"loose_ends": ["Loose Ends", "The tampering was proved; the rest was argued away. Meridian changed its name."],
	"disgraced": ["Disgraced", "A wrong name in the final report undid everything. The Desk closed by summer."],
	"dismissed": ["Dismissed", "Two wrongful reports and Ines let you go. The workstation was wiped for the next analyst."],
	"closed": ["Case Closed", "The last case is filed."],
}

var main: Node = null


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	UiKit.fill(self)
	var c: Campaign = main.session.campaign
	var e: Array = ENDINGS.get(c.ending, ENDINGS["closed"])
	var page := UiKit.vbox(16)
	add_child(UiKit.fill(UiKit.margin(page, 220, 110, 220, 80)))
	page.add_child(UiKit.caps("Ending", 16, Palette.INK_SOFT))
	page.add_child(UiKit.label(str(e[0]).to_upper(), 64, Palette.RED if c.ending in ["disgraced", "dismissed"] else Palette.INK, true))
	page.add_child(UiKit.rule(4))
	page.add_child(UiKit.prose(str(e[1]), 22))
	var cases := UiKit.vbox(6)
	cases.add_child(UiKit.caps("Cases", 14, Palette.INK))
	for m in main.session.catalog:
		if c.completed.has(m["id"]):
			var d: Dictionary = c.completed[m["id"]]
			cases.add_child(UiKit.label("%-8s %-26s %s (%d/100)" % [d["stamp"], m["title"], d["title"], d["score"]], 15, Palette.RED if d["failed"] else Palette.INK))
	page.add_child(cases)
	page.add_child(UiKit.label("%s  ·  %d xp  ·  clients %+d  ·  City %+d  ·  press %+d  ·  career seed %d" % [c.rank_name(), c.xp, c.rep["clients"], c.rep["city"], c.rep["press"], c.campaign_seed], 15, Palette.INK_SOFT))
	page.add_child(UiKit.prose("Every career seed builds different logs, addresses, times and keys. Other replies lead to other endings.", 16, 400, Palette.INK_SOFT))
	var b := UiKit.button("Back to the title", func() -> void: main.show_title(), 300)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	page.add_child(b)
	b.grab_focus.call_deferred()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.PAPER)
	Art.harbour(self, Rect2(Vector2(size.x * 0.52, size.y * 0.6), Vector2(size.x * 0.44, size.y * 0.4)), Palette.PAPER_DEEP)
