## qsh, the QUIRE shell: a tokenizer with quotes, pipes and redirection into the analyst's home, and a
## fixed set of commands implemented over the case's in-memory data. No command reaches the real
## machine: there is no process, network or file API in this script (the isolation test checks it).
class_name Shell
extends RefCounted

const MAX_LINE := 400
const MAX_STAGES := 6
const MAX_TOKENS := 48
const MAX_OUTPUT := 2000
const MAX_REGEX := 64
const REGEX_BUDGET := 20000

const S_NORMAL := 0
const S_DIM := 1
const S_ERROR := 2
const S_ECHO := 3
const S_HEAD := 4
const S_MARK := 5

## name -> [usage, description, minutes on the case clock]
const COMMANDS := {
	"help": ["help [command]", "list the commands, or explain one", 0],
	"ls": ["ls [-l] [-a] [path...]", "list a directory (-l details, -a hidden files)", 1],
	"cd": ["cd [path]", "change directory (~ is your home on the workstation)", 0],
	"pwd": ["pwd", "print the current directory", 0],
	"cat": ["cat [-n] [file...]", "print files (-n numbers the lines)", 1],
	"head": ["head [-n N] [file]", "first N lines (default 10)", 1],
	"tail": ["tail [-n N] [file]", "last N lines (default 10)", 1],
	"grep": ["grep [-i] [-v] [-c] [-n] [-E] PATTERN [file...]", "lines containing PATTERN (-n line numbers, -E . * + ? ^ $ |)", 1],
	"find": ["find [path] [-name GLOB] [-type f|d]", "search for files by name", 1],
	"sort": ["sort [-r] [-n] [-u] [-k N] [file]", "sort lines (-k sorts on the Nth field)", 1],
	"uniq": ["uniq [-c] [file]", "fold repeated adjacent lines (-c counts them)", 1],
	"wc": ["wc [-l] [file...]", "count lines, words and bytes", 1],
	"cut": ["cut -f LIST [-d DELIM] [file]", "pick fields (default delimiter: space), e.g. -f 3 or -f 1,4", 1],
	"diff": ["diff FILE1 FILE2", "show lines that differ between two files", 2],
	"stat": ["stat FILE", "size, owner, times and document metadata", 1],
	"hash": ["hash FILE...", "SHA-256 of files (compare with recorded hashes)", 2],
	"decode": ["decode SCHEME [KEY] [FILE]", "base64, hex, rot13, caesar N|all, vigenere KEY, xor HEXKEY", 2],
	"net": ["net [hosts|map]", "the case network: hosts, addresses, access", 0],
	"connect": ["connect HOST", "open a read-only evidence session on a host in scope", 5],
	"disconnect": ["disconnect", "return to your workstation", 0],
	"tag": ["tag FILE[:LINE]...", "copy a file or one line into the case file as evidence", 2],
	"untag": ["untag E<n>", "remove an item from the case file", 0],
	"evidence": ["evidence", "list the case file", 0],
	"timeline": ["timeline", "tagged lines in time order", 0],
	"notes": ["notes [add TEXT | del N]", "your own notes", 0],
	"mail": ["mail [read N | reply N CHOICE]", "messages and chat from the cast", 0],
	"report": ["report [answer ID TEXT | review | file]", "the case questions and your answers", 0],
	"whoami": ["whoami", "who and where you are", 0],
	"date": ["date", "case clock and deadline", 0],
	"history": ["history", "commands typed in this case", 0],
	"clear": ["clear", "clear the screen", 0],
}
const ORDER: PackedStringArray = [
	"help", "ls", "cd", "pwd", "cat", "head", "tail", "grep", "find", "sort", "uniq", "wc", "cut", "diff",
	"stat", "hash", "decode", "net", "connect", "disconnect", "tag", "untag", "evidence", "timeline", "notes",
	"mail", "report", "whoami", "date", "history", "clear",
]
const ALIASES := {"exit": "disconnect", "logout": "disconnect", "man": "help", "hosts": "net", "?": "help"}

var _c: CaseState = null
var _lines := PackedStringArray()
var _styles := PackedByteArray()
var _out := PackedStringArray()
var _out_styles := PackedByteArray()
var _clear := false
var _extra := 0  ## minutes spent inside a command (reading mail, a review), added to its cost


# --- Tokenizer -----------------------------------------------------------------------------------

## Splits a command line into pipeline stages. Returns {"ok", "error", "stages": Array of
## PackedStringArray, "redirect": String, "append": bool}.
static func tokenize(line: String) -> Dictionary:
	var res := {"ok": false, "error": "", "stages": [], "redirect": "", "append": false}
	if line.length() > MAX_LINE:
		res["error"] = "qsh: line too long (%d characters max)" % MAX_LINE
		return res
	var stages: Array = []
	var cur := PackedStringArray()
	var tok := ""
	var in_tok := false
	var quote := ""
	var expect_target := false
	var count := 0
	var n := line.length()
	var i := 0
	while i <= n:
		var c := line[i] if i < n else " "
		if quote != "" and i < n:
			if c == quote:
				quote = ""
			elif quote == "\"" and c == "\\" and i + 1 < n and (line[i + 1] == "\"" or line[i + 1] == "\\"):
				tok += line[i + 1]
				i += 1
			else:
				tok += c
			i += 1
			continue
		if quote != "":
			res["error"] = "qsh: unterminated quote"
			return res
		if c == "'" or c == "\"":
			quote = c
			in_tok = true
			i += 1
			continue
		if c == " " or c == "|" or c == ">":
			if in_tok:
				if expect_target:
					res["redirect"] = tok
					expect_target = false
				else:
					cur.append(tok)
					count += 1
				tok = ""
				in_tok = false
			if c == "|":
				if expect_target or res["redirect"] != "":
					res["error"] = "qsh: '>' must come after the last command"
					return res
				if cur.is_empty():
					res["error"] = "qsh: empty command before '|'"
					return res
				stages.append(cur)
				cur = PackedStringArray()
			elif c == ">":
				if expect_target or res["redirect"] != "":
					res["error"] = "qsh: only one '>' per line"
					return res
				if i + 1 < n and line[i + 1] == ">":
					res["append"] = true
					i += 1
				expect_target = true
			i += 1
			continue
		tok += c
		in_tok = true
		i += 1
	if expect_target:
		res["error"] = "qsh: missing file name after '>'"
		return res
	if cur.is_empty() and not stages.is_empty():
		res["error"] = "qsh: empty command after '|'"
		return res
	if not cur.is_empty():
		stages.append(cur)
	if stages.size() > MAX_STAGES:
		res["error"] = "qsh: at most %d commands in a pipe" % MAX_STAGES
		return res
	if count > MAX_TOKENS:
		res["error"] = "qsh: too many words on one line"
		return res
	res["ok"] = true
	res["stages"] = stages
	return res


