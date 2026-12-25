## Text sanitising, in-game time, canonical JSON and the ciphers.
extends RefCounted

var t


func test_sanitize_removes_controls_and_bidi() -> void:
	var dirty := "ok\u0007 bell\u001b[31m red\u202Eevil\u2066x\u200By\r\nnext\rline\tcol"
	var clean := TextUtil.sanitize(dirty)
	t.ok(not clean.contains("\u0007") and not clean.contains("\u001b"), "C0 controls removed")
	t.ok(not clean.contains("\u202E") and not clean.contains("\u2066") and not clean.contains("\u200B"), "bidi and zero-width removed")
	t.eq(clean, "ok bell[31m redevilxy\nnext\nline    col", "sanitised text")
	t.eq(TextUtil.sanitize("a\nb", false), "a b", "single line")
	t.eq(TextUtil.sanitize("Ångström café"), "Ångström café", "normal letters kept")


func test_bytes_to_text_never_errors() -> void:
	var b := PackedByteArray([72, 105, 0xC3, 0xA9, 0xFF, 0x00, 0x1B, 10, 0xE2, 0x82])
	t.eq(TextUtil.bytes_to_text(b), "Hié...\n..", "invalid bytes become dots")
	t.ok(TextUtil.is_valid_utf8("Ångström".to_utf8_buffer()), "valid utf8")
	t.ok(not TextUtil.is_valid_utf8(PackedByteArray([0xC3])), "truncated sequence")
	t.ok(not TextUtil.is_valid_utf8(PackedByteArray([0xED, 0xA0, 0x80])), "surrogate refused")


func test_time_parse_and_format() -> void:
	var u := TextUtil.parse_time("2031-03-12 08:14")
	t.ok(u > 0, "parses")
	t.eq(TextUtil.format_time(u), "2031-03-12 08:14:00", "round trip")
	t.eq(TextUtil.format_clock(u), "WED 12 MAR 2031  08:14", "clock with weekday")
	t.eq(TextUtil.parse_time("2031-03-12T08:14:05"), u + 5, "T separator and seconds")
	t.eq(TextUtil.parse_time("2032-02-29 00:00") > 0, true, "leap day")
	for bad in ["", "2031-02-29 00:00", "2031-13-01 00:00", "2031-03-12 24:00", "2031/03/12 08:00", "yyyy-mm-dd hh:mm", "2031-03-12 08:60"]:
		t.eq(TextUtil.parse_time(bad), -1, "invalid: " + bad)
	t.eq(TextUtil.format_duration(125), "2 h 05 min", "duration")


func test_canonical_json_is_stable() -> void:
	t.eq(TextUtil.canonical_json({"b": 1.0, "a": [2.0, 2.5]}), "{\"a\":[2,2.5],\"b\":1}", "sorted keys, integral floats as ints")
	var p := TextUtil.parse_json("{\"x\": 3, \"y\": [1, 2]}")
	t.eq(typeof(p["data"]["x"]), TYPE_INT, "parsed numbers normalised to int")
	t.ok(not TextUtil.parse_json("{\"x\": ").get("ok"), "truncated JSON refused")


func test_caesar_and_rot13() -> void:
	t.eq(Ciphers.caesar("ABC xyz!", 3), "DEF abc!", "shift 3")
	t.eq(Ciphers.caesar(Ciphers.caesar("Meet at Pier Nine", 11), -11), "Meet at Pier Nine", "round trip")
	t.eq(Ciphers.rot13("Hello"), "Uryyb", "rot13")


func test_vigenere_known_vector() -> void:
	t.eq(Ciphers.vigenere("ATTACKATDAWN", "LEMON", false)["text"], "LXFOPVEFRNHR", "classic test vector")
	t.eq(Ciphers.vigenere("LXFOPV EFRNHR", "lemon", true)["text"], "ATTACK ATDAWN", "decode skips spaces without using the key")
	t.ok(not Ciphers.vigenere("x", "L3MON", true)["ok"], "digits in key refused")
	t.ok(not Ciphers.vigenere("x", "", true)["ok"], "empty key refused")


