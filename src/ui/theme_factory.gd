## Builds the game's Theme in code: square ink borders on paper, inverted (ink) states for pressed and
## selected items, focus shown as a second ink ring so keyboard users always see where they are.
class_name ThemeFactory
extends RefCounted


static func box(bg: Color, border: Color = Palette.INK, width: int = 2, margin: Vector4 = Vector4(10, 6, 10, 6), draw_bg: bool = true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.draw_center = draw_bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(0)
	s.content_margin_left = margin.x
	s.content_margin_top = margin.y
	s.content_margin_right = margin.z
	s.content_margin_bottom = margin.w
	s.anti_aliasing = false
	return s


static func line_box(bg: Color, bottom: int = 2, margin: Vector4 = Vector4(6, 5, 6, 5)) -> StyleBoxFlat:
	var s := box(bg, Palette.INK, 0, margin)
	s.border_width_bottom = bottom
	return s


static func focus_ring() -> StyleBoxFlat:
	var s := box(Color(0, 0, 0, 0), Palette.INK, 2, Vector4.ZERO, false)
	s.set_expand_margin_all(4)
	return s


static func _icon(size: int, painter: Callable) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	painter.call(img, size)
	return ImageTexture.create_from_image(img)


static func _square(img: Image, size: int, filled: bool) -> void:
	for y in size:
		for x in size:
			var edge := x < 2 or y < 2 or x >= size - 2 or y >= size - 2
			if edge:
				img.set_pixel(x, y, Palette.INK)
			elif filled and x >= 4 and y >= 4 and x < size - 4 and y < size - 4:
				img.set_pixel(x, y, Palette.INK)


static func _dot(img: Image, size: int, filled: bool) -> void:
	var c := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			if d <= c and d >= c - 1.8:
				img.set_pixel(x, y, Palette.INK)
			elif filled and d <= c - 3.5:
				img.set_pixel(x, y, Palette.INK)


static func _grabber(img: Image, size: int) -> void:
	for y in size:
		for x in range(size / 2 - 4, size / 2 + 4):
			img.set_pixel(x, y, Palette.INK)


static func _arrow(img: Image, size: int) -> void:
	for row in 5:
		for x in range(row, 9 - row):
			img.set_pixel(x + (size - 9) / 2, row + (size - 5) / 2, Palette.INK)


static func build() -> Theme:
	var th := Theme.new()
	th.default_font = Palette.mono()
	th.default_font_size = Palette.SIZE_UI

	for t in ["Label", "Button", "LineEdit", "TextEdit", "ItemList", "OptionButton", "CheckBox", "CheckButton", "TabBar", "TabContainer", "PopupMenu", "TooltipLabel", "RichTextLabel", "LinkButton", "SpinBox"]:
		th.set_color("font_color", t, Palette.INK)
	th.set_color("font_color", "Label", Palette.INK)
	th.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))

	# Buttons: paper with an ink frame; hover shades; pressed inverts.
	for t in ["Button", "OptionButton", "CheckBox", "CheckButton", "MenuButton"]:
		th.set_stylebox("normal", t, box(Palette.PAPER))
		th.set_stylebox("hover", t, box(Palette.PAPER_SHADE))
		th.set_stylebox("pressed", t, box(Palette.INK))
		th.set_stylebox("hover_pressed", t, box(Palette.INK_SOFT))
		th.set_stylebox("disabled", t, box(Palette.PAPER, Palette.GREY))
		th.set_stylebox("focus", t, focus_ring())
		th.set_color("font_color", t, Palette.INK)
		th.set_color("font_hover_color", t, Palette.INK)
		th.set_color("font_focus_color", t, Palette.INK)
		th.set_color("font_pressed_color", t, Palette.PAPER)
		th.set_color("font_hover_pressed_color", t, Palette.PAPER)
		th.set_color("font_disabled_color", t, Palette.GREY)
	for t in ["CheckBox", "CheckButton"]:
		th.set_stylebox("normal", t, box(Palette.PAPER, Palette.PAPER, 0, Vector4(4, 4, 4, 4)))
		th.set_stylebox("hover", t, box(Palette.PAPER_SHADE, Palette.PAPER, 0, Vector4(4, 4, 4, 4)))
		th.set_stylebox("pressed", t, box(Palette.PAPER, Palette.PAPER, 0, Vector4(4, 4, 4, 4)))
		th.set_stylebox("hover_pressed", t, box(Palette.PAPER_SHADE, Palette.PAPER, 0, Vector4(4, 4, 4, 4)))
		th.set_color("font_pressed_color", t, Palette.INK)
		th.set_color("font_hover_pressed_color", t, Palette.INK)
	var unchecked := _icon(16, func(img: Image, s: int) -> void: _square(img, s, false))
	var checked := _icon(16, func(img: Image, s: int) -> void: _square(img, s, true))
	var radio_off := _icon(16, func(img: Image, s: int) -> void: _dot(img, s, false))
	var radio_on := _icon(16, func(img: Image, s: int) -> void: _dot(img, s, true))
	for t in ["CheckBox", "CheckButton"]:
		th.set_icon("unchecked", t, unchecked)
		th.set_icon("checked", t, checked)
		th.set_icon("radio_unchecked", t, radio_off)
		th.set_icon("radio_checked", t, radio_on)
		th.set_icon("unchecked_disabled", t, unchecked)
		th.set_icon("checked_disabled", t, checked)
		th.set_icon("checked_mirrored", t, checked)
		th.set_icon("unchecked_mirrored", t, unchecked)
		th.set_icon("checked_disabled_mirrored", t, checked)
		th.set_icon("unchecked_disabled_mirrored", t, unchecked)
	th.set_icon("arrow", "OptionButton", _icon(12, func(img: Image, sz: int) -> void: _arrow(img, sz)))

	# Text fields: a ruled line, a full frame when focused.
	for t in ["LineEdit", "TextEdit"]:
		th.set_stylebox("normal", t, line_box(Palette.PAPER))
		th.set_stylebox("focus", t, box(Color(0, 0, 0, 0), Palette.INK, 2, Vector4.ZERO, false))
		th.set_stylebox("read_only", t, line_box(Palette.PAPER_SHADE, 1))
		th.set_color("font_color", t, Palette.INK)
		th.set_color("font_placeholder_color", t, Palette.GREY)
		th.set_color("caret_color", t, Palette.INK)
		th.set_color("selection_color", t, Color(Palette.INK, 0.22))
		th.set_color("font_selected_color", t, Palette.INK)
		th.set_color("font_readonly_color", t, Palette.INK_SOFT)
	th.set_stylebox("normal", "TextEdit", box(Palette.PAPER, Palette.INK, 1, Vector4(8, 6, 8, 6)))
	th.set_color("background_color", "TextEdit", Palette.PAPER)
	th.set_color("current_line_color", "TextEdit", Color(Palette.INK, 0.05))

	# Lists and popups: selection inverts.
	th.set_stylebox("panel", "ItemList", box(Palette.PAPER, Palette.INK, 1, Vector4(4, 4, 4, 4)))
	th.set_stylebox("focus", "ItemList", focus_ring())
	th.set_stylebox("selected", "ItemList", box(Palette.INK, Palette.INK, 0, Vector4(4, 2, 4, 2)))
	th.set_stylebox("selected_focus", "ItemList", box(Palette.INK, Palette.INK, 0, Vector4(4, 2, 4, 2)))
	th.set_stylebox("hovered", "ItemList", box(Palette.PAPER_SHADE, Palette.INK, 0, Vector4(4, 2, 4, 2)))
	th.set_stylebox("cursor", "ItemList", box(Color(0, 0, 0, 0), Palette.INK, 1, Vector4.ZERO, false))
	th.set_stylebox("cursor_unfocused", "ItemList", box(Color(0, 0, 0, 0), Palette.GREY, 1, Vector4.ZERO, false))
	th.set_color("font_selected_color", "ItemList", Palette.PAPER)
	th.set_color("font_hovered_color", "ItemList", Palette.INK)
	th.set_color("guide_color", "ItemList", Color(0, 0, 0, 0))
	th.set_constant("v_separation", "ItemList", 6)
	th.set_stylebox("panel", "PopupMenu", box(Palette.PAPER, Palette.INK, 2, Vector4(4, 4, 4, 4)))
	th.set_stylebox("hover", "PopupMenu", box(Palette.INK, Palette.INK, 0, Vector4(4, 2, 4, 2)))
	th.set_color("font_hover_color", "PopupMenu", Palette.PAPER)
	th.set_color("font_color", "PopupMenu", Palette.INK)
	th.set_stylebox("panel", "TooltipPanel", box(Palette.PAPER, Palette.INK, 1, Vector4(8, 4, 8, 4)))
	th.set_color("font_color", "TooltipLabel", Palette.INK)

	# Panels and tabs.
	th.set_stylebox("panel", "PanelContainer", box(Palette.PAPER, Palette.INK, 2, Vector4(12, 10, 12, 10)))
	th.set_stylebox("panel", "Panel", box(Palette.PAPER, Palette.INK, 2))
	th.set_stylebox("panel", "TabContainer", box(Palette.PAPER, Palette.INK, 2, Vector4(10, 10, 10, 10)))
	th.set_stylebox("tab_selected", "TabContainer", box(Palette.INK, Palette.INK, 2, Vector4(12, 4, 12, 4)))
	th.set_stylebox("tab_unselected", "TabContainer", box(Palette.PAPER, Palette.INK, 2, Vector4(12, 4, 12, 4)))
	th.set_stylebox("tab_hovered", "TabContainer", box(Palette.PAPER_SHADE, Palette.INK, 2, Vector4(12, 4, 12, 4)))
	th.set_stylebox("tab_focus", "TabContainer", focus_ring())
	th.set_color("font_selected_color", "TabContainer", Palette.PAPER)
	th.set_color("font_unselected_color", "TabContainer", Palette.INK)
	th.set_color("font_hovered_color", "TabContainer", Palette.INK)
	th.set_stylebox("tab_selected", "TabBar", box(Palette.INK, Palette.INK, 2, Vector4(12, 4, 12, 4)))
	th.set_stylebox("tab_unselected", "TabBar", box(Palette.PAPER, Palette.INK, 2, Vector4(12, 4, 12, 4)))
	th.set_stylebox("tab_hovered", "TabBar", box(Palette.PAPER_SHADE, Palette.INK, 2, Vector4(12, 4, 12, 4)))
	th.set_color("font_selected_color", "TabBar", Palette.PAPER)
	th.set_color("font_unselected_color", "TabBar", Palette.INK)

	# Scroll bars: thin ink thumb on a shaded track.
	for t in ["VScrollBar", "HScrollBar"]:
		th.set_stylebox("scroll", t, box(Palette.PAPER_SHADE, Palette.PAPER_SHADE, 0, Vector4(5, 5, 5, 5)))
		th.set_stylebox("scroll_focus", t, box(Palette.PAPER_SHADE, Palette.PAPER_SHADE, 0, Vector4(5, 5, 5, 5)))
		th.set_stylebox("grabber", t, box(Palette.INK_SOFT, Palette.INK_SOFT, 0, Vector4(5, 5, 5, 5)))
		th.set_stylebox("grabber_highlight", t, box(Palette.INK, Palette.INK, 0, Vector4(5, 5, 5, 5)))
		th.set_stylebox("grabber_pressed", t, box(Palette.INK, Palette.INK, 0, Vector4(5, 5, 5, 5)))

	# Sliders and progress bars.
	var track := box(Palette.INK, Palette.INK, 0, Vector4(0, 2, 0, 2))
	th.set_stylebox("slider", "HSlider", track)
	th.set_stylebox("grabber_area", "HSlider", track)
	th.set_stylebox("grabber_area_highlight", "HSlider", track)
	var grab := _icon(18, func(img: Image, sz: int) -> void: _grabber(img, sz))
	th.set_icon("grabber", "HSlider", grab)
	th.set_icon("grabber_highlight", "HSlider", grab)
	th.set_stylebox("focus", "HSlider", focus_ring())
	th.set_stylebox("background", "ProgressBar", box(Palette.PAPER, Palette.INK, 2, Vector4(0, 0, 0, 0)))
	th.set_stylebox("fill", "ProgressBar", box(Palette.INK, Palette.INK, 0, Vector4(0, 0, 0, 0)))
	th.set_color("font_color", "ProgressBar", Palette.PAPER)

	# Rich text: Space Mono, with Literata for prose blocks set per node.
	th.set_color("default_color", "RichTextLabel", Palette.INK)
	th.set_font("normal_font", "RichTextLabel", Palette.mono())
	th.set_font("bold_font", "RichTextLabel", Palette.mono_bold())
	th.set_font("mono_font", "RichTextLabel", Palette.mono())
	th.set_color("selection_color", "RichTextLabel", Color(Palette.INK, 0.22))
	th.set_stylebox("focus", "RichTextLabel", box(Color(0, 0, 0, 0), Palette.INK, 0, Vector4.ZERO, false))
	th.set_constant("separation", "HBoxContainer", 8)
	th.set_constant("separation", "VBoxContainer", 8)
	return th
