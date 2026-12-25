## Text helpers shared by the simulation: sanitising untrusted text, in-game time, canonical JSON.
##
## Everything here is pure: no engine I/O, no global state.
class_name TextUtil
extends RefCounted

const SECONDS_PER_DAY := 86400
const WEEKDAYS: PackedStringArray = ["THU", "FRI", "SAT", "SUN", "MON", "TUE", "WED"]  # 1970-01-01 was a Thursday
const MONTHS: PackedStringArray = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]


## True for code points that must never reach the screen from untrusted text: C0 controls except
## newline and tab, DEL, C1 controls, bidirectional overrides and isolates, zero-width characters, BOM.
static func is_forbidden_codepoint(c: int) -> bool:
	if c < 32:
		return c != 10 and c != 9
	if c == 127 or (c >= 128 and c <= 159):
		return true
	if c >= 0x200B and c <= 0x200F:
		return true
	if c >= 0x202A and c <= 0x202E:
		return true
	if c >= 0x2066 and c <= 0x2069:
		return true
	return c == 0xFEFF


## Removes forbidden code points, turns CRLF and lone CR into LF and tabs into four spaces.
## With keep_newlines = false, newlines become spaces (for one-line fields).
static func sanitize(s: String, keep_newlines: bool = true) -> String:
	var parts := PackedStringArray()
	var start := 0
	var n := s.length()
	var i := 0
	while i < n:
		var c := s.unicode_at(i)
		var replacement := ""
		var drop := false
		if c == 13:
			drop = true
			if i + 1 >= n or s.unicode_at(i + 1) != 10:
				replacement = "\n" if keep_newlines else " "
		elif c == 9:
			drop = true
			replacement = "    "
		elif c == 10 and not keep_newlines:
			drop = true
			replacement = " "
		elif is_forbidden_codepoint(c):
			drop = true
		if drop:
			if i > start:
				parts.append(s.substr(start, i - start))
			if replacement != "":
				parts.append(replacement)
			start = i + 1
		i += 1
	if start == 0:
		return s
	if start < n:
		parts.append(s.substr(start))
	return "".join(parts)


## Decodes bytes as UTF-8 without engine errors. Invalid sequences and control characters other than
## newline and tab become "." (the way forensic viewers show bytes they cannot print).
static func bytes_to_text(b: PackedByteArray) -> String:
	var out := PackedStringArray()
	var i := 0
	var n := b.size()
	while i < n:
		var c := b[i]
		if c < 0x80:
			if c == 10 or c == 9 or (c >= 32 and c != 127):
				out.append(char(c))
			elif c == 13:
				pass
			else:
				out.append(".")
			i += 1
			continue
		var need := 0
		var cp := 0
		if c >= 0xC2 and c <= 0xDF:
			need = 1
			cp = c & 0x1F
		elif c >= 0xE0 and c <= 0xEF:
			need = 2
			cp = c & 0x0F
		elif c >= 0xF0 and c <= 0xF4:
			need = 3
			cp = c & 0x07
		else:
			out.append(".")
			i += 1
			continue
		if i + need >= n:
			out.append(".")
			i += 1
			continue
		var ok := true
		for k in range(1, need + 1):
			var cc := b[i + k]
			if (cc & 0xC0) != 0x80:
				ok = false
				break
			cp = (cp << 6) | (cc & 0x3F)
		var min_cp: int = [0, 0x80, 0x800, 0x10000][need]
		if not ok or cp < min_cp or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF) or is_forbidden_codepoint(cp):
			out.append(".")
			i += 1
			continue
		out.append(char(cp))
		i += need + 1
	return "".join(out)


## True when the bytes are valid UTF-8 (used to refuse damaged files before any engine decoding).
static func is_valid_utf8(b: PackedByteArray) -> bool:
	var i := 0
	var n := b.size()
	while i < n:
		var c := b[i]
		if c < 0x80:
			i += 1
			continue
		var need := 0
		var cp := 0
		if c >= 0xC2 and c <= 0xDF:
			need = 1
			cp = c & 0x1F
		elif c >= 0xE0 and c <= 0xEF:
			need = 2
			cp = c & 0x0F
		elif c >= 0xF0 and c <= 0xF4:
			need = 3
			cp = c & 0x07
		else:
			return false
		if i + need >= n:
			return false
		for k in range(1, need + 1):
			var cc := b[i + k]
			if (cc & 0xC0) != 0x80:
				return false
			cp = (cp << 6) | (cc & 0x3F)
		var min_cp: int = [0, 0x80, 0x800, 0x10000][need]
		if cp < min_cp or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF):
			return false
		i += need + 1
	return true


