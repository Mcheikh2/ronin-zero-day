## The title: the name in heavy mono type, the main menu, and a harbour drawn in ink (Port Varrow at
## low tide: cranes, the tide gate, the water) generated from a fixed seed.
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
	message.custom_minimum_size.x = 620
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
	_draw_harbour(Rect2(Vector2(size.x * 0.46, 90), Vector2(size.x * 0.5, size.y - 180)))


func _draw_harbour(r: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1031
	var water := r.position.y + r.size.y * 0.66
	# Moon: a dithered disc.
	var moon := Vector2(r.position.x + r.size.x * 0.72, r.position.y + r.size.y * 0.18)
	for y in range(-46, 47, 2):
		for x in range(-46, 47, 2):
			if Vector2(x, y).length() < 46 and ((x + y) / 2) % 2 == 0:
				draw_rect(Rect2(moon + Vector2(x, y), Vector2(2, 2)), Palette.INK)
	draw_arc(moon, 47, 0, TAU, 64, Palette.INK, 2.0)
	# Skyline of warehouses.
	var x0 := r.position.x
	var x := x0
	while x < r.position.x + r.size.x:
		var w := rng.randi_range(40, 90)
		var h := rng.randi_range(30, 110)
		draw_rect(Rect2(x, water - h, w, h), Palette.INK)
		for wy in range(int(water - h) + 10, int(water) - 8, 14):
			for wx in range(int(x) + 8, int(x + w) - 8, 12):
				if rng.randf() < 0.18:
					draw_rect(Rect2(wx, wy, 4, 6), Palette.PAPER)
		x += w + rng.randi_range(0, 10)
	# Two cranes.
	for c in 2:
		var base := Vector2(r.position.x + r.size.x * (0.22 + 0.4 * c), water - 100)
		draw_line(base, base + Vector2(0, -190), Palette.INK, 6.0)
		draw_line(base + Vector2(-50, -170), base + Vector2(170, -170), Palette.INK, 5.0)
		draw_line(base + Vector2(0, -190), base + Vector2(-50, -170), Palette.INK, 2.0)
		draw_line(base + Vector2(0, -190), base + Vector2(170, -170), Palette.INK, 2.0)
		draw_line(base + Vector2(120, -170), base + Vector2(120, -110), Palette.INK, 1.5)
		draw_rect(Rect2(base + Vector2(110, -112), Vector2(20, 12)), Palette.INK)
	# The tide gate: two piers and a lowered gate.
	var gx := r.position.x + r.size.x * 0.08
	draw_rect(Rect2(gx, water - 60, 18, 90), Palette.INK)
	draw_rect(Rect2(gx + 120, water - 60, 18, 90), Palette.INK)
	draw_rect(Rect2(gx + 18, water - 18, 102, 10), Palette.INK)
	draw_line(Vector2(gx, water - 60), Vector2(gx + 138, water - 60), Palette.INK, 3.0)
	# Water: broken ink lines.
	for i in 18:
		var y := water + 12 + i * 11
		var xx := r.position.x + rng.randf_range(0, 30)
		while xx < r.position.x + r.size.x:
			var seg := rng.randf_range(20, 90)
			draw_line(Vector2(xx, y), Vector2(minf(xx + seg, r.position.x + r.size.x), y), Color(Palette.INK, 0.85 - i * 0.04), 2.0)
			xx += seg + rng.randf_range(12, 40)
	Palette.draw_dither(self, Rect2(r.position.x, water, r.size.x, 6), 0.9)