## The prompt shown before a command: "mail.pell:/var/log $"
static func prompt(cs: CaseState) -> String:
	var where := cs.cwd
	if cs.current_host == CaseState.HOME and (where == CaseState.HOME_DIR or where.begins_with(CaseState.HOME_DIR + "/")):
		where = "~" + where.substr(CaseState.HOME_DIR.length())
	return "%s:%s $" % [cs.host_info[cs.current_host]["name"], where]


# --- Running ---------------------------------------------------------------------------------------

## Runs one line. Returns {"ok", "lines", "styles", "minutes", "clear", "error"}.
func run(cs: CaseState, line: String) -> Dictionary:
	_c = cs
	_lines = PackedStringArray()
	_styles = PackedByteArray()
	_clear = false
	_extra = 0
	var minutes := 0
	var ok := true
	var tk := tokenize(line)
	if not tk["ok"]:
		_err(tk["error"])
		ok = false
	else:
		var data := PackedStringArray()
		var has_input := false
		var stages: Array = tk["stages"]
		for si in stages.size():
			var argv: PackedStringArray = stages[si]
			var name: String = ALIASES.get(argv[0], argv[0])
			if not COMMANDS.has(name):
				_err("qsh: %s: command not found (type help)" % argv[0])
				ok = false
				break
			cs.cmd_used[name] = true
			minutes += int(COMMANDS[name][2])
			_out = PackedStringArray()
			_out_styles = PackedByteArray()
			if not _dispatch(name, argv.slice(1), data, has_input):
				ok = false
				data = PackedStringArray()
				_out_styles = PackedByteArray()
				break
			data = _out
			has_input = true
		if ok and tk["redirect"] != "":
			ok = _redirect(tk["redirect"], data, tk["append"])
		elif ok:
			var styles := _out_styles
			for i in data.size():
				if i >= MAX_OUTPUT:
					_add("(output cut at %d lines: narrow it with grep, head or tail)" % MAX_OUTPUT, S_DIM)
					break
				_add(data[i], styles[i] if i < styles.size() else S_NORMAL)
	var res := {"ok": ok, "lines": _lines, "styles": _styles, "minutes": minutes + _extra, "clear": _clear, "error": "" if ok else "command failed"}
	_c = null
	return res


func _add(text: String, style: int) -> void:
	_lines.append(text)
	_styles.append(style)


func _err(text: String) -> void:
	_add(text, S_ERROR)


func _emit(text: String, style: int = S_NORMAL) -> void:
	_out.append(text)
	_out_styles.append(style)


func _emit_all(lines: PackedStringArray) -> void:
	for l in lines:
		_emit(l)


func _dispatch(name: String, args: PackedStringArray, input: PackedStringArray, has_input: bool) -> bool:
	match name:
		"help": return _help(args)
		"ls": return _ls(args)
		"cd": return _cd(args)
		"pwd": return _pwd()
		"cat": return _cat(args, input, has_input)
		"head": return _head_tail(args, input, has_input, true)
		"tail": return _head_tail(args, input, has_input, false)
		"grep": return _grep(args, input, has_input)
		"find": return _find(args)
		"sort": return _sort(args, input, has_input)
		"uniq": return _uniq(args, input, has_input)
		"wc": return _wc(args, input, has_input)
		"cut": return _cut(args, input, has_input)
		"diff": return _diff(args)
		"stat": return _stat(args)
		"hash": return _hash(args)
		"decode": return _decode(args, input, has_input)
		"net": return _net(args)
		"connect": return _connect(args)
		"disconnect": return _disconnect()
		"tag": return _tag(args)
		"untag": return _untag(args)
		"evidence": return _evidence()
		"timeline": return _timeline()
		"notes": return _notes(args)
		"mail": return _mail(args)
		"report": return _report(args)
		"whoami": return _whoami()
		"date": return _date()
		"history": return _history()
		"clear":
			_clear = true
			return true
	return false


# --- Helpers ----------------------------------------------------------------------------------------

## Parses short options. Returns {"ok", "flags": {letter: true}, "values": {letter: String}, "rest"}.
func _opts(cmd: String, args: PackedStringArray, flag_letters: String, value_letters: String) -> Dictionary:
	var flags := {}
	var values := {}
	var rest := PackedStringArray()
	var i := 0
	var only_args := false
	while i < args.size():
		var a := args[i]
		if only_args or not a.begins_with("-") or a == "-":
			rest.append(a)
			i += 1
			continue
		if a == "--":
			only_args = true
			i += 1
			continue
		var j := 1
		while j < a.length():
			var ch := a[j]
			if value_letters.contains(ch):
				var val := a.substr(j + 1)
				if val.is_empty():
					if i + 1 >= args.size():
						_err("%s: -%s needs a value" % [cmd, ch])
						return {"ok": false}
					i += 1
					val = args[i]
				values[ch] = val
				break
			elif flag_letters.contains(ch):
				flags[ch] = true
			else:
				_err("%s: unknown option -%s (help %s)" % [cmd, ch, cmd])
				return {"ok": false}
			j += 1
		i += 1
	return {"ok": true, "flags": flags, "values": values, "rest": rest}


func _resolve(p: String) -> String:
	var path := p
	if path == "~" or path.begins_with("~/"):
		path = _c.home_path() + path.substr(1)
	return VirtualFS.normalize(_c.cwd, path)


## Reads a file of the current host, or reports why not (returns null).
func _read(cmd: String, p: String) -> Variant:
	var path := _resolve(p)
	var fsys := _c.fs()
	var i := fsys.lookup(path)
	if i < 0:
		_err("%s: %s: no such file or directory" % [cmd, p])
		return null
	if fsys.is_dir(i):
		_err("%s: %s: is a directory" % [cmd, p])
		return null
	return fsys.text_of(i)