# --- In-game time -------------------------------------------------------------------------------
# Times are seconds since 1970-01-01 00:00 in a fictional, zone-less calendar. Parsing is done by hand
# so that bad input returns -1 instead of raising engine errors.

static func _days_from_civil(y: int, m: int, d: int) -> int:
	var yy := y - (1 if m <= 2 else 0)
	var era := (yy if yy >= 0 else yy - 399) / 400
	var yoe := yy - era * 400
	var mp := (m + 9) % 12
	var doy := (153 * mp + 2) / 5 + d - 1
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe - 719468


static func _civil_from_days(z0: int) -> Vector3i:
	var z := z0 + 719468
	var era := (z if z >= 0 else z - 146096) / 146097
	var doe := z - era * 146097
	var yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	var y := yoe + era * 400
	var doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	var mp := (5 * doy + 2) / 153
	var d := doy - (153 * mp + 2) / 5 + 1
	var m := mp + 3 if mp < 10 else mp - 9
	return Vector3i(y + (1 if m <= 2 else 0), m, d)


static func _is_digits(s: String) -> bool:
	if s.is_empty():
		return false
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 48 or c > 57:
			return false
	return true


static func _days_in_month(y: int, m: int) -> int:
	if m == 2:
		var leap := (y % 4 == 0 and y % 100 != 0) or y % 400 == 0
		return 29 if leap else 28
	return 30 if m in [4, 6, 9, 11] else 31


## Parses "YYYY-MM-DD HH:MM" or "YYYY-MM-DD HH:MM:SS" (a "T" separator is accepted). Returns -1 when invalid.
static func parse_time(s: String) -> int:
	var t := s.strip_edges().replace("T", " ")
	if t.length() != 16 and t.length() != 19:
		return -1
	if t[4] != "-" or t[7] != "-" or t[10] != " " or t[13] != ":":
		return -1
	var ys := t.substr(0, 4)
	var mos := t.substr(5, 2)
	var ds := t.substr(8, 2)
	var hs := t.substr(11, 2)
	var mis := t.substr(14, 2)
	var ss := "00"
	if t.length() == 19:
		if t[16] != ":":
			return -1
		ss = t.substr(17, 2)
	for part in [ys, mos, ds, hs, mis, ss]:
		if not _is_digits(part):
			return -1
	var y := ys.to_int()
	var mo := mos.to_int()
	var d := ds.to_int()
	var h := hs.to_int()
	var mi := mis.to_int()
	var sec := ss.to_int()
	if y < 1971 or y > 2999 or mo < 1 or mo > 12 or d < 1 or d > _days_in_month(y, mo):
		return -1
	if h > 23 or mi > 59 or sec > 59:
		return -1
	return _days_from_civil(y, mo, d) * SECONDS_PER_DAY + h * 3600 + mi * 60 + sec


## "YYYY-MM-DD HH:MM:SS"
static func format_time(unix: int, with_seconds: bool = true) -> String:
	var days := floori(float(unix) / SECONDS_PER_DAY)
	var rem := unix - days * SECONDS_PER_DAY
	var c := _civil_from_days(days)
	var s := "%04d-%02d-%02d %02d:%02d" % [c.x, c.y, c.z, rem / 3600, (rem % 3600) / 60]
	if with_seconds:
		s += ":%02d" % (rem % 60)
	return s


## "THU 12 MAR 2031  08:14" for the status bar.
static func format_clock(unix: int) -> String:
	var days := floori(float(unix) / SECONDS_PER_DAY)
	var rem := unix - days * SECONDS_PER_DAY
	var c := _civil_from_days(days)
	var wd: String = WEEKDAYS[posmod(days, 7)]
	return "%s %02d %s %04d  %02d:%02d" % [wd, c.z, MONTHS[c.y - 1], c.x, rem / 3600, (rem % 3600) / 60]


