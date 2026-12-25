## Overlays drawn over the desk or the title: the pause menu, the settings sheet and the save slots.
## They dim what is behind them with an ink dither, like a sheet laid on top of the page.
class_name Overlays
extends RefCounted


## Base for an overlay: full-screen dither, a centred paper sheet, Esc closes it.
class Overlay extends Control:
	var main: Node = null
	var sheet: VBoxContainer = null
	var width := 520

	func _init(p_main: Node, p_width: int = 520) -> void:
		main = p_main
		width = p_width

	func _ready() -> void:
		UiKit.fill(self)
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		var center := CenterContainer.new()
		add_child(UiKit.fill(center))
		sheet = UiKit.vbox(10)
		sheet.custom_minimum_size.x = width
		var p := UiKit.panel(sheet, Palette.PAPER, 3, 24)
		center.add_child(p)
		build()

	func build() -> void:
		pass

	## Only the top overlay dims what is under it, so stacked sheets do not darken twice.
	func _draw() -> void:
		if main.top_overlay() == self:
			Palette.draw_dither(self, Rect2(Vector2.ZERO, size), 0.36)

	## Esc is handled by Main, which closes the top overlay.
	func close() -> void:
		main.close_overlay(self)


class PauseMenu extends Overlay:
	func build() -> void:
		sheet.add_child(UiKit.label("PAUSED", 28, Palette.INK, true))
		sheet.add_child(UiKit.rule(2))
		var resume := UiKit.button("Resume  (Esc)", close)
		sheet.add_child(resume)
		sheet.add_child(UiKit.button("Save game", func() -> void: main.open_slots(true)))
		sheet.add_child(UiKit.button("Load game", func() -> void: main.open_slots(false)))
		sheet.add_child(UiKit.button("Settings", func() -> void: main.open_settings()))
		sheet.add_child(UiKit.button("Field guide (F1)", func() -> void:
			close()
			main.desktop.open_app("guide")))
		sheet.add_child(UiKit.button("Save and quit to title", func() -> void: main.quit_to_title()))
		sheet.add_child(UiKit.button("Save and quit the game", func() -> void: main.quit_game()))
		sheet.add_child(UiKit.label("The case clock only moves when you act, so pausing costs nothing.", 13, Palette.GREY))
		resume.grab_focus.call_deferred()


class SettingsPanel extends Overlay:
	var sliders: Dictionary = {}

	func build() -> void:
		sheet.add_child(UiKit.label("SETTINGS", 28, Palette.INK, true))
		sheet.add_child(UiKit.rule(2))
		var first: Control = null
		for k in [["audio/master", "Master volume"], ["audio/music", "Music"], ["audio/sfx", "Sound effects"]]:
			var row := UiKit.hbox(12)
			var l := UiKit.label(k[1], 15)
			l.custom_minimum_size.x = 170
			row.add_child(l)
			var s := HSlider.new()
			s.min_value = 0.0
			s.max_value = 1.0
			s.step = 0.05
			s.value = float(main.settings[k[0]])
			s.custom_minimum_size = Vector2(240, 24)
			s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var key: String = k[0]
			var pct := UiKit.label("%d%%" % int(round(s.value * 100)), 14)
			pct.custom_minimum_size.x = 50
			s.value_changed.connect(func(v: float) -> void:
				pct.text = "%d%%" % int(round(v * 100))
				main.set_setting(key, v))
			row.add_child(s)
			row.add_child(pct)
			sheet.add_child(row)
			sliders[key] = s
			if first == null:
				first = s
		sheet.add_child(_choice("Window", "video/window_mode", SettingsStore.WINDOW_MODES))
		sheet.add_child(_choice("Resolution", "video/resolution", SettingsStore.RESOLUTIONS))
		var scales := PackedStringArray()
		for v in SettingsStore.UI_SCALES:
			scales.append("%d%%" % int(round(v * 100)))
		var row2 := UiKit.hbox(12)
		var l2 := UiKit.label("Interface size", 15)
		l2.custom_minimum_size.x = 170
		row2.add_child(l2)
		var ob := OptionButton.new()
		for i in scales.size():
			ob.add_item(scales[i])
			if absf(SettingsStore.UI_SCALES[i] - float(main.settings["video/ui_scale"])) < 0.001:
				ob.select(i)
		ob.item_selected.connect(func(i: int) -> void: main.set_setting("video/ui_scale", float(SettingsStore.UI_SCALES[i])))
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(ob)
		sheet.add_child(row2)
		sheet.add_child(_toggle("E-ink refresh flash when sheets open", "game/refresh_flash"))
		sheet.add_child(_toggle("Ines's tutorial notes", "game/tutorial_hints"))
		sheet.add_child(UiKit.label("Saved as you change them (settings.cfg in the game's user folder).", 12, Palette.GREY))
		sheet.add_child(UiKit.button("Done  (Esc)", close))
		if first != null:
			first.grab_focus.call_deferred()

	func _choice(label: String, key: String, items: PackedStringArray) -> Control:
		var row := UiKit.hbox(12)
		var l := UiKit.label(label, 15)
		l.custom_minimum_size.x = 170
		row.add_child(l)
		var ob := OptionButton.new()
		for i in items.size():
			ob.add_item(items[i])
			if items[i] == str(main.settings[key]):
				ob.select(i)
		ob.item_selected.connect(func(i: int) -> void: main.set_setting(key, items[i]))
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ob)
		return row

	func _toggle(label: String, key: String) -> Control:
		var cb := CheckBox.new()
		cb.text = label
		cb.button_pressed = bool(main.settings[key])
		cb.toggled.connect(func(on: bool) -> void: main.set_setting(key, on))
		return cb


class SlotsPanel extends Overlay:
	var saving := false
	var status: Label = null

	func build() -> void:
		sheet.add_child(UiKit.label("SAVE GAME" if saving else "LOAD GAME", 28, Palette.INK, true))
		sheet.add_child(UiKit.rule(2))
		var first: Control = null
		for slot in SaveStore.SLOTS:
			if saving and slot == "autosave":
				continue
			var row := UiKit.hbox(10)
			var info: Dictionary = main.slot_summary(slot)
			var name_l := UiKit.label(slot, 15, Palette.INK, true)
			name_l.custom_minimum_size.x = 96
			row.add_child(name_l)
			var desc := UiKit.label(info.get("text", "empty"), 13, Palette.INK if info.get("ok", false) else Palette.GREY)
			desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(desc)
			var s: String = slot
			if saving:
				var b := UiKit.button("Save here", func() -> void: _done(main.save_to_slot(s)))
				row.add_child(b)
				if first == null:
					first = b
			else:
				var b2 := UiKit.button("Load", func() -> void: _done(main.load_from_slot(s, false)))
				b2.disabled = not info.get("ok", false)
				row.add_child(b2)
				if info.get("backup", false):
					row.add_child(UiKit.button("Backup", func() -> void: _done(main.load_from_slot(s, true))))
				if first == null and not b2.disabled:
					first = b2
			sheet.add_child(row)
		status = UiKit.label("", 13, Palette.RED)
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sheet.add_child(status)
		var back := UiKit.button("Back  (Esc)", close)
		sheet.add_child(back)
		(first if first != null else back).grab_focus.call_deferred()

	func _done(err: String) -> void:
		if err == "":
			close()
		else:
			status.text = err