static func _split_lines(text: String) -> PackedStringArray:
	if text.is_empty():
		return PackedStringArray()
	return text.split("\n")


## Lines from files, or from the pipe when no file is given. Returns null on error.
func _input_lines(cmd: String, files: PackedStringArray, input: PackedStringArray, has_input: bool) -> Variant:
	if files.is_empty():
		if has_input:
			return input
		_err("%s: no input: give a file, or pipe text in with |" % cmd)
		return null
	var out := PackedStringArray()
	for f in files:
		var t: Variant = _read(cmd, f)
		if t == null:
			return null
		out.append_array(_split_lines(t))
	return out


func _parse_count(cmd: String, s: String) -> int:
	if not s.is_valid_int() or s.to_int() < 0 or s.to_int() > 100000:
		_err("%s: '%s' is not a line count" % [cmd, s])
		return -1
	return s.to_int()


# --- Commands -----------------------------------------------------------------------------------------

func _help(args: PackedStringArray) -> bool:
	if args.size() > 0:
		var name: String = ALIASES.get(args[0], args[0])
		if not COMMANDS.has(name):
			_err("help: no command '%s'" % args[0])
			return false
		_emit("usage: " + str(COMMANDS[name][0]), S_HEAD)
		_emit("  " + str(COMMANDS[name][1]))
		var cost := int(COMMANDS[name][2])
		_emit("  case clock: %s" % ("free" if cost == 0 else "%d min" % cost), S_DIM)
		return true
	_emit("QUIRE shell (qsh). Every command works on the case's evidence copies only.", S_HEAD)
	for name in ORDER:
		_emit("  %-11s%s" % [name, COMMANDS[name][1]])
	_emit("Pipes chain commands: grep auth /var/log/mail.log | cut -f 6 | sort | uniq -c", S_DIM)
	_emit("Save output with > into your home: grep fail log.txt > ~/scratch/fails.txt", S_DIM)
	_emit("Field guide: cat /usr/share/guide/volatility.txt (also custody, scope, attribution)", S_DIM)
	return true


func _perm(i: int, fsys: VirtualFS) -> String:
	var writable := _c.current_host == CaseState.HOME and fsys.path_of(i).begins_with(CaseState.HOME_DIR)
	if fsys.is_dir(i):
		return "drwx" if writable else "dr-x"
	return "-rw-" if writable else "-r--"


func _ls_line(i: int, fsys: VirtualFS, long: bool) -> String:
	var name := fsys.names[i] + ("/" if fsys.is_dir(i) else "")
	if not long:
		return name
	return "%s %-9s %7d  %s  %s" % [_perm(i, fsys), fsys.owners[i], fsys.size_of(i), TextUtil.format_time(fsys.mtimes[i], false), name]


func _ls(args: PackedStringArray) -> bool:
	var o := _opts("ls", args, "la", "")
	if not o["ok"]:
		return false
	var paths: PackedStringArray = o["rest"]
	if paths.is_empty():
		paths.append(".")
	var fsys := _c.fs()
	var long: bool = o["flags"].has("l")
	var all: bool = o["flags"].has("a")
	var ok := true
	for p in paths:
		var path := _resolve(p)
		var i := fsys.lookup(path)
		if i < 0:
			_err("ls: %s: no such file or directory" % p)
			ok = false
			continue
		if paths.size() > 1:
			_emit(path + ":", S_HEAD)
		if fsys.is_file(i):
			_emit(_ls_line(i, fsys, long))
			continue
		var kids := fsys.children(i)
		var shown := 0
		for k in kids:
			if not all and fsys.names[k].begins_with("."):
				continue
			_emit(_ls_line(k, fsys, long), S_HEAD if fsys.is_dir(k) else S_NORMAL)
			shown += 1
		if shown == 0:
			_emit("(empty)" if kids.is_empty() else "(only hidden files: ls -a)", S_DIM)
	return ok


func _cd(args: PackedStringArray) -> bool:
	if args.size() > 1:
		_err("cd: one directory at a time")
		return false
	var path := _c.home_path() if args.is_empty() else _resolve(args[0])
	var fsys := _c.fs()
	var i := fsys.lookup(path)
	if i < 0:
		_err("cd: %s: no such directory" % (args[0] if args.size() > 0 else path))
		return false
	if not fsys.is_dir(i):
		_err("cd: %s: not a directory" % args[0])
		return false
	_c.cwd = path
	return true


func _pwd() -> bool:
	_emit(_c.cwd)
	return true


func _cat(args: PackedStringArray, input: PackedStringArray, has_input: bool) -> bool:
	var o := _opts("cat", args, "n", "")
	if not o["ok"]:
		return false
	var lines: Variant = _input_lines("cat", o["rest"], input, has_input)
	if lines == null:
		return false
	var numbered: bool = o["flags"].has("n")
	var k := 0
	for l in lines:
		k += 1
		_emit("%5d  %s" % [k, l] if numbered else l)
	return true


func _head_tail(args: PackedStringArray, input: PackedStringArray, has_input: bool, head: bool) -> bool:
	var cmd := "head" if head else "tail"
	var a := args.duplicate()
	var count := 10
	if a.size() > 0 and a[0].begins_with("-") and a[0].substr(1).is_valid_int():
		count = _parse_count(cmd, a[0].substr(1))
		a.remove_at(0)
		if count < 0:
			return false
	var o := _opts(cmd, a, "", "n")
	if not o["ok"]:
		return false
	if o["values"].has("n"):
		count = _parse_count(cmd, o["values"]["n"])
		if count < 0:
			return false
	if o["rest"].size() > 1:
		_err("%s: one file at a time" % cmd)
		return false
	var lines: Variant = _input_lines(cmd, o["rest"], input, has_input)
	if lines == null:
		return false
	var arr: PackedStringArray = lines
	var part := arr.slice(0, count) if head else arr.slice(maxi(arr.size() - count, 0))
	_emit_all(part)
	return true


## A small regular-expression matcher: . * + ? ^ $ | and \ escapes, with a step budget so that no
## pattern can stall the game. Returns 1 match, 0 no match, -1 too complex.
static func regex_search(re: String, text: String) -> int:
	var budget := [REGEX_BUDGET]
	for alt in re.split("|"):
		var r := _re_search(alt, text, budget)
		if r != 0:
			return r
	return 0


