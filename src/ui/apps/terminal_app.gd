## The qsh terminal sheet: scrollback in ink on paper, errors in red, a prompt line with history
## (Up/Down), completion (Tab) and paging (PageUp/PageDown). Typed lines go through Main.act, the
## same single path every other screen and the tests use.
class_name TerminalApp
extends Control

const MAX_PARAGRAPHS := 1600

var main: Node = null
var out: RichTextLabel = null
var prompt_label: Label = null
var input: LineEdit = null
var _hist := -1
var _draft := ""


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	var v := UiKit.vbox(0)
	add_child(UiKit.fill(v))
	out = UiKit.rich(false, 15)
	out.scroll_following = true
	out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	out.focus_mode = Control.FOCUS_NONE
	out.add_theme_stylebox_override("normal", ThemeFactory.box(Palette.PAPER, Palette.PAPER, 0, Vector4(14, 10, 12, 6)))
	out.add_theme_constant_override("line_separation", 3)
	v.add_child(out)
	v.add_child(UiKit.rule(1, Palette.INK))
	var row := UiKit.hbox(8)
	prompt_label = UiKit.label("", 15, Palette.INK, true)
	row.add_child(prompt_label)
	input = UiKit.line_edit("type a command, or help")
	input.add_theme_stylebox_override("normal", ThemeFactory.box(Palette.PAPER, Palette.PAPER, 0, Vector4(2, 6, 2, 6)))
	input.add_theme_stylebox_override("focus", ThemeFactory.box(Palette.PAPER, Palette.PAPER, 0, Vector4(2, 6, 2, 6)))
	input.add_theme_font_size_override("font_size", 15)
	input.context_menu_enabled = false
	input.max_length = Shell.MAX_LINE
	input.keep_editing_on_text_submit = true
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.text_submitted.connect(_on_submit)
	input.gui_input.connect(_on_input_key)
	row.add_child(input)
	v.add_child(UiKit.margin(row, 14, 4, 12, 6))
	main.acted.connect(_on_acted)
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.is_pressed():
			input.grab_focus())
	_banner()
	refresh()


func _banner() -> void:
	_print_line("QUIRE/OS 4.2  qsh  - evidence hosts open read-only", Shell.S_DIM)
	_print_line("help lists the commands; net shows the case network; Tab completes.", Shell.S_DIM)
	_print_line("", Shell.S_NORMAL)


func focus_input() -> void:
	if input != null:
		input.grab_focus()


func refresh() -> void:
	if prompt_label == null:
		return
	var cs: CaseState = main.session.case
	prompt_label.text = Shell.prompt(cs) if cs != null else "quire:~ $"
	input.editable = cs != null and not cs.filed
	input.placeholder_text = "type a command, or help" if cs != null else "no case open: take one from Cases (Ctrl+K)"


## Runs a line exactly as if typed and Enter pressed. Returns the action result.
func submit(line: String) -> Dictionary:
	_hist = -1
	if main.session.case == null:
		_print_line("quire:~ $ " + line, Shell.S_ECHO)
		_print_line("no case open: take a case from the Cases sheet (Ctrl+K)", Shell.S_DIM)
		return {}
	return main.act({"type": "cmd", "line": line})


func _on_submit(text: String) -> void:
	input.text = ""
	if text.strip_edges().is_empty():
		_print_line(prompt_label.text, Shell.S_ECHO)
		return
	main.sound.play("key")
	submit(text)
	input.grab_focus()


func _on_acted(action: Dictionary, result: Dictionary, prompt_before: String, notices: PackedStringArray) -> void:
	if action.get("type") == "cmd":
		if result.get("clear", false):
			out.clear()
		else:
			_print_line("%s %s" % [prompt_before, action.get("line", "")], Shell.S_ECHO)
			var lines: PackedStringArray = result.get("lines", PackedStringArray())
			var styles: PackedByteArray = result.get("styles", PackedByteArray())
			for i in lines.size():
				_print_line(lines[i], styles[i] if i < styles.size() else Shell.S_NORMAL)
	for n in notices:
		_print_line("-- " + n, Shell.S_MARK)
	refresh()


func _print_line(text: String, style: int) -> void:
	var t := UiKit.esc(text)
	match style:
		Shell.S_DIM:
			t = "[color=%s]%s[/color]" % [UiKit.color_hex(Palette.GREY), t]
		Shell.S_ERROR:
			t = "[color=%s]%s[/color]" % [UiKit.color_hex(Palette.RED), t]
		Shell.S_ECHO, Shell.S_HEAD:
			t = "[b]%s[/b]" % t
		Shell.S_MARK:
			t = "[u]%s[/u]" % t
	out.append_text(t + "\n")
	while out.get_paragraph_count() > MAX_PARAGRAPHS:
		out.remove_paragraph(0)


## Plain text of the scrollback (tests read it).
func scrollback_text() -> String:
	return out.get_parsed_text()


func _on_input_key(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed():
		return
	var k := event as InputEventKey
	var cs: CaseState = main.session.case
	match k.keycode:
		KEY_UP:
			if cs != null and cs.history.size() > 0:
				if _hist < 0:
					_draft = input.text
					_hist = cs.history.size()
				_hist = maxi(0, _hist - 1)
				input.text = cs.history[_hist]
				input.caret_column = input.text.length()
			input.accept_event()
		KEY_DOWN:
			if cs != null and _hist >= 0:
				_hist += 1
				if _hist >= cs.history.size():
					_hist = -1
					input.text = _draft
				else:
					input.text = cs.history[_hist]
				input.caret_column = input.text.length()
			input.accept_event()
		KEY_TAB:
			if cs != null:
				var c := Shell.complete(cs, input.text)
				input.text = c["line"]
				input.caret_column = input.text.length()
				var opts: PackedStringArray = c["options"]
				if opts.size() > 1:
					_print_line("  ".join(opts.slice(0, 40)), Shell.S_DIM)
			input.accept_event()
		KEY_PAGEUP, KEY_PAGEDOWN:
			var sb := out.get_v_scroll_bar()
			sb.value += (-1 if k.keycode == KEY_PAGEUP else 1) * out.size.y * 0.8
			input.accept_event()
