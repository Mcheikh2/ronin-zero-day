## Audio checked in numbers. Every sound is rendered, written as a WAV under tests/tmp (git-ignored,
## for listening) and measured: peak below full scale, no DC offset, silent first and last samples,
## a quiet tail, no clicks in the tonal sounds (largest second difference), a continuous loop seam
## for the music, identical renders on every run, and 16-bit conversion without clipping.
extends RefCounted

const OUT := "res://tests/tmp"
## Largest second difference allowed in the tonal sounds. A step of this size inside a smooth
## waveform is what a click is; the partials used here stay well below it (see docs/AUDIO.md).
const MAX_CURVE := 0.12

var t


func _write_wav(file_name: String, buf: PackedFloat32Array, rate: int, loop: bool) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# An empty .gdignore keeps Godot from importing the rendered WAVs as game resources.
	if not FileAccess.file_exists(OUT + "/.gdignore"):
		var marker := FileAccess.open(OUT + "/.gdignore", FileAccess.WRITE)
		if marker != null:
			marker.close()
	var w := Sound.to_stream(buf, rate, loop)
	var err := w.save_to_wav(ProjectSettings.globalize_path(OUT + "/" + file_name + ".wav"))
	t.eq(err, OK, "wrote tests/tmp/%s.wav" % file_name)


static func _tail_rms(buf: PackedFloat32Array, n: int) -> float:
	var sq := 0.0
	var k := mini(n, buf.size())
	for i in range(buf.size() - k, buf.size()):
		sq += buf[i] * buf[i]
	return sqrt(sq / maxi(k, 1))


func test_sound_effects_are_clean() -> void:
	for sound_name in Synth.NAMES:
		var buf := Synth.render(sound_name)
		var m := Synth.measure(buf)
		t.ok(m["samples"] > 200, "%s has %d samples" % [sound_name, m["samples"]])
		t.ok(m["peak"] < 0.99 and m["peak"] > 0.05, "%s peak %.3f is below full scale and audible" % [sound_name, m["peak"]])
		t.ok(absf(m["dc"]) < 0.002, "%s DC offset %.5f" % [sound_name, m["dc"]])
		t.ok(absf(m["first"]) < 0.0005 and absf(m["last"]) < 0.0005, "%s starts and ends at silence (%.5f, %.5f)" % [sound_name, m["first"], m["last"]])
		var tail := _tail_rms(buf, int(Synth.RATE * 0.002))
		t.ok(tail < 0.05 * m["peak"], "%s fades out: last 2 ms at %.4f" % [sound_name, tail])
		if sound_name in ["chime", "alert"]:
			t.ok(m["max_curve"] < MAX_CURVE, "%s has no click: largest second difference %.4f" % [sound_name, m["max_curve"]])
		_write_wav(sound_name, buf, Synth.RATE, false)
		t.note("%-8s %4d ms  peak %6.1f dBFS  RMS %6.1f dBFS  DC %+.6f  largest step %.3f  largest 2nd difference %.4f" % [
			sound_name, int(1000.0 * m["samples"] / Synth.RATE), m["peak_db"], m["rms_db"], m["dc"], m["max_step"], m["max_curve"]])


func test_music_loop_is_seamless() -> void:
	var t0 := Time.get_ticks_msec()
	var buf := Synth.music_loop()
	var ms := Time.get_ticks_msec() - t0
	var n := buf.size()
	t.eq(n, Synth.MUSIC_RATE * Synth.LOOP_SECONDS, "a %d s loop" % Synth.LOOP_SECONDS)
	var m := Synth.measure(buf)
	t.ok(m["peak"] < 0.99, "peak %.3f below full scale" % m["peak"])
	t.ok(absf(m["dc"]) < 0.002, "DC offset %.6f" % m["dc"])
	t.ok(m["max_curve"] < MAX_CURVE, "no clicks: largest second difference %.4f" % m["max_curve"])
	# Across the seam the waveform must look like any other point of it: the step from the last
	# sample to the first is no larger than the largest step inside, and so is the curvature.
	var seam_step := absf(buf[0] - buf[n - 1])
	var seam_curve := maxf(absf(buf[0] - 2.0 * buf[n - 1] + buf[n - 2]), absf(buf[1] - 2.0 * buf[0] + buf[n - 1]))
	t.ok(seam_step <= m["max_step"], "seam step %.5f <= largest inner step %.5f" % [seam_step, m["max_step"]])
	t.ok(seam_curve <= m["max_curve"], "seam curvature %.5f <= largest inner %.5f" % [seam_curve, m["max_curve"]])
	# The bells end before the loop does, so nothing rings over the seam.
	t.ok(_tail_rms(buf, Synth.MUSIC_RATE / 2) < 0.6 * m["peak"], "the loop's last half second holds no bell")
	_write_wav("music_loop", buf, Synth.MUSIC_RATE, true)
	var twice := buf.duplicate()
	twice.append_array(buf)
	_write_wav("music_loop_twice", twice, Synth.MUSIC_RATE, false)
	t.note("music   %d s loop at %d Hz  peak %6.1f dBFS  RMS %6.1f dBFS  DC %+.6f  seam step %.5f (inner max %.5f)  render %d ms" % [
		Synth.LOOP_SECONDS, Synth.MUSIC_RATE, m["peak_db"], m["rms_db"], m["dc"], seam_step, m["max_step"], ms])


func test_renders_are_identical_every_time() -> void:
	for sound_name in Synth.NAMES:
		t.ok(Synth.render(sound_name) == Synth.render(sound_name), sound_name + " renders the same twice")


func test_sixteen_bit_conversion_does_not_clip() -> void:
	for sound_name in Synth.NAMES:
		var buf := Synth.render(sound_name)
		var w := Sound.to_stream(buf, Synth.RATE, false)
		t.eq(w.data.size(), buf.size() * 2, sound_name + " 16-bit data size")
		var mx := 0
		for i in buf.size():
			mx = maxi(mx, absi(w.data.decode_s16(i * 2)))
		t.ok(mx < 32440, "%s largest 16-bit sample %d stays below full scale" % [sound_name, mx])
	var loop := Sound.to_stream(PackedFloat32Array([0.0, 0.5, 0.0, -0.5]), Synth.MUSIC_RATE, true)
	t.eq(loop.loop_mode, AudioStreamWAV.LOOP_FORWARD, "music stream loops")
	t.eq(loop.loop_end, 4, "loop end is the last sample")