static func _re_search(re: String, text: String, budget: Array) -> int:
	if re.begins_with("^"):
		return _re_here(re, 1, text, 0, budget)
	for i in range(0, text.length() + 1):
		var r := _re_here(re, 0, text, i, budget)
		if r != 0:
			return r
	return 0


static func _re_here(re: String, ri0: int, text: String, ti0: int, budget: Array) -> int:
	var ri := ri0
	var ti := ti0
	while true:
		budget[0] -= 1
		if budget[0] <= 0:
			return -1
		if ri >= re.length():
			return 1
		var c := re[ri]
		var atom_len := 1
		var lit := c
		var any := false
		if c == "\\" and ri + 1 < re.length():
			lit = re[ri + 1]
			atom_len = 2
		elif c == ".":
			any = true
		elif c == "$" and ri == re.length() - 1:
			return 1 if ti == text.length() else 0
		var nxt := ri + atom_len
		if nxt < re.length() and (re[nxt] == "*" or re[nxt] == "+" or re[nxt] == "?"):
			var op := re[nxt]
			var max_k := 0
			while ti + max_k < text.length() and (any or text[ti + max_k] == lit):
				max_k += 1
			if op == "?":
				max_k = mini(max_k, 1)
			var min_k := 1 if op == "+" else 0
			var k := max_k
			while k >= min_k:
				var r := _re_here(re, nxt + 1, text, ti + k, budget)
				if r != 0:
					return r
				k -= 1
			return 0
		if ti < text.length() and (any or text[ti] == lit):
			ri = nxt
			ti += 1
			continue
		return 0
	return 0


func _grep(args: PackedStringArray, input: PackedStringArray, has_input: bool) -> bool:
	var o := _opts("grep", args, "ivcnEh", "")
	if not o["ok"]:
		return false
	var rest: PackedStringArray = o["rest"]
	if rest.is_empty():
		_err("grep: what should I look for? usage: " + str(COMMANDS["grep"][0]))
		return false
	var f: Dictionary = o["flags"]
	var pattern := rest[0]
	var files := rest.slice(1)
	var icase := f.has("i")
	var regex := f.has("E")
	if regex and pattern.length() > MAX_REGEX:
		_err("grep: -E patterns are limited to %d characters" % MAX_REGEX)
		return false
	var needle := pattern.to_lower() if icase else pattern
	var sources: Array = []  # [label, lines]
	if files.is_empty():
		if not has_input:
			_err("grep: no input: give a file, or pipe text in with |")
			return false
		sources.append(["", input])
	else:
		for fp in files:
			var t: Variant = _read("grep", fp)
			if t == null:
				return false
			sources.append([fp, _split_lines(t)])
	var show_name := sources.size() > 1 and not f.has("h")
	var too_complex := false
	for src in sources:
		var count := 0
		var k := 0
		for line: String in src[1]:
			k += 1
			var hay := line.to_lower() if icase else line
			var hit := false
			if regex:
				var r := regex_search(needle, hay)
				if r < 0:
					too_complex = true
				hit = r == 1
			else:
				hit = hay.contains(needle)
			if hit == f.has("v"):
				continue
			count += 1
			if f.has("c"):
				continue
			var prefix := ""
			if show_name:
				prefix += str(src[0]) + ":"
			if f.has("n"):
				prefix += str(k) + ":"
			_emit(prefix + line)
		if f.has("c"):
			_emit((str(src[0]) + ":" if show_name else "") + str(count))
	if too_complex:
		_err("grep: the pattern was too complex for some lines; they were skipped")
	return true


func _find(args: PackedStringArray) -> bool:
	var a := PackedStringArray()
	var name_glob := ""
	var type := ""
	var i := 0
	while i < args.size():
		if args[i] == "-name" or args[i] == "-type":
			if i + 1 >= args.size():
				_err("find: %s needs a value" % args[i])
				return false
			if args[i] == "-name":
				name_glob = args[i + 1]
			else:
				type = args[i + 1]
				if type != "f" and type != "d":
					_err("find: -type is f (files) or d (directories)")
					return false
			i += 2
			continue
		if args[i].begins_with("-"):
			_err("find: unknown option %s (help find)" % args[i])
			return false
		a.append(args[i])
		i += 1
	if a.size() > 1:
		_err("find: one starting directory at a time")
		return false
	var root := _resolve(a[0] if a.size() == 1 else ".")
	var fsys := _c.fs()
	var ri := fsys.lookup(root)
	if ri < 0:
		_err("find: %s: no such directory" % (a[0] if a.size() == 1 else root))
		return false
	var candidates := PackedStringArray([root]) if fsys.is_file(ri) else fsys.all_paths(ri)
	for p in candidates:
		var pi := fsys.lookup(p)
		if type == "f" and not fsys.is_file(pi):
			continue
		if type == "d" and not fsys.is_dir(pi):
			continue
		if name_glob != "" and not TextUtil.glob_match(name_glob, VirtualFS.base_name(p)):
			continue
		_emit(p)
	return true


static func _field(line: String, k: int) -> String:
	var parts := line.split(" ", false)
	return parts[k - 1] if k >= 1 and k <= parts.size() else ""


func _sort(args: PackedStringArray, input: PackedStringArray, has_input: bool) -> bool:
	var o := _opts("sort", args, "rnu", "k")
	if not o["ok"]:
		return false
	var key := 0
	if o["values"].has("k"):
		key = _parse_count("sort", o["values"]["k"])
		if key < 1:
			_err("sort: -k needs a field number from 1")
			return false
	var lines: Variant = _input_lines("sort", o["rest"], input, has_input)
	if lines == null:
		return false
	var arr: Array = Array(lines)
	var numeric: bool = o["flags"].has("n")
	var keyed: Array = []
	for idx in arr.size():
		var s: String = arr[idx]
		var kv := _field(s, key) if key > 0 else s
		keyed.append([kv, s, idx])
	keyed.sort_custom(func(x: Array, y: Array) -> bool:
		if numeric:
			var fx := (x[0] as String).strip_edges().to_float()
			var fy := (y[0] as String).strip_edges().to_float()
			if fx != fy:
				return fx < fy
		elif x[0] != y[0]:
			return x[0] < y[0]
		if x[1] != y[1]:
			return x[1] < y[1]
		return x[2] < y[2])
	if o["flags"].has("r"):
		keyed.reverse()
	var last := ""
	var first := true
	for e in keyed:
		if o["flags"].has("u") and not first and e[1] == last:
			continue
		_emit(e[1])
		last = e[1]
		first = false
	return true