func test_base64_matches_engine() -> void:
	t.eq(Ciphers.base64_encode_text("Man"), "TWFu", "3 bytes")
	t.eq(Ciphers.base64_encode_text("Ma"), "TWE=", "2 bytes")
	t.eq(Ciphers.base64_encode_text("M"), "TQ==", "1 byte")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 40:
		var b := PackedByteArray()
		for k in rng.randi_range(0, 30):
			b.append(rng.randi_range(0, 255))
		var mine := Ciphers.base64_encode(b)
		t.eq(mine, Marshalls.raw_to_base64(b), "same as the engine's encoder")
		t.eq(Ciphers.base64_decode(mine)["bytes"], b, "decodes back")
	t.eq(Ciphers.base64_decode("TW Fu\n")["bytes"], "Man".to_utf8_buffer(), "whitespace ignored")
	t.ok(not Ciphers.base64_decode("TW*u")["ok"], "bad character refused")
	t.eq(Ciphers.base64_decode("TWE")["bytes"], "Ma".to_utf8_buffer(), "missing padding tolerated")
	t.ok(not Ciphers.base64_decode("T")["ok"], "impossible length refused")


func test_hex_and_xor() -> void:
	var b := "id,ward\nHC-1".to_utf8_buffer()
	var dump := Ciphers.hex_dump(b)
	t.eq(dump.substr(0, 8), "69 64 2c", "hex pairs")
	t.eq(Ciphers.hex_decode(dump)["bytes"], b, "hex round trip")
	t.ok(not Ciphers.hex_decode("abc")["ok"], "odd digits refused")
	t.ok(not Ciphers.hex_decode("zz")["ok"], "non-hex refused")
	var enc := Ciphers.xor_encode_text("HC-2201,C", "3c")
	t.ok(enc["ok"], "xor encode")
	var back := Ciphers.xor_bytes(Ciphers.hex_decode(enc["text"])["bytes"], Ciphers.parse_key_hex("3c")["bytes"])
	t.eq(back.get_string_from_utf8(), "HC-2201,C", "xor decodes back")
	t.ok(not Ciphers.parse_key_hex("0102030405060708ff")["ok"], "key longer than 8 bytes refused")
	t.ok(not Ciphers.parse_key_hex("")["ok"], "empty key refused")


func test_glob() -> void:
	t.ok(TextUtil.glob_match("*.log", "auth.log"), "star")
	t.ok(not TextUtil.glob_match("*.log", "auth.txt"), "no match")
	t.ok(TextUtil.glob_match("00?4.eml", "0034.eml"), "question mark")


## The review replaced String.match, which backtracks exponentially, with a matcher that keeps one
## backtrack point. Same answers for ordinary patterns; ? now takes any one character, dot included.
func test_glob_edge_cases_and_speed() -> void:
	t.ok(TextUtil.glob_match("*", ""), "star matches nothing at all")
	t.ok(TextUtil.glob_match("a*b*c", "aXXbYYc") and not TextUtil.glob_match("a*b*c", "aXXbYY"), "two stars")
	t.ok(TextUtil.glob_match("*.*", "notes.txt") and not TextUtil.glob_match("*.*", "notes"), "dot is literal")
	t.ok(TextUtil.glob_match("?.log", "a.log") and not TextUtil.glob_match("?.log", ".log"), "? takes exactly one character")
	t.ok(TextUtil.glob_match("inv?eml", "inv.eml"), "? takes a dot, as in find")
	t.ok(not TextUtil.glob_match("*.LOG", "auth.log"), "case sensitive, as in find")
	t.ok(TextUtil.glob_match("**a**", "bab") and not TextUtil.glob_match("a", "ab"), "stars collapse; no partial match")
	var name := "a".repeat(64)
	var t0 := Time.get_ticks_usec()
	t.ok(not TextUtil.glob_match("*a".repeat(7) + "b", name), "seven stars, no match (3.5 s with String.match)")
	t.ok(TextUtil.glob_match("*a".repeat(12), name), "twelve stars, match")
	var took := (Time.get_ticks_usec() - t0) / 1000.0
	t.ok(took < 50.0, "a pathological pattern is answered in %.2f ms" % took)