## Minutes as "2 h 05 min" / "45 min".
static func format_duration(minutes: int) -> String:
	var m := maxi(minutes, 0)
	if m < 60:
		return "%d min" % m
	return "%d h %02d min" % [m / 60, m % 60]


# --- Canonical data ----------------------------------------------------------------------------

## Converts integral floats (as produced by JSON parsing) to ints, recursively, so that hashes and
## comparisons do not depend on whether data came from code or from a file.
static func normalize(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			if is_finite(f) and f == floorf(f) and absf(f) < 9.0e15:
				return int(f)
			return f
		TYPE_ARRAY:
			var out: Array = []
			for item in v:
				out.append(normalize(item))
			return out
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			for k in v:
				d[str(k)] = normalize(v[k])
			return d
		TYPE_PACKED_STRING_ARRAY:
			var arr: Array = []
			for item in v:
				arr.append(item)
			return arr
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_BYTE_ARRAY:
			var arr2: Array = []
			for item in v:
				arr2.append(int(item))
			return arr2
	return v


## Stable JSON text: sorted keys, integral numbers as ints.
static func canonical_json(v: Variant) -> String:
	return JSON.stringify(normalize(v), "", true)


static func sha256(s: String) -> String:
	return s.sha256_text()


## Deepest nesting of arrays and objects allowed in a JSON file; the bundled missions use far less (the
## isolation test prints the deepest). The engine's parser accepts about 1,000 levels, and the recursive
## walks that follow then ran into GDScript's call-stack limit and printed "Stack underflow" engine errors.
const MAX_JSON_DEPTH := 64


## Nesting depth of arrays and objects, measured without recursion; stops counting past `limit`.
static func data_depth(v: Variant, limit: int = MAX_JSON_DEPTH) -> int:
	var deepest := 0
	var stack: Array = [[v, 1]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var x: Variant = top[0]
		var d: int = top[1]
		if typeof(x) != TYPE_ARRAY and typeof(x) != TYPE_DICTIONARY:
			continue
		deepest = maxi(deepest, d)
		if deepest > limit:
			return deepest
		var items: Array = []
		if typeof(x) == TYPE_DICTIONARY:
			items = (x as Dictionary).values()
		else:
			items = x
		for item in items:
			if typeof(item) == TYPE_ARRAY or typeof(item) == TYPE_DICTIONARY:
				stack.append([item, d + 1])
	return deepest


## Parses JSON text without engine error output. Returns {"ok": bool, "data": Variant, "error": String}.
static func parse_json(text: String) -> Dictionary:
	var j := JSON.new()
	var err := j.parse(text)
	if err != OK:
		return {"ok": false, "data": null, "error": "JSON error at line %d: %s" % [j.get_error_line(), j.get_error_message()]}
	if data_depth(j.data) > MAX_JSON_DEPTH:
		return {"ok": false, "data": null, "error": "JSON nested more than %d levels deep" % MAX_JSON_DEPTH}
	return {"ok": true, "data": normalize(j.data), "error": ""}


## Lower-case, trimmed, inner whitespace collapsed: used to compare report answers.
static func fold(s: String) -> String:
	var parts := s.strip_edges().to_lower().split(" ", false)
	return " ".join(parts)


## Glob with * (any run of characters) and ? (any one character), used by find -name. It keeps a single
## backtrack point, so it takes at most pattern length x text length steps: String.match backtracks
## exponentially, and "*a*a*a*a*a*a*a*b" against a long name froze the game for seconds to hours.
static func glob_match(pattern: String, text: String) -> bool:
	var p := 0
	var t := 0
	var star := -1
	var mark := 0
	var pn := pattern.length()
	var tn := text.length()
	while t < tn:
		if p < pn and (pattern.unicode_at(p) == 63 or pattern.unicode_at(p) == text.unicode_at(t)):  # 63 is ?
			p += 1
			t += 1
		elif p < pn and pattern.unicode_at(p) == 42:  # 42 is *
			star = p
			mark = t
			p += 1
		elif star >= 0:
			p = star + 1
			mark += 1
			t = mark
		else:
			return false
	while p < pn and pattern.unicode_at(p) == 42:
		p += 1
	return p == pn
