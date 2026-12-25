## Small constructors for the screens, so every screen sets fonts, sizes and colours the same way.
class_name UiKit
extends RefCounted


static func label(text: String, size: int = Palette.SIZE_UI, color: Color = Palette.INK, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", Palette.mono_bold())
	return l


static func prose(text: String, size: int = Palette.SIZE_PROSE, weight: int = 400, color: Color = Palette.INK) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", Palette.serif(weight))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func caps(text: String, size: int = Palette.SIZE_SMALL, color: Color = Palette.GREY) -> Label:
	var l := label(text.to_upper(), size, color, true)
	return l


static func button(text: String, on_press: Callable = Callable(), min_width: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	if min_width > 0:
		b.custom_minimum_size.x = min_width
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func margin(child: Control, l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	m.add_child(child)
	return m


static func rule(height: int = 2, color: Color = Palette.INK) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func spacer(h: int = 0, w: int = 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func expand(c: Control, horizontal: bool = true, vertical: bool = false) -> Control:
	if horizontal:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if vertical:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func panel(child: Control, bg: Color = Palette.PAPER, border: int = 2, pad: int = 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", ThemeFactory.box(bg, Palette.INK, border, Vector4(pad, pad, pad, pad)))
	p.add_child(child)
	return p


static func line_edit(placeholder: String = "", text: String = "") -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.text = text
	e.caret_blink = true
	return e


static func rich(prose_font: bool = false, size: int = Palette.SIZE_UI) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.selection_enabled = true
	r.fit_content = false
	r.scroll_active = true
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_font_size_override("mono_font_size", size)
	if prose_font:
		r.add_theme_font_override("normal_font", Palette.serif(400))
		r.add_theme_font_override("bold_font", Palette.serif(650))
	return r


## Escapes text for BBCode output (player-visible data never becomes markup).
static func esc(s: String) -> String:
	return s.replace("[", "[lb]")


static func color_hex(c: Color) -> String:
	return "#" + c.to_html(false)


static func fill(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0
	return c
