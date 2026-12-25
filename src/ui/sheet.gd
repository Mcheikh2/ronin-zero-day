## A window of the QUIRE desktop: a sheet of paper with an ink frame, a title strip (solid ink when it
## has focus), a dithered drop shadow and a resize corner. Drag it by its title strip.
class_name Sheet
extends Control

signal close_requested(sheet: Sheet)
signal focused(sheet: Sheet)
signal moved(sheet: Sheet, old_rect: Rect2)

const TITLE_H := 30
const SHADOW := 7
const GRIP := 16
const MIN_SIZE := Vector2(360, 220)

var app_id: String = ""
var title: String = ""
var shortcut: String = ""
var content: Control = null
var active: bool = false

var _drag := false
var _resize := false
var _grab := Vector2.ZERO
var _start_rect := Rect2()
var _close: Button = null
var _grip: Control = null   ## transparent, above the content, so the corner can be grabbed


func setup(p_app_id: String, p_title: String, p_content: Control, rect: Rect2, p_shortcut: String = "") -> Sheet:
	app_id = p_app_id
	title = p_title
	shortcut = p_shortcut
	content = p_content
	position = rect.position
	size = rect.size
	return self


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	focus_mode = Control.FOCUS_NONE
	_close = Button.new()
	_close.text = "x"
	_close.tooltip_text = "Close (Ctrl+W)"
	_close.focus_mode = Control.FOCUS_NONE
	_close.add_theme_font_override("font", Palette.mono_bold())
	_close.add_theme_font_size_override("font_size", 14)
	_close.add_theme_stylebox_override("normal", ThemeFactory.box(Palette.PAPER, Palette.INK, 2, Vector4(6, 0, 6, 0)))
	_close.add_theme_stylebox_override("hover", ThemeFactory.box(Palette.PAPER_SHADE, Palette.INK, 2, Vector4(6, 0, 6, 0)))
	_close.add_theme_stylebox_override("pressed", ThemeFactory.box(Palette.INK, Palette.INK, 2, Vector4(6, 0, 6, 0)))
	_close.pressed.connect(func() -> void: close_requested.emit(self))
	add_child(_close)
	if content != null:
		add_child(content)
	# The content fills the sheet up to its frame, so without this control a press on the drawn resize
	# corner would reach the content and never the sheet. Added last, it sits above the content.
	_grip = Control.new()
	_grip.mouse_filter = Control.MOUSE_FILTER_STOP
	_grip.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	_grip.focus_mode = Control.FOCUS_NONE
	_grip.gui_input.connect(_on_grip_input)
	add_child(_grip)
	_layout()
	resized.connect(_layout)


func _layout() -> void:
	if _close != null:
		_close.position = Vector2(size.x - 34, 5)
		_close.size = Vector2(26, TITLE_H - 10)
	if content != null:
		content.position = Vector2(2, TITLE_H)
		content.size = Vector2(size.x - 4, size.y - TITLE_H - 2)
	if _grip != null:
		_grip.position = size - Vector2(GRIP, GRIP)
		_grip.size = Vector2(GRIP, GRIP)
	queue_redraw()


## Mouse events on the corner grip, handled as if they happened on the sheet itself.
func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var e := event.duplicate() as InputEventMouse
		e.position += _grip.position
		_gui_input(e)


func set_active(on: bool) -> void:
	if active != on:
		active = on
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	Palette.draw_dither(self, Rect2(Vector2(SHADOW, size.y), Vector2(size.x, SHADOW)), 0.55 if active else 0.35)
	Palette.draw_dither(self, Rect2(Vector2(size.x, SHADOW), Vector2(SHADOW, size.y - SHADOW)), 0.55 if active else 0.35)
	draw_rect(r, Palette.PAPER)
	var bar := Rect2(Vector2.ZERO, Vector2(size.x, TITLE_H))
	var font := Palette.mono_bold()
	if active:
		draw_rect(bar, Palette.INK)
		draw_string(font, Vector2(12, 20), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 160, 14, Palette.PAPER)
		if shortcut != "":
			draw_string(Palette.mono(), Vector2(size.x - 44 - 8 * (shortcut.length() + 1), 20), shortcut, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.PAPER_DEEP)
	else:
		for y in range(7, TITLE_H - 6, 4):
			draw_line(Vector2(8, y), Vector2(size.x - 44, y), Palette.FAINT, 1.0)
		var tw := font.get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_rect(Rect2(Vector2(8, 6), Vector2(tw + 10, TITLE_H - 12)), Palette.PAPER)
		draw_string(font, Vector2(12, 20), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 160, 14, Palette.INK)
		draw_line(Vector2(0, TITLE_H - 1), Vector2(size.x, TITLE_H - 1), Palette.INK, 2.0)
	draw_rect(r, Palette.INK, false, 2.0)
	for i in 3:
		var o := 4 + i * 4
		draw_line(Vector2(size.x - o, size.y - 3), Vector2(size.x - 3, size.y - o), Palette.INK_SOFT, 1.0)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			focused.emit(self)
			_start_rect = Rect2(position, size)
			if mb.position.y < TITLE_H and mb.position.x < size.x - 40:
				_drag = true
				_grab = mb.position
				accept_event()
			elif mb.position.x > size.x - GRIP and mb.position.y > size.y - GRIP:
				_resize = true
				_grab = mb.position - size
				accept_event()
		else:
			if _drag or _resize:
				moved.emit(self, _start_rect)
			_drag = false
			_resize = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag:
			var parent_size := (get_parent() as Control).size if get_parent() is Control else get_viewport_rect().size
			var p := position + mm.position - _grab
			p.x = clampf(p.x, -size.x + 120, parent_size.x - 120)
			p.y = clampf(p.y, 0, parent_size.y - TITLE_H)
			position = p
			accept_event()
		elif _resize:
			size = Vector2(maxf(MIN_SIZE.x, mm.position.x - _grab.x), maxf(MIN_SIZE.y, mm.position.y - _grab.y))
			accept_event()
		elif mm.position.x > size.x - GRIP and mm.position.y > size.y - GRIP:
			mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
		else:
			mouse_default_cursor_shape = Control.CURSOR_ARROW
