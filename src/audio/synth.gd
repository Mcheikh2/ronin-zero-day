## Every sound in the game is made here from code: no sample files. Mono floats in -1..1 at a fixed
## rate. These are pure functions (the noise is a fixed linear congruential sequence), so the tests
## render them and check peak level, DC offset, silent ends and the music loop seam in numbers.
class_name Synth
extends RefCounted

const RATE := 22050          ## sound effects
const MUSIC_RATE := 11025    ## the music loop (its highest partial is about 1.3 kHz)
const LOOP_SECONDS := 16     ## every music frequency is a multiple of 1/16 Hz: whole cycles per loop
const NAMES: PackedStringArray = ["key", "refresh", "chime", "alert", "stamp"]


static func render(sound_name: String) -> PackedFloat32Array:
	match sound_name:
		"key":
			return key()
		"refresh":
			return refresh()
		"chime":
			return chime()
		"alert":
			return alert()
		"stamp":
			return stamp()
		"music":
			return music_loop()
	return PackedFloat32Array()


## Linear fade-in over the first `a` samples and fade-out over the last `r`: 0 at both ends.
static func _edge(i: int, n: int, a: int, r: int) -> float:
	var g := 1.0
	if i < a:
		g = float(i) / a
	if i > n - 1 - r:
		g = minf(g, float(n - 1 - i) / r)
	return g


## Removes any DC offset with a correction shaped like the fade window (so the ends stay at exactly
## zero), then scales the sound to the wanted peak.
static func _finish(buf: PackedFloat32Array, peak: float, a: int, r: int) -> PackedFloat32Array:
	var n := buf.size()
	var total := 0.0
	var wsum := 0.0
	for i in n:
		total += buf[i]
		wsum += _edge(i, n, a, r)
	var k := total / wsum if wsum > 0.0 else 0.0
	var mx := 0.0
	for i in n:
		buf[i] -= k * _edge(i, n, a, r)
		mx = maxf(mx, absf(buf[i]))
	if mx > 0.0:
		var g := peak / mx
		for i in n:
			buf[i] *= g
	return buf


## A key press: a short bright tick over a damped 1.9 kHz body.
static func key() -> PackedFloat32Array:
	var n := int(RATE * 0.035)
	var out := PackedFloat32Array()
	out.resize(n)
	var s := 1031
	var prev := 0.0
	for i in n:
		s = (s * 1103515245 + 12345) % 2147483648
		var white := float(s) / 1073741824.0 - 1.0
		var click := white - prev
		prev = white
		var t := float(i) / RATE
		var body := sin(TAU * 1900.0 * t) * exp(-t * 160.0)
		out[i] = (0.35 * click * exp(-t * 260.0) + 0.65 * body) * _edge(i, n, 20, 120)
	return _finish(out, 0.30, 20, 120)


