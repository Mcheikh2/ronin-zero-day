## Drawings made from code for the title and the ending: Port Varrow's harbour at low tide, in ink on
## paper. Everything comes from a fixed seed, so the picture is the same on every run.
class_name Art
extends RefCounted


## Draws the harbour into rect r on a CanvasItem: a dithered moon, two cranes, warehouses with a few
## lit windows, the tide gate on the left and broken lines of water.
static func harbour(ci: CanvasItem, r: Rect2, ink: Color = Palette.INK) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1031
	var water := r.position.y + r.size.y * 0.66
	var right := r.position.x + r.size.x
	var k := clampf(r.size.y / 720.0, 0.45, 1.0)   # the cranes and the moon scale with the picture
	# The moon: a dithered disc with an ink rim.
	var rad := int(46 * k)
	var moon := Vector2(r.position.x + r.size.x * 0.74, r.position.y + rad + 8)
	for y in range(-rad, rad + 1, 2):
		for x in range(-rad, rad + 1, 2):
			if Vector2(x, y).length() < rad - 1 and ((x + y) / 2) % 2 == 0:
				ci.draw_rect(Rect2(moon + Vector2(x, y), Vector2(2, 2)), ink)
	ci.draw_arc(moon, rad + 1, 0, TAU, 72, ink, 2.0)
	# Two cranes behind the warehouses.
	for c in 2:
		var base := Vector2(r.position.x + r.size.x * (0.36 + 0.34 * c), water - 60)
		var top := -230.0 * k
		var jib := top + 20.0 * k
		ci.draw_line(base, base + Vector2(0, top), ink, 6.0)
		ci.draw_line(base + Vector2(-50 * k, jib), base + Vector2(170 * k, jib), ink, 5.0)
		ci.draw_line(base + Vector2(0, top - 2), base + Vector2(-50 * k, jib), ink, 2.0)
		ci.draw_line(base + Vector2(0, top - 2), base + Vector2(170 * k, jib), ink, 2.0)
		var hook := (130.0 if c == 0 else 95.0) * k
		ci.draw_line(base + Vector2(hook, jib), base + Vector2(hook, jib + 70 * k), ink, 1.5)
		ci.draw_rect(Rect2(base + Vector2(hook - 10, jib + 68 * k), Vector2(20, 12)), ink)
	# Warehouses, from a quarter of the way in and clear of the tide gate, so the gate stands on its own.
	var gx := r.position.x + r.size.x * 0.03
	var x0 := maxf(r.position.x + r.size.x * 0.24, gx + 172)
	var x := x0
	while x < right - 30:
		var w := minf(rng.randi_range(46, 96), right - x)
		var h := rng.randi_range(36, 118)
		ci.draw_rect(Rect2(x, water - h, w, h), ink)
		for wy in range(int(water - h) + 10, int(water) - 10, 14):
			for wx in range(int(x) + 8, int(x + w) - 8, 12):
				if rng.randf() < 0.16:
					ci.draw_rect(Rect2(wx, wy, 4, 6), Palette.PAPER)
		x += w + rng.randi_range(2, 12)
	# The tide gate: two piers, a lowered gate between them and the control hut on top.
	ci.draw_rect(Rect2(gx, water - 70, 20, 100), ink)
	ci.draw_rect(Rect2(gx + 130, water - 70, 20, 100), ink)
	ci.draw_rect(Rect2(gx + 20, water - 14, 110, 10), ink)
	for n in 5:
		ci.draw_line(Vector2(gx + 30 + n * 22, water - 14), Vector2(gx + 30 + n * 22, water - 4), Palette.PAPER, 2.0)
	ci.draw_line(Vector2(gx - 6, water - 70), Vector2(gx + 156, water - 70), ink, 4.0)
	ci.draw_rect(Rect2(gx + 52, water - 100, 46, 30), ink)
	ci.draw_rect(Rect2(gx + 60, water - 92, 10, 10), Palette.PAPER)
	ci.draw_rect(Rect2(gx + 80, water - 92, 10, 10), Palette.PAPER)
	# Water: broken ink lines that thin out towards the viewer.
	for i in 18:
		var y := water + 12 + i * 11
		var xx := r.position.x + rng.randf_range(0, 30)
		while xx < right:
			var seg := rng.randf_range(20, 90)
			ci.draw_line(Vector2(xx, y), Vector2(minf(xx + seg, right), y), Color(ink, 0.85 - i * 0.04), 2.0)
			xx += seg + rng.randf_range(12, 40)
	Palette.draw_dither(ci, Rect2(r.position.x, water, r.size.x, 6), 0.9, ink)