func _uniq(args: PackedStringArray, input: PackedStringArray, has_input: bool) -> bool:
	var o := _opts("uniq", args, "c", "")
	if not o["ok"]:
		return false
	var lines: Variant = _input_lines("uniq", o["rest"], input, has_input)
	if lines == null:
		return false
	var counting: bool = o["flags"].has("c")
	var prev := ""
	var n := 0
	for l: String in lines:
		if n > 0 and l == prev:
			n += 1
			continue
		if n > 0:
			_emit("%7d %s" % [n, prev] if counting else prev)
		prev = l
		n = 1
	if n > 0:
		_emit("%7d %s" % [n, prev] if counting else prev)
	return true


func _wc(args: PackedStringArray, input: PackedStringArray, has_input: bool) -> bool:
	var o := _opts("wc", args, "l", "")
	if not o["ok"]:
		return false
	var files: PackedStringArray = o["rest"]
	var groups: Array = []
	if files.is_empty():
		if not has_input:
			_err("wc: no input: give a file, or pipe text in with |")
			return false
		groups.append(["", input])
	else:
		for fp in files:
			var t: Variant = _read("wc", fp)
			if t == null:
				return false
			groups.append([fp, _split_lines(t)])
	for g in groups:
		var lines: PackedStringArray = g[1]
		var words := 0
		var chars := 0
		for l in lines:
			words += l.split(" ", false).size()
			chars += l.to_utf8_buffer().size() + 1
		var label := (" " + str(g[0])) if str(g[0]) != "" else ""
		if o["flags"].has("l"):
			_emit("%7d%s" % [lines.size(), label])
		else:
			_emit("%7d %7d %7d%s" % [lines.size(), words, chars, label])
	return true


func _cut(args: PackedStringArray, input: PackedStringArray, has_input: bool) -> bool:
	var o := _opts("cut", args, "", "fd")
	if not o["ok"]:
		return false
	if not o["values"].has("f"):
		_err("cut: which fields? usage: " + str(COMMANDS["cut"][0]))
		return false
	var delim := str(o["values"].get("d", " "))
	if delim.length() != 1:
		_err("cut: the delimiter must be one character")
		return false
	var fields := PackedInt32Array()
	for part in str(o["values"]["f"]).split(",", false):
		if part.contains("-"):
			var lo := part.get_slice("-", 0)
			var hi := part.get_slice("-", 1)
			if not lo.is_valid_int() or not hi.is_valid_int() or lo.to_int() < 1 or hi.to_int() < lo.to_int() or hi.to_int() > 64:
				_err("cut: bad field range '%s'" % part)
				return false
			for k in range(lo.to_int(), hi.to_int() + 1):
				fields.append(k)
		elif part.is_valid_int() and part.to_int() >= 1 and part.to_int() <= 64:
			fields.append(part.to_int())
		else:
			_err("cut: bad field '%s'" % part)
			return false
	var lines: Variant = _input_lines("cut", o["rest"], input, has_input)
	if lines == null:
		return false
	for l: String in lines:
		var parts := l.split(delim)
		var picked := PackedStringArray()
		for k in fields:
			if k <= parts.size():
				picked.append(parts[k - 1])
		_emit(delim.join(picked))
	return true


func _diff(args: PackedStringArray) -> bool:
	if args.size() != 2:
		_err("diff: usage: " + str(COMMANDS["diff"][0]))
		return false
	var ta: Variant = _read("diff", args[0])
	if ta == null:
		return false
	var tb: Variant = _read("diff", args[1])
	if tb == null:
		return false
	var a := _split_lines(ta)
	var b := _split_lines(tb)
	var pre := 0
	while pre < a.size() and pre < b.size() and a[pre] == b[pre]:
		pre += 1
	var suf := 0
	while suf < a.size() - pre and suf < b.size() - pre and a[a.size() - 1 - suf] == b[b.size() - 1 - suf]:
		suf += 1
	var ma := a.slice(pre, a.size() - suf)
	var mb := b.slice(pre, b.size() - suf)
	if ma.is_empty() and mb.is_empty():
		_emit("(no differences)", S_DIM)
		return true
	if ma.size() * mb.size() > 160000:
		_err("diff: the files differ in too many places to compare here; use grep")
		return false
	# Longest common subsequence over the differing middle.
	var w := mb.size() + 1
	var dp := PackedInt32Array()
	dp.resize((ma.size() + 1) * w)
	for i in range(ma.size() - 1, -1, -1):
		for j in range(mb.size() - 1, -1, -1):
			if ma[i] == mb[j]:
				dp[i * w + j] = dp[(i + 1) * w + j + 1] + 1
			else:
				dp[i * w + j] = maxi(dp[(i + 1) * w + j], dp[i * w + j + 1])
	_emit("--- " + _resolve(args[0]), S_HEAD)
	_emit("+++ " + _resolve(args[1]), S_HEAD)
	var i := 0
	var j := 0
	var in_hunk := false
	while i < ma.size() or j < mb.size():
		if i < ma.size() and j < mb.size() and ma[i] == mb[j]:
			i += 1
			j += 1
			in_hunk = false
			continue
		if not in_hunk:
			_emit("@@ line %d @@" % (pre + i + 1), S_DIM)
			in_hunk = true
		if j < mb.size() and (i >= ma.size() or dp[i * w + j + 1] >= dp[(i + 1) * w + j]):
			_emit("+ " + mb[j], S_MARK)
			j += 1
		else:
			_emit("- " + ma[i], S_ERROR)
			i += 1
	return true


