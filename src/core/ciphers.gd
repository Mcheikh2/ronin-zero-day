## Classical ciphers and encodings used by the puzzles: Caesar, ROT13, Vigenere, XOR with a given key,
## base64 and hex. Written in GDScript so that bad input returns a message instead of an engine error.
class_name Ciphers
extends RefCounted

const B64 := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
const HEX := "0123456789abcdef"
const MAX_KEY := 32


static func _shift_letter(c: int, shift: int) -> int:
	if c >= 65 and c <= 90:
		return 65 + posmod(c - 65 + shift, 26)
	if c >= 97 and c <= 122:
		return 97 + posmod(c - 97 + shift, 26)
	return c


## Shifts ASCII letters by `shift` (negative to decode); everything else is kept.
static func caesar(text: String, shift: int) -> String:
	var out := PackedStringArray()
	out.resize(text.length())
	for i in text.length():
		out[i] = char(_shift_letter(text.unicode_at(i), shift))
	return "".join(out)


static func rot13(text: String) -> String:
	return caesar(text, 13)


## Vigenere over ASCII letters. The key must be 1 to 32 letters; the key advances on letters only.
## Returns {"ok", "text", "error"}.
static func vigenere(text: String, key: String, decode: bool) -> Dictionary:
	var k := key.strip_edges().to_upper()
	if k.is_empty() or k.length() > MAX_KEY:
		return {"ok": false, "text": "", "error": "the key must be 1 to %d letters" % MAX_KEY}
	var shifts := PackedInt32Array()
	for i in k.length():
		var c := k.unicode_at(i)
		if c < 65 or c > 90:
			return {"ok": false, "text": "", "error": "the key must contain letters only"}
		shifts.append(c - 65)
	var out := PackedStringArray()
	out.resize(text.length())
	var ki := 0
	for i in text.length():
		var c := text.unicode_at(i)
		var is_letter := (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
		if is_letter:
			var s := shifts[ki % shifts.size()]
			out[i] = char(_shift_letter(c, -s if decode else s))
			ki += 1
		else:
			out[i] = char(c)
	return {"ok": true, "text": "".join(out), "error": ""}


static func base64_encode(data: PackedByteArray) -> String:
	var out := PackedStringArray()
	var i := 0
	var n := data.size()
	while i < n:
		var b0 := data[i]
		var b1 := data[i + 1] if i + 1 < n else 0
		var b2 := data[i + 2] if i + 2 < n else 0
		var triple := (b0 << 16) | (b1 << 8) | b2
		out.append(B64[(triple >> 18) & 63])
		out.append(B64[(triple >> 12) & 63])
		out.append(B64[(triple >> 6) & 63] if i + 1 < n else "=")
		out.append(B64[triple & 63] if i + 2 < n else "=")
		i += 3
	return "".join(out)


static func base64_encode_text(text: String) -> String:
	return base64_encode(text.to_utf8_buffer())


## Decodes base64, ignoring whitespace. Returns {"ok", "bytes", "error"}.
static func base64_decode(text: String) -> Dictionary:
	var vals := PackedInt32Array()
	var pad := 0
	for i in text.length():
		var c := text[i]
		if c == " " or c == "\n" or c == "\t":
			continue
		if c == "=":
			pad += 1
			continue
		if pad > 0:
			return {"ok": false, "bytes": PackedByteArray(), "error": "data after the '=' padding"}
		var v := B64.find(c)
		if v < 0:
			return {"ok": false, "bytes": PackedByteArray(), "error": "'%s' is not a base64 character" % c}
		vals.append(v)
	if pad > 2 or vals.size() % 4 == 1:
		return {"ok": false, "bytes": PackedByteArray(), "error": "the base64 text has a wrong length"}
	var out := PackedByteArray()
	var i := 0
	while i < vals.size():
		var chunk := 0
		var count := mini(4, vals.size() - i)
		for k in 4:
			chunk = (chunk << 6) | (vals[i + k] if k < count else 0)
		out.append((chunk >> 16) & 255)
		if count > 2:
			out.append((chunk >> 8) & 255)
		if count > 3:
			out.append(chunk & 255)
		i += 4
	return {"ok": true, "bytes": out, "error": ""}


## Bytes as lower-case hex pairs, 16 to a line (the way the game's staged files are written).
static func hex_dump(data: PackedByteArray) -> String:
	var lines := PackedStringArray()
	var row := PackedStringArray()
	for i in data.size():
		var b := data[i]
		row.append(HEX[b >> 4] + HEX[b & 15])
		if row.size() == 16:
			lines.append(" ".join(row))
			row = PackedStringArray()
	if row.size() > 0:
		lines.append(" ".join(row))
	return "\n".join(lines)


## Decodes hex pairs, ignoring whitespace and an optional "0x". Returns {"ok", "bytes", "error"}.
static func hex_decode(text: String) -> Dictionary:
	var clean := text.to_lower().replace("0x", "")
	var digits := PackedInt32Array()
	for i in clean.length():
		var c := clean[i]
		if c == " " or c == "\n" or c == "\t" or c == ":":
			continue
		var v := HEX.find(c)
		if v < 0:
			return {"ok": false, "bytes": PackedByteArray(), "error": "'%s' is not a hex digit" % c}
		digits.append(v)
	if digits.size() % 2 == 1:
		return {"ok": false, "bytes": PackedByteArray(), "error": "odd number of hex digits"}
	var out := PackedByteArray()
	out.resize(digits.size() / 2)
	for i in out.size():
		out[i] = digits[2 * i] * 16 + digits[2 * i + 1]
	return {"ok": true, "bytes": out, "error": ""}


## A 1 to 8 byte key written in hex ("3c", "5a17"). Returns {"ok", "bytes", "error"}.
static func parse_key_hex(key: String) -> Dictionary:
	var r := hex_decode(key)
	if not r["ok"]:
		return {"ok": false, "bytes": PackedByteArray(), "error": "the key must be hex: " + str(r["error"])}
	var b: PackedByteArray = r["bytes"]
	if b.is_empty() or b.size() > 8:
		return {"ok": false, "bytes": PackedByteArray(), "error": "the key must be 1 to 8 bytes of hex"}
	return r


static func xor_bytes(data: PackedByteArray, key: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(data.size())
	for i in data.size():
		out[i] = data[i] ^ key[i % key.size()]
	return out


## Builder helper: text -> XOR with the hex key -> hex dump.
static func xor_encode_text(text: String, key_hex: String) -> Dictionary:
	var k := parse_key_hex(key_hex)
	if not k["ok"]:
		return {"ok": false, "text": "", "error": k["error"]}
	return {"ok": true, "text": hex_dump(xor_bytes(text.to_utf8_buffer(), k["bytes"])), "error": ""}


## Builder helper used by mission variables of kind "encode".
static func encode(cipher: String, key: String, text: String) -> Dictionary:
	match cipher:
		"caesar":
			if not key.is_valid_int():
				return {"ok": false, "text": "", "error": "caesar needs a whole-number key"}
			return {"ok": true, "text": caesar(text, key.to_int()), "error": ""}
		"rot13":
			return {"ok": true, "text": rot13(text), "error": ""}
		"vigenere":
			return vigenere(text, key, false)
		"xor":
			return xor_encode_text(text, key)
		"base64":
			var b64 := base64_encode_text(text)
			var rows := PackedStringArray()
			for i in range(0, b64.length(), 76):
				rows.append(b64.substr(i, 76))
			return {"ok": true, "text": "\n".join(rows), "error": ""}
		"hex":
			return {"ok": true, "text": hex_dump(text.to_utf8_buffer()), "error": ""}
	return {"ok": false, "text": "", "error": "unknown cipher '%s'" % cipher}
