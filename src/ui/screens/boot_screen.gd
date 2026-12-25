## Power-on: the workstation prints its boot log line by line on paper. Any key or click skips.
class_name BootScreen
extends Control

signal done

const LINES := [
	"QUIRE/OS 4.2  e-paper forensic workstation",
	"(c) 2031 Quire Instruments, Port Varrow",
	"",
	"panel ............ 16 grey levels, ink-safe refresh",
	"memory ........... 4096 MB ok",
	"evidence vault ... sealed; hosts mount read-only",
	"network .......... case networks only; no outside line",
	"clock ............ case time, not wall time",
	"qsh .............. 31 commands",
	"",
	"user: analyst  /  The Inkwell Desk, Harbour Row 7",
]
const STEP := 0.16

var _shown := 0
var _t := 0.0
var _ready_to_go := false
var _blink := 0.0


func _ready() -> void:
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func _process(delta: float) -> void:
	_t += delta
	_blink += delta
	if _shown < LINES.size() and _t >= STEP:
		_t = 0.0
		_shown += 1
		queue_redraw()
	elif _shown >= LINES.size() and not _ready_to_go and _t > 0.5:
		_ready_to_go = true
	if _ready_to_go:
		queue_redraw()


## Shows every line at once (a key press during the boot log).
func finish_now() -> void:
	_shown = LINES.size()
	_ready_to_go = true
	queue_redraw()


func is_finished() -> bool:
	return _ready_to_go


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.PAPER)
	var ox := 160.0
	var oy := 170.0
	draw_rect(Rect2(ox, oy - 96, 64, 64), Palette.INK, false, 4.0)
	for i in 3:
		draw_rect(Rect2(ox + 14, oy - 82 + i * 14, 36 - i * 8, 6), Palette.INK)
	draw_string(Palette.mono_bold(), Vector2(ox + 84, oy - 52), "QUIRE", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Palette.INK)
	var font := Palette.mono()
	for i in _shown:
		var line: String = LINES[i]
		draw_string(Palette.mono_bold() if i == 0 else font, Vector2(ox, oy + 20 + i * 30), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK if i < 2 else Palette.INK_SOFT)
	# The panel self-test: sixteen grey levels, then a bar that fills as the log prints.
	if _shown >= 4:
		for g in 16:
			var r := Rect2(ox + 640 + g * 30, oy + 20 + 3 * 30 - 18, 24, 24)
			draw_rect(r, Color(Palette.INK, g / 15.0))
			draw_rect(r, Palette.INK, false, 1.0)
	var bar := Rect2(ox, oy + 20 + LINES.size() * 30 - 8, 600, 10)
	draw_rect(bar, Palette.INK, false, 2.0)
	Palette.draw_dither(self, Rect2(bar.position + Vector2(2, 2), Vector2((bar.size.x - 4) * float(_shown) / LINES.size(), bar.size.y - 4)), 1.0)
	if _ready_to_go and fmod(_blink, 1.0) < 0.65:
		draw_string(Palette.mono_bold(), Vector2(ox, oy + 50 + LINES.size() * 30), "press any key", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK)
	Palette.draw_dither(self, Rect2(0, size.y - 10, size.x, 10), 0.5)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		_advance()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		_advance()
		get_viewport().set_input_as_handled()


func _advance() -> void:
	if not _ready_to_go:
		finish_now()
	else:
		done.emit()