func _stat(args: PackedStringArray) -> bool:
	if args.size() != 1:
		_err("stat: usage: " + str(COMMANDS["stat"][0]))
		return false
	var path := _resolve(args[0])
	var fsys := _c.fs()
	var i := fsys.lookup(path)
	if i < 0:
		_err("stat: %s: no such file or directory" % args[0])
		return false
	_emit("   file: " + path, S_HEAD)
	if fsys.is_dir(i):
		_emit("   type: directory, %d entries" % fsys.children(i).size())
	else:
		_emit("   type: file, %d bytes, %d lines" % [fsys.size_of(i), _split_lines(fsys.text_of(i)).size()])
	_emit("  owner: " + fsys.owners[i])
	_emit("created: " + TextUtil.format_time(fsys.ctimes[i]))
	_emit("changed: " + TextUtil.format_time(fsys.mtimes[i]))
	var meta := fsys.meta_of(i)
	var keys := meta.keys()
	keys.sort()
	for k in keys:
		_emit("%7s: %s" % [str(k).left(7), meta[k]])
	if fsys.expires[i] >= 0:
		_emit("volatile: lost at case minute %d" % fsys.expires[i], S_ERROR)
	return true


func _hash(args: PackedStringArray) -> bool:
	if args.is_empty():
		_err("hash: usage: " + str(COMMANDS["hash"][0]))
		return false
	for p in args:
		var t: Variant = _read("hash", p)
		if t == null:
			return false
		_emit("sha256  %s  %s" % [(t as String).sha256_text(), _resolve(p)])
	return true


func _decode(args: PackedStringArray, input: PackedStringArray, has_input: bool) -> bool:
	if args.is_empty():
		_err("decode: usage: " + str(COMMANDS["decode"][0]))
		return false
	var scheme := args[0].to_lower()
	var rest := args.slice(1)
	var key := ""
	if scheme in ["caesar", "vigenere", "xor"]:
		if rest.is_empty():
			_err("decode: %s needs a key (help decode)" % scheme)
			return false
		key = rest[0]
		rest = rest.slice(1)
	elif not scheme in ["base64", "b64", "hex", "rot13"]:
		_err("decode: unknown scheme '%s': base64, hex, rot13, caesar, vigenere, xor" % scheme)
		return false
	if rest.size() > 1:
		_err("decode: one file at a time")
		return false
	var lines: Variant = _input_lines("decode", rest, input, has_input)
	if lines == null:
		return false
	var text := "\n".join(lines)
	match scheme:
		"base64", "b64":
			var r := Ciphers.base64_decode(text)
			if not r["ok"]:
				_err("decode: " + str(r["error"]))
				return false
			_emit_all(_split_lines(TextUtil.bytes_to_text(r["bytes"])))
		"hex":
			var r2 := Ciphers.hex_decode(text)
			if not r2["ok"]:
				_err("decode: " + str(r2["error"]))
				return false
			_emit_all(_split_lines(TextUtil.bytes_to_text(r2["bytes"])))
		"rot13":
			_emit_all(_split_lines(Ciphers.rot13(text)))
		"caesar":
			if key.to_lower() == "all":
				var first := _split_lines(text)[0] if not text.is_empty() else ""
				for s in range(1, 26):
					_emit("shift %2d: %s" % [s, Ciphers.caesar(first.left(70), -s)])
			elif key.is_valid_int() and absi(key.to_int()) <= 25:
				_emit_all(_split_lines(Ciphers.caesar(text, -key.to_int())))
			else:
				_err("decode: caesar takes a shift from 1 to 25, or 'all'")
				return false
		"vigenere":
			var r3 := Ciphers.vigenere(text, key, true)
			if not r3["ok"]:
				_err("decode: " + str(r3["error"]))
				return false
			_emit_all(_split_lines(r3["text"]))
		"xor":
			var k := Ciphers.parse_key_hex(key)
			if not k["ok"]:
				_err("decode: " + str(k["error"]))
				return false
			var data := Ciphers.hex_decode(text)
			if not data["ok"]:
				_err("decode: xor reads hex bytes: " + str(data["error"]))
				return false
			_emit_all(_split_lines(TextUtil.bytes_to_text(Ciphers.xor_bytes(data["bytes"], k["bytes"]))))
	return true


func _access(hid: String) -> String:
	var info: Dictionary = _c.host_info[hid]
	match str(info["scope"]):
		"home":
			return "your workstation"
		"in":
			return "open (in scope)"
		"consent":
			return "open (consent given)" if _c.host_open(hid) else "CONSENT NEEDED"
	return "CLOSED (out of scope)"


func _net(args: PackedStringArray) -> bool:
	var sub := args[0] if args.size() > 0 else "hosts"
	if sub == "hosts":
		_emit("%-18s %-15s %-22s %s" % ["HOST", "ADDRESS", "ROLE", "ACCESS"], S_HEAD)
		for hid in _c.host_order:
			var info: Dictionary = _c.host_info[hid]
			var acc := _access(hid)
			var style := S_NORMAL
			if acc.begins_with("CLOSED") or acc.begins_with("CONSENT"):
				style = S_DIM
			var here := " <- you" if hid == _c.current_host else ""
			_emit("%-18s %-15s %-22s %s%s" % [info["name"], info["address"], str(info["role"]).left(22), acc, here], style)
		_emit("Addresses are case data from the client's inventory; nothing is scanned.", S_DIM)
		return true
	if sub == "map":
		var adj := {}
		for l in _c.links:
			for k in 2:
				var a := str(l[k])
				var b := str(l[1 - k])
				var arr: PackedStringArray = adj.get(a, PackedStringArray())
				if not arr.has(b):
					arr.append(b)
				adj[a] = arr
		_emit("case network (links from the client's diagram)", S_HEAD)
		var seen := {}
		_map_walk(CaseState.HOME, adj, seen, "", true, true)
		for hid in _c.host_order:
			if not seen.has(hid):
				_map_walk(hid, adj, seen, "", true, true)
		return true
	_err("net: unknown subcommand '%s' (hosts or map)" % sub)
	return false


func _map_walk(hid: String, adj: Dictionary, seen: Dictionary, indent: String, last: bool, is_root: bool) -> void:
	seen[hid] = true
	var info: Dictionary = _c.host_info[hid]
	var branch := "" if is_root else ("`-- " if last else "|-- ")
	_emit("%s%s%s  %s" % [indent, branch, info["name"], info["address"]])
	var kids := PackedStringArray()
	for k in adj.get(hid, PackedStringArray()):
		if not seen.has(k) and not kids.has(k):
			kids.append(k)
	for k in kids:
		seen[k] = true
	var child_indent := indent if is_root else indent + ("    " if last else "|   ")
	for idx in kids.size():
		_map_walk(kids[idx], adj, seen, child_indent, idx == kids.size() - 1, false)


