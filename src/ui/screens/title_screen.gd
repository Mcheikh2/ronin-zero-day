## The title: the name in heavy mono type, the main menu, and Port Varrow's harbour drawn in ink
## (Art.harbour: cranes, warehouses, the tide gate, the water) from a fixed seed.
class_name TitleScreen
extends Control

var main: Node = null
var seed_edit: LineEdit = null
var tutorial_box: CheckBox = null
var continue_btn: Button = null
var menu: VBoxContainer = null
var info: Label = null
var message: Label = null


func _init(p_main: Node) -> void:
	main = p_main


func _ready() -> void:
	UiKit.fill(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var col := UiKit.vbox(10)
	col.position = Vector2(150, 330)
	col.custom_minimum_size = Vector2(420, 0)
	add_child(col)
	menu = col
	continue_btn = UiKit.button("Continue", func() -> void: main.continue_game(), 420)
	col.add_child(continue_btn)
	var new_row := UiKit.hbox(8)
	var nb := UiKit.button("New career", func() -> void: main.new_career(_seed(), tutorial_box.button_pressed), 250)
	new_row.add_child(nb)
	seed_edit = UiKit.line_edit("seed", str(main.suggest_seed()))
	seed_edit.custom_minimum_size.x = 162
	seed_edit.tooltip_text = "The career seed: the same seed gives the same cases."
	new_row.add_child(seed_edit)
	col.add_child(new_row)
	tutorial_box = CheckBox.new()
	tutorial_box.text = "First-case notes from Ines (tutorial)"
	tutorial_box.button_pressed = true
	col.add_child(tutorial_box)
	col.add_child(UiKit.button("Load a saved game", func() -> void: main.open_slots(false), 420))
	col.add_child(UiKit.button("Mission editor", func() -> void: main.open_editor_only(), 420))
	col.add_child(UiKit.button("Settings", func() -> void: main.open_settings(), 420))
	col.add_child(UiKit.button("Quit", func() -> void: main.quit_game(), 420))
	message = UiKit.label("", 14, Palette.RED, true)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 420
	col.add_child(message)
	info = UiKit.label("", 13, Palette.GREY)
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.offset_left = 150
	info.offset_top = -64
	info.offset_bottom = -40
	add_child(info)
	if not main.load_problems.is_empty():
		show_message("Some files were refused at start: " + "; ".join(main.load_problems.slice(0, 3)))
	refresh()


func show_message(text: String) -> void:
	message.text = text


func refresh() -> void:
	if continue_btn == null:
		return
	continue_btn.disabled = not main.has_continue()
	info.text = "Keyboard: arrows and Enter in menus, Esc to pause.  v%s  ·  Godot %s" % [ProjectSettings.get_setting("application/config/version", "0"), Engine.get_version_info()["string"]]
	(continue_btn if not continue_btn.disabled else menu.get_child(1).get_child(0) as Control).grab_focus.call_deferred()


func _seed() -> int:
	var t := seed_edit.text.strip_edges()
	if t.is_valid_int():
		return clampi(t.to_int(), 0, 2147483647)
	return absi(t.hash()) % 2147483647


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.PAPER)
	var bold := Palette.mono_bold()
	draw_string(bold, Vector2(146, 180), "RONIN:", HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Palette.INK)
	draw_string(bold, Vector2(140, 268), "ZERO DAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 96, Palette.INK)
	draw_rect(Rect2(150, 292, 420, 4), Palette.INK)
	draw_string(Palette.serif(400), Vector2(150, 318), "A digital forensics case file. Port Varrow, March 2031.", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK_SOFT)
	Art.harbour(self, Rect2(Vector2(maxf(size.x * 0.44, 640.0), 90), Vector2(size.x * 0.52, size.y - 180)))