## The e-paper refresh: a soft swell of low-passed noise.
static func refresh() -> PackedFloat32Array:
	var n := int(RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	var s := 4242
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		s = (s * 1103515245 + 12345) % 2147483648
		var white := float(s) / 1073741824.0 - 1.0
		lp1 += 0.22 * (white - lp1)
		lp2 += 0.22 * (lp1 - lp2)
		var x := float(i) / n
		var env := pow(sin(PI * x), 2.0)
		out[i] = (lp1 - 0.6 * lp2) * env * _edge(i, n, 40, 200)
	return _finish(out, 0.20, 40, 200)


## New mail: two bell notes, C6 then G5.
static func chime() -> PackedFloat32Array:
	var n := int(RATE * 0.95)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes := [[0.0, 1046.5], [0.13, 784.0]]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for nt: Array in notes:
			var dt: float = t - float(nt[0])
			if dt < 0.0:
				continue
			var f: float = nt[1]
			var env := minf(1.0, dt / 0.004) * exp(-dt * 5.5)
			v += env * (sin(TAU * f * dt) + 0.25 * sin(TAU * 2.0 * f * dt) + 0.08 * sin(TAU * 3.0 * f * dt))
		out[i] = v * _edge(i, n, 1, 660)
	return _finish(out, 0.40, 1, 660)


## An alert: three short descending pulses.
static func alert() -> PackedFloat32Array:
	var n := int(RATE * 0.42)
	var out := PackedFloat32Array()
	out.resize(n)
	var pulses := [[0.0, 740.0], [0.14, 659.25], [0.28, 587.33]]
	var dur := 0.09
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for p: Array in pulses:
			var dt: float = t - float(p[0])
			if dt < 0.0 or dt > dur:
				continue
			var f: float = p[1]
			var env := minf(1.0, dt / 0.005) * minf(1.0, (dur - dt) / 0.012)
			v += env * (sin(TAU * f * dt) + 0.3 * sin(TAU * 3.0 * f * dt))
		out[i] = v * _edge(i, n, 1, 1)
	return _finish(out, 0.38, 1, 1)


## The report stamp: a falling low thump with a short slap of noise.
static func stamp() -> PackedFloat32Array:
	var n := int(RATE * 0.32)
	var out := PackedFloat32Array()
	out.resize(n)
	var s := 777
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 55.0 + 95.0 * exp(-t * 28.0)
		phase += TAU * f / RATE
		s = (s * 1103515245 + 12345) % 2147483648
		var white := float(s) / 1073741824.0 - 1.0
		lp += 0.25 * (white - lp)
		var thump := sin(phase) * exp(-t * 14.0)
		var slap := lp * exp(-t * 90.0)
		out[i] = (0.85 * thump + 0.5 * slap) * _edge(i, n, 30, 900)
	return _finish(out, 0.60, 30, 900)


## The desk at night: a slow crossfade between A minor (add 9) and F major 7 with a few bell notes.
## Every partial and every modulation completes a whole number of cycles in LOOP_SECONDS, and the
## bells end before the loop does, so the loop plays without a seam.
static func music_loop() -> PackedFloat32Array:
	var n := MUSIC_RATE * LOOP_SECONDS
	var out := PackedFloat32Array()
	out.resize(n)
	var chord_a := PackedFloat64Array([110.0, 164.8125, 261.625, 493.875])
	var chord_b := PackedFloat64Array([87.3125, 130.8125, 329.625, 440.0])
	var amps := PackedFloat64Array([0.30, 0.20, 0.14, 0.08])
	var bell_at := PackedFloat64Array([1.0, 5.0, 9.0, 13.0])
	var bell_f := PackedFloat64Array([880.0, 1046.5, 1318.5, 1174.6875])
	var bell_len := 2.5
	var mx := 0.0
	for i in n:
		var t := float(i) / MUSIC_RATE
		var wa := 0.5 + 0.5 * cos(TAU * t / LOOP_SECONDS)
		var breath := 0.85 + 0.15 * sin(TAU * 2.0 * t / LOOP_SECONDS)
		var v := 0.0
		for k in 4:
			v += amps[k] * (wa * sin(TAU * chord_a[k] * t) + (1.0 - wa) * sin(TAU * chord_b[k] * t))
		v *= breath
		for b in 4:
			var dt := t - bell_at[b]
			if dt >= 0.0 and dt < bell_len:
				var env := minf(1.0, dt / 0.006) * exp(-dt * 2.2) * (0.5 + 0.5 * cos(PI * dt / bell_len))
				v += 0.10 * env * (sin(TAU * bell_f[b] * dt) + 0.2 * sin(TAU * 2.0 * bell_f[b] * dt))
		out[i] = v
		mx = maxf(mx, absf(v))
	if mx > 0.0:
		var g := 0.55 / mx
		for i in n:
			out[i] *= g
	return out


## Measures a rendered sound: {"peak", "peak_db", "rms_db", "dc", "first", "last", "max_step",
## "max_curve"} where max_curve is the largest second difference (a click shows up there).
static func measure(buf: PackedFloat32Array) -> Dictionary:
	var n := buf.size()
	var peak := 0.0
	var sq := 0.0
	var total := 0.0
	var max_step := 0.0
	var max_curve := 0.0
	for i in n:
		var v := buf[i]
		peak = maxf(peak, absf(v))
		sq += v * v
		total += v
		if i > 0:
			max_step = maxf(max_step, absf(v - buf[i - 1]))
		if i > 1:
			max_curve = maxf(max_curve, absf(v - 2.0 * buf[i - 1] + buf[i - 2]))
	var rms := sqrt(sq / maxi(n, 1))
	return {
		"peak": peak, "peak_db": linear_to_db(maxf(peak, 1e-9)), "rms_db": linear_to_db(maxf(rms, 1e-9)),
		"dc": total / maxi(n, 1), "first": buf[0] if n > 0 else 0.0, "last": buf[n - 1] if n > 0 else 0.0,
		"max_step": max_step, "max_curve": max_curve, "samples": n,
	}