func _connect(args: PackedStringArray) -> bool:
	if args.size() != 1:
		_err("connect: usage: connect HOST (net lists the hosts)")
		return false
	var hid := _c.find_host(args[0])
	if hid == "":
		_err("connect: no host '%s' in this case's network (net lists them)" % args[0])
		return false
	if hid == _c.current_host:
		_emit("already on " + str(_c.host_info[hid]["name"]), S_DIM)
		return true
	if hid == CaseState.HOME:
		return _disconnect()
	var info: Dictionary = _c.host_info[hid]
	if not _c.host_open(hid):
		if info["scope"] == "consent":
			_err("connect: refused: %s needs its owner's written consent first (ask in mail)" % info["name"])
		else:
			_err("connect: refused: %s is outside the case scope. No authorization, no access." % info["name"])
		return false
	_c.current_host = hid
	_c.cwd = "/"
	_emit("connected to %s (%s): read-only evidence session" % [info["name"], info["address"]], S_HEAD)
	if str(info["desc"]) != "":
		_emit(str(info["desc"]), S_DIM)
	return true


func _disconnect() -> bool:
	if _c.current_host == CaseState.HOME:
		_emit("you are on your workstation", S_DIM)
		return true
	_emit("session on %s closed" % _c.host_info[_c.current_host]["name"], S_DIM)
	_c.current_host = CaseState.HOME
	_c.cwd = CaseState.HOME_DIR
	return true


func _tag(args: PackedStringArray) -> bool:
	if args.is_empty():
		_err("tag: usage: tag FILE[:LINE]  (line numbers: grep -n or cat -n)")
		return false
	var ok := true
	for a in args:
		var path_part := a
		var line := 0
		var colon := a.rfind(":")
		if colon > 0 and a.substr(colon + 1).is_valid_int():
			path_part = a.substr(0, colon)
			line = a.substr(colon + 1).to_int()
			if line < 1:
				_err("tag: line numbers start at 1")
				ok = false
				continue
		var r := _c.tag(_resolve(path_part), line)
		if not r["ok"]:
			_err("tag: " + str(r["error"]))
			ok = false
			continue
		var t: Dictionary = r["tag"]
		var where := "%s:%s%s" % [_c.host_info[t["host"]]["name"], t["path"], (":%d" % line) if line > 0 else ""]
		_emit("E%d tagged  %s  sha256 %s" % [t["n"], where, str(t["sha256"]).left(12)], S_HEAD)
		if t["evidence"] != "":
			_emit("    filed as %s: %s" % [_c.evidence_kind(t["evidence"]).to_upper(), _c.evidence_label(t["evidence"])], S_MARK)
		else:
			_emit("    kept in the case file (not linked to a question)", S_DIM)
	return ok


func _untag(args: PackedStringArray) -> bool:
	if args.size() != 1:
		_err("untag: usage: untag E<n>")
		return false
	var s := args[0].trim_prefix("E").trim_prefix("e")
	if not s.is_valid_int() or not _c.untag(s.to_int()):
		_err("untag: no item %s in the case file" % args[0])
		return false
	_emit("removed " + args[0], S_DIM)
	return true


func _evidence() -> bool:
	if _c.tags.is_empty():
		_emit("the case file is empty: tag FILE[:LINE] adds to it", S_DIM)
		return true
	for t in _c.tags:
		var label := ("[%s] %s" % [_c.evidence_kind(t["evidence"]).to_upper(), _c.evidence_label(t["evidence"])]) if t["evidence"] != "" else "[unlinked]"
		_emit("E%-3d %s  %s:%s%s" % [t["n"], label, _c.host_info[t["host"]]["name"], t["path"], (":%d" % t["line"]) if int(t["line"]) > 0 else ""], S_HEAD if t["evidence"] != "" else S_NORMAL)
		_emit("     " + str(t["text"]).left(110), S_DIM)
	_emit("%d of %d key items found" % [_c.evidence_found.size(), _c.evidence_defs.size()], S_DIM)
	return true


func _timeline() -> bool:
	var rows := _c.timeline()
	if rows.is_empty():
		_emit("no timestamped lines tagged yet: tag log lines that start with a date", S_DIM)
		return true
	for r in rows:
		_emit("E%-3d %-10s %s" % [r["n"], str(_c.host_info[r["host"]]["name"]).left(10), str(r["text"]).left(120)])
	return true


func _notes(args: PackedStringArray) -> bool:
	if args.is_empty():
		if _c.notes.is_empty():
			_emit("no notes yet: notes add TEXT", S_DIM)
		for i in _c.notes.size():
			_emit("%2d  %s" % [i + 1, _c.notes[i]])
		return true
	if args[0] == "add" and args.size() > 1:
		if _c.notes.size() >= CaseState.MAX_NOTES:
			_err("notes: the notebook is full")
			return false
		_c.notes.append(" ".join(args.slice(1)).left(200))
		_emit("note %d saved" % _c.notes.size(), S_DIM)
		return true
	if args[0] == "del" and args.size() == 2 and args[1].is_valid_int():
		var k := args[1].to_int()
		if k >= 1 and k <= _c.notes.size():
			_c.notes.remove_at(k - 1)
			_emit("note %d deleted" % k, S_DIM)
			return true
	_err("notes: usage: " + str(COMMANDS["notes"][0]))
	return false


