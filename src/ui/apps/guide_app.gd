## The field guide: keyboard shortcuts, every qsh command, and the four rules of the trade
## (volatility, custody, scope, attribution) the cases are built around.
class_name GuideApp
extends Control

const SHORTCUTS := [
	["Ctrl+T", "Terminal"], ["Ctrl+M", "Mail and chat"], ["Ctrl+E", "Evidence board"], ["Ctrl+L", "Timeline"],
	["Ctrl+R", "Report"], ["Ctrl+K", "Cases"], ["Ctrl+D", "Mission editor"], ["F1", "This guide"],
	["Ctrl+Tab", "Next sheet"], ["Ctrl+W", "Close sheet"], ["Esc", "Pause, save, settings"],
	["Up / Down", "Command history"], ["Tab", "Complete a command or path"], ["1-4", "Pick a reply in Mail"],
]
const RULES := [
	["Order of volatility", "Live sessions and memory go first, then logs, then disks. Some files on a host vanish at a set case minute: read them early."],
	["Chain of custody", "Tagging copies a line into your case file with the file's SHA-256 and the time. 'hash FILE' shows the hash now; a changed hash means a changed file."],
	["Scope and consent", "Open only hosts in scope. 'consent' hosts open after their owner agrees in mail. 'out' hosts stay closed: no authorization, no access."],
	["Attribution", "An account is not a person. Shared accounts, lost badges and borrowed sessions put actions under other names. Name someone only when independent records agree; a wrong name fails the case."],
]

var main: Node = null
var text: RichTextLabel = null


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	text = UiKit.rich(false, 14)
	text.add_theme_stylebox_override("normal", ThemeFactory.box(Palette.PAPER, Palette.PAPER, 0, Vector4(18, 14, 18, 14)))
	add_child(UiKit.fill(text))
	refresh()


func refresh() -> void:
	if text == null:
		return
	var b := PackedStringArray()
	b.append("[b]THE INKWELL DESK - FIELD GUIDE[/b]\n")
	var cs: CaseState = main.session.case
	if cs != null and not cs.tutorial.is_empty():
		var step := cs.tutorial_step()
		b.append("[b]First case walkthrough[/b]  (%s)" % ("done" if step < 0 else "step %d of %d" % [step + 1, cs.tutorial.size()]))
		for i in cs.tutorial.size():
			var mark := "[x]" if step < 0 or i < step else ("[>]" if i == step else "[ ]")
			b.append("  %s %s" % [UiKit.esc(mark), UiKit.esc(str(cs.tutorial[i]["text"]))])
		b.append("")
	b.append("[b]Rules of the trade[/b]")
	for r in RULES:
		b.append("  [b]%s.[/b] %s" % [r[0], UiKit.esc(r[1])])
	b.append("")
	b.append("[b]Keys[/b]")
	for s in SHORTCUTS:
		b.append("  %-10s %s" % [s[0], s[1]])
	b.append("")
	b.append("[b]Commands[/b] (minutes each costs on the case clock in brackets)")
	for cmd_name in Shell.ORDER:
		var c: Array = Shell.COMMANDS[cmd_name]
		var usage := str(c[0])
		b.append("  %s%s %s [lb]%d[rb]" % [UiKit.esc(usage), " ".repeat(maxi(1, 46 - usage.length())), UiKit.esc(str(c[1])), int(c[2])])
	b.append("")
	b.append("Pipes work: cut -f 3 auth.log | sort | uniq -c. Write into your home with > or >> (evidence hosts are read-only).")
	text.text = ""
	text.append_text("\n".join(b))