func _mail(args: PackedStringArray) -> bool:
	var box := _c.inbox()
	if args.is_empty() or args[0] == "list":
		if box.is_empty():
			_emit("no messages", S_DIM)
		for i in box.size():
			var m: Dictionary = box[i]
			var mark := "*" if not m["read"] else " "
			var need := "  [reply needed]" if m["chosen"] == "" and not m.get("choices", []).is_empty() else ""
			_emit("%3d %s %-4s %-16s %s%s" % [i + 1, mark, str(m["channel"]).to_upper(), str(m["from"]).left(16), str(m.get("subject", "")).left(50), need], S_ERROR if need != "" else S_NORMAL)
		return true
	if (args[0] == "read" and args.size() == 2) or (args[0] == "reply" and args.size() == 3):
		if not args[1].is_valid_int() or args[1].to_int() < 1 or args[1].to_int() > box.size():
			_err("mail: no message %s (mail lists them)" % args[1])
			return false
		var m: Dictionary = box[args[1].to_int() - 1]
		if args[0] == "read":
			var r := _c.do_read(m["id"])
			_extra += int(r.get("minutes", 0))
			_emit("From: %s   %s" % [m["from"], str(m["channel"]).to_upper()], S_HEAD)
			if str(m.get("subject", "")) != "":
				_emit("Subject: " + str(m["subject"]), S_HEAD)
			_emit_all(_split_lines(str(m["body"])))
			var choices: Array = m.get("choices", [])
			if m["chosen"] == "" and not choices.is_empty():
				_emit("Reply with: mail reply %s <number>" % args[1], S_ERROR)
				for i in choices.size():
					_emit("  %d) %s" % [i + 1, choices[i]["label"]])
			return true
		var choices2: Array = m.get("choices", [])
		if not args[2].is_valid_int() or args[2].to_int() < 1 or args[2].to_int() > choices2.size():
			_err("mail: that message has no reply %s" % args[2])
			return false
		var r2 := _c.do_choose(m["id"], choices2[args[2].to_int() - 1]["id"])
		if not r2["ok"]:
			_err("mail: " + str(r2["error"]))
			return false
		_extra += int(r2.get("minutes", 0))
		_emit_all(r2["lines"])
		return true
	_err("mail: usage: " + str(COMMANDS["mail"][0]))
	return false


func _report(args: PackedStringArray) -> bool:
	if args.is_empty() or args[0] == "show":
		_emit("REPORT  %s" % _c.mission.get("title", ""), S_HEAD)
		for q in _c.questions:
			_emit("[%s] %s" % [q["id"], q["prompt"]])
			if q["kind"] == "choice":
				var opts: Array = q.get("options", [])
				for i in opts.size():
					_emit("      %d) %s" % [i + 1, opts[i]], S_DIM)
			var given := str(_c.answers.get(q["id"], ""))
			_emit("      answer: " + (given if given != "" else "(none)"), S_MARK if given != "" else S_DIM)
		_emit("report answer ID TEXT | report review (30 min, %d left) | report file" % (CaseState.MAX_REVIEWS - _c.reviews), S_DIM)
		return true
	match args[0]:
		"answer":
			if args.size() < 3:
				_err("report: usage: report answer ID TEXT")
				return false
			var r := _c.do_answer(args[1], " ".join(args.slice(2)))
			if not r["ok"]:
				_err("report: " + str(r["error"]))
				return false
			_emit_all(r["lines"])
			return true
		"review":
			var r2 := _c.do_review()
			if not r2["ok"]:
				_err("report: " + str(r2["error"]))
				return false
			_extra += int(r2["minutes"])
			_emit_all(r2["lines"])
			return true
		"file":
			var r3 := _c.do_file()
			if not r3["ok"]:
				_err("report: " + str(r3["error"]))
				return false
			_emit_all(r3["lines"])
			return true
	_err("report: usage: " + str(COMMANDS["report"][0]))
	return false


func _whoami() -> bool:
	_emit("analyst, Inkwell Desk (incident response), on %s" % _c.host_info[_c.current_host]["name"])
	return true


func _date() -> bool:
	_emit(TextUtil.format_clock(_c.now_unix()))
	_emit("case time used: %s of %s" % [TextUtil.format_duration(_c.clock), TextUtil.format_duration(_c.deadline)], S_DIM)
	return true


func _history() -> bool:
	for i in _c.history.size():
		_emit("%4d  %s" % [i + 1, _c.history[i]])
	return true


func _redirect(target: String, data: PackedStringArray, append: bool) -> bool:
	if _c.current_host != CaseState.HOME:
		_err("write blocked: %s is an evidence host and stays read-only" % _c.host_info[_c.current_host]["name"])
		return false
	var path := _resolve(target)
	if not path.begins_with(CaseState.HOME_DIR + "/") or not MissionSchema.is_valid_path(path):
		_err("write blocked: you can only write files under ~ (%s)" % CaseState.HOME_DIR)
		return false
	var fsys := _c.fs()
	var i := fsys.lookup(path)
	if i >= 0 and fsys.is_dir(i):
		_err("qsh: %s is a directory" % target)
		return false
	var text := "\n".join(data)
	if append and i >= 0:
		var old := fsys.text_of(i)
		text = old + ("\n" if not old.is_empty() and not text.is_empty() else "") + text
	if text.length() > 200000:
		_err("qsh: that file would be too large")
		return false
	if fsys.write_file(path, text, "analyst", _c.now_unix()) < 0:
		_err("qsh: cannot write %s" % target)
		return false
	_add("wrote %d lines to %s" % [data.size(), path], S_DIM)
	return true


## Tab completion: returns {"line": completed line, "options": PackedStringArray}.
static func complete(cs: CaseState, line: String) -> Dictionary:
	var words := line.split(" ")
	var last := words[words.size() - 1]
	var options := PackedStringArray()
	if words.size() == 1:
		for name in ORDER:
			if name.begins_with(last):
				options.append(name)
	else:
		var dir_part := ""
		var base := last
		var slash := last.rfind("/")
		if slash >= 0:
			dir_part = last.substr(0, slash + 1)
			base = last.substr(slash + 1)
		var dir_path := cs.cwd
		if dir_part != "":
			var raw := dir_part
			if raw.begins_with("~"):
				raw = cs.home_path() + raw.substr(1)
			dir_path = VirtualFS.normalize(cs.cwd, raw)
		var fsys := cs.fs()
		var di := fsys.lookup(dir_path)
		if fsys.is_dir(di):
			for k in fsys.children(di):
				var nm: String = fsys.names[k]
				if nm.begins_with(base) and (base.begins_with(".") or not nm.begins_with(".")):
					options.append(dir_part + nm + ("/" if fsys.is_dir(k) else ""))
	if options.is_empty():
		return {"line": line, "options": options}
	var common := options[0]
	for o in options:
		var k := 0
		while k < common.length() and k < o.length() and common[k] == o[k]:
			k += 1
		common = common.substr(0, k)
	words[words.size() - 1] = common
	var done := " ".join(words)
	if options.size() == 1 and not common.ends_with("/"):
		done += " "
	return {"line": done, "options": options}
