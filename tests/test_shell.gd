## The command parser and every command, on the fixture case's file trees.
extends RefCounted

const H := preload("res://tests/helpers.gd")

var t


func _case(case_seed: int = 5) -> CaseState:
	return CaseState.new(H.fixture(), case_seed)


func test_tokenizer() -> void:
	var r := Shell.tokenize("grep -n \"two words\" 'a b' | sort -r > ~/out.txt")
	t.ok(r["ok"], "parses")
	t.eq(r["stages"].size(), 2, "two stages")
	t.eq(r["stages"][0], PackedStringArray(["grep", "-n", "two words", "a b"]), "quotes keep spaces")
	t.eq(r["redirect"], "~/out.txt", "redirect target")
	t.eq(Shell.tokenize("echo \"a \\\"q\\\" b\"")["stages"][0][1], "a \"q\" b", "escaped quotes")
	t.eq(Shell.tokenize("cat x>>y")["append"], true, "append redirect")
	t.eq(Shell.tokenize("say \"\"")["stages"][0].size(), 2, "empty quoted token kept")
	for bad in ["cat \"open", "| sort", "cat x |", "cat x > ", "cat > a > b", "a | b | c | d | e | f | g", "cat x > y | sort"]:
		t.ok(not Shell.tokenize(bad)["ok"], "refused: " + bad)
	t.ok(not Shell.tokenize("x".repeat(500))["ok"], "too long")
	t.ok(Shell.tokenize("   ")["ok"] and Shell.tokenize("   ")["stages"].is_empty(), "blank line is a no-op")


func test_help_whoami_date_history_clear() -> void:
	var cs := _case()
	t.ok(H.out(cs, "help").contains("decode"), "help lists commands")
	t.ok(H.out(cs, "help grep").contains("usage: grep"), "help for one command")
	t.ok(H.out(cs, "man ls").contains("usage: ls"), "man alias")
	t.ok(not H.run(cs, "help nope")["ok"], "help for unknown command fails")
	t.ok(H.out(cs, "whoami").contains("analyst"), "whoami")
	t.ok(H.out(cs, "date").contains("2031"), "date")
	t.ok(H.out(cs, "history").contains("whoami"), "history")
	t.ok(H.run(cs, "clear")["clear"], "clear asks the UI to clear")
	var r := H.run(cs, "frobnicate")
	t.ok(not r["ok"] and r["lines"][0].contains("command not found"), "unknown command")
	t.eq(r["minutes"], 0, "unknown command costs nothing")


func test_ls_cd_pwd_find() -> void:
	var cs := _case()
	t.eq(H.out(cs, "pwd"), "/home/analyst", "starts in home")
	t.ok(H.out(cs, "ls").contains("README.txt"), "ls home")
	H.run(cs, "connect srv.test")
	t.eq(H.out(cs, "pwd"), "/", "remote starts at /")
	H.run(cs, "cd /home/bo")
	t.ok(not H.out(cs, "ls").contains(".note"), "hidden files need -a")
	t.ok(H.out(cs, "ls -a").contains(".note"), "ls -a")
	var long := H.out(cs, "ls -l /etc")
	t.ok(long.contains("-r--") and long.contains("app.conf.bak"), "ls -l shows read-only files")
	t.ok(not H.run(cs, "cd /nope")["ok"], "cd to missing dir")
	t.ok(not H.run(cs, "cd /etc/app.conf")["ok"], "cd to a file")
	H.run(cs, "cd ../../var/log")
	t.eq(H.out(cs, "pwd"), "/var/log", "relative cd")
	H.run(cs, "cd ~")
	t.eq(H.out(cs, "pwd"), "/", "~ on an evidence host is /")
	var found := H.out(cs, "find / -name *.log")
	t.ok(found.contains("/var/log/auth.log") and found.contains("/var/log/noisy.log") and not found.contains("app.conf"), "find -name")
	t.ok(H.out(cs, "find /etc -type f").contains("/etc/app.conf.bak"), "find -type f")
	t.ok(not H.out(cs, "find / -type d").contains("auth.log"), "find -type d lists directories only")
	t.ok(not H.run(cs, "ls -z")["ok"], "unknown option refused")


func test_cat_head_tail_wc() -> void:
	var cs := _case()
	H.run(cs, "connect srv.test")
	t.eq(H.out(cs, "cat /var/log/auth.log").split("\n").size(), 5, "cat prints every line")
	t.ok(H.out(cs, "cat -n /etc/app.conf").begins_with("    1  mode = night"), "cat -n")
	t.eq(H.out(cs, "head -n 2 /var/log/auth.log").split("\n").size(), 2, "head -n")
	t.eq(H.out(cs, "tail -1 /var/log/auth.log").contains("03:00:00"), true, "tail -1")
	t.eq(H.out(cs, "wc -l /var/log/auth.log").strip_edges(), "5 /var/log/auth.log", "wc -l")
	t.ok(not H.run(cs, "cat /nope")["ok"], "missing file")
	t.ok(not H.run(cs, "cat /etc")["ok"], "directory is not a file")
	t.ok(not H.run(cs, "head -n x /etc/app.conf")["ok"], "bad count")
	t.ok(H.run(cs, "head")["lines"][0].contains("no input"), "no input")


func test_grep_flags() -> void:
	var cs := _case()
	H.run(cs, "connect srv.test")
	t.eq(H.out(cs, "grep fail /var/log/auth.log").split("\n").size(), 2, "plain")
	t.eq(H.out(cs, "grep -c fail /var/log/auth.log"), "2", "-c")
	t.eq(H.out(cs, "grep -v login /var/log/auth.log"), "", "-v")
	t.ok(H.out(cs, "grep -n root /var/log/auth.log").begins_with("4:"), "-n gives line numbers")
	t.eq(H.out(cs, "grep -i FAIL /var/log/auth.log").split("\n").size(), 2, "-i")
	t.eq(H.out(cs, "grep -E \"^2031.*fail.*bo\" /var/log/auth.log").split("\n").size(), 2, "-E with anchors and stars")
	t.eq(H.out(cs, "grep -E \"user=(ana|bo)x?\" /var/log/auth.log"), "", "-E has no groups: literal parentheses")
	t.eq(H.out(cs, "grep -E \"ana|root\" /var/log/auth.log").split("\n").size(), 3, "-E alternation")
	t.ok(H.out(cs, "grep close /etc/app.conf /etc/app.conf.bak").contains("/etc/app.conf.bak:close_at = 01:40"), "several files are labelled")
	var slow := H.run(cs, "grep -E \".*.*.*.*.*.*.*.*.*.*x\" /var/log/noisy.log")
	t.ok(slow["lines"][slow["lines"].size() - 1].contains("too complex"), "pathological pattern is stopped by the step budget")
	t.ok(not H.run(cs, "grep -E " + "a".repeat(70) + " /etc/app.conf")["ok"], "long -E patterns refused")


func test_pipes_sort_uniq_cut() -> void:
	var cs := _case()
	H.run(cs, "connect srv.test")
	var counted := H.out(cs, "grep login /var/log/auth.log | cut -d \" \" -f 5 | sort | uniq -c | sort -r -n")
	var rows := counted.split("\n")
	t.ok(rows[0].strip_edges().begins_with("2"), "pipeline counts users: " + counted)
	t.eq(rows.size(), 3, "three users")
	t.eq(H.out(cs, "cut -f 1,3 -d = /etc/app.conf").split("\n")[1], "close_at ", "cut several fields")
	t.eq(H.out(cs, "sort -k 3 /etc/app.conf").split("\n")[0], "close_at = 03:55", "sort -k")
	t.eq(H.out(cs, "cat /etc/app.conf /etc/app.conf.bak | sort -u").split("\n").size(), 4, "sort -u")
	t.ok(not H.run(cs, "cut /etc/app.conf")["ok"], "cut needs -f")
	t.ok(not H.run(cs, "cut -f 0 /etc/app.conf")["ok"], "fields start at 1")
	var big := H.out(cs, "cat /var/log/noisy.log | sort | head -n 3")
	t.eq(big.split("\n").size(), 3, "sort then head")


func test_diff_stat_hash() -> void:
	var cs := _case()
	H.run(cs, "connect srv.test")
	var d := H.out(cs, "diff /etc/app.conf.bak /etc/app.conf")
	t.ok(d.contains("- close_at = 01:40") and d.contains("+ close_at = 03:55") and d.contains("@@ line 2 @@"), "diff: " + d)
	t.ok(H.out(cs, "diff /etc/app.conf /etc/app.conf").contains("no differences"), "identical")
	var s := H.out(cs, "stat /srv/mail/0134.eml")
	t.ok(s.contains("author: m.vale") and s.contains("created: 2031-01-04 10:00:00") and s.contains("changed: 2031-01-03 10:00:00"), "stat shows metadata and times: " + s)
	t.ok(H.out(cs, "stat /run/sessions").contains("volatile"), "stat warns about volatile files")
	var text: String = cs.fs().text_of(cs.fs().lookup("/etc/app.conf"))
	t.eq(H.out(cs, "hash /etc/app.conf"), "sha256  %s  /etc/app.conf" % text.sha256_text(), "hash is SHA-256 of the content")


func test_decode_every_scheme() -> void:
	var cs := _case()
	H.run(cs, "connect srv.test")
	t.eq(H.out(cs, "decode caesar 3 /home/bo/.note"), "MEET AT PIER NINE", "caesar")
	t.ok(H.out(cs, "decode caesar all /home/bo/.note").contains("shift  3: MEET AT PIER NINE"), "caesar all")
	t.eq(H.out(cs, "decode vigenere LEMON /home/bo/vig.txt"), "ATTACK AT DAWN", "vigenere")
	t.eq(H.out(cs, "decode xor 3c /srv/stage/data.bin"), "id,ward\nHC-1,C\nHC-2,C", "xor")
	t.eq(H.out(cs, "tail -n 1 /srv/mail/0134.eml | decode base64"), "account 88-1043", "base64 from a pipe")
	t.eq(H.out(cs, "decode hex /srv/stage/plain.hex"), "HELLO HEX", "hex")
	t.eq(H.out(cs, "decode rot13 /etc/app.conf").split("\n")[0], "zbqr = avtug", "rot13")
	for bad in ["decode", "decode caesar", "decode caesar 99 /home/bo/.note", "decode vigenere 123 /home/bo/vig.txt", "decode xor zz /srv/stage/data.bin", "decode xor 3c /etc/app.conf", "decode base64 /etc/app.conf", "decode morse /etc/app.conf"]:
		t.ok(not H.run(cs, bad)["ok"], "refused: " + bad)


func test_net_connect_scope_and_consent() -> void:
	var cs := _case()
	var hosts := H.out(cs, "net")
	t.ok(hosts.contains("srv.test") and hosts.contains("CONSENT NEEDED") and hosts.contains("CLOSED"), "net lists access")
	t.ok(H.out(cs, "net map").contains("`-- "), "net map draws links")
	var r := H.run(cs, "connect home-pc.test")
	t.ok(not r["ok"] and r["lines"][0].contains("outside the case scope"), "out-of-scope host refused")
	t.eq(cs.current_host, "quire", "still home")
	t.ok(H.out(cs, "connect laptop.test").contains("consent"), "consent host refused at first")
	t.ok(not H.run(cs, "connect 8.8.8.8")["ok"], "unknown address refused")
	t.ok(not H.run(cs, "connect localhost")["ok"], "localhost is not a case host")
	cs.apply({"type": "choose", "msg": "ask", "choice": "yes"})
	cs.apply({"type": "read", "msg": "consent"})
	t.ok(cs.flags.get("lap_ok", false), "reading the written consent sets the flag")
	t.ok(H.run(cs, "connect laptop.test")["ok"], "consent host opens after consent")
	t.ok(H.out(cs, "cat /home/x/notes.txt").contains("private"), "can read it now")
	H.run(cs, "disconnect")
	t.eq(cs.current_host, "quire", "disconnect returns home")
	t.eq(cs.cwd, "/home/analyst", "home dir")
	H.run(cs, "connect 198.51.100.10")
	t.eq(cs.current_host, "srv", "connect by address")
	H.run(cs, "exit")
	t.eq(cs.current_host, "quire", "exit alias")


func test_tag_evidence_timeline_untag() -> void:
	var cs := _case()
	H.run(cs, "connect srv.test")
	var r := H.run(cs, "tag /var/log/auth.log:4")
	t.ok(r["ok"], "tag a line")
	t.ok("\n".join(r["lines"]).contains("filed as WHO"), "linked to evidence")
	t.ok(cs.evidence_found.has("ev_login"), "evidence found")
	t.ok(not H.run(cs, "tag /var/log/auth.log:4")["ok"], "no double tag")
	t.ok(not H.run(cs, "tag /var/log/auth.log:99")["ok"], "line out of range")
	t.ok(not H.run(cs, "tag /var/log/auth.log:0")["ok"], "line 0 refused")
	t.ok(H.run(cs, "tag /var/log/auth.log:1")["ok"], "unlinked lines can be kept too")
	t.ok(H.out(cs, "evidence").contains("[WHO] Root login from outside"), "evidence list")
	var tl := H.out(cs, "timeline").split("\n")
	t.eq(tl.size(), 2, "timeline has both stamped lines")
	t.ok(tl[0].contains("01:00:00") and tl[1].contains("login ok user=root"), "oldest first")
	t.ok(H.run(cs, "untag E1")["ok"], "untag")
	t.ok(not cs.evidence_found.has("ev_login"), "untagging removes the evidence link")
	t.ok(not H.run(cs, "untag E99")["ok"], "untag missing")
	t.ok(H.run(cs, "tag /run/sessions")["ok"], "whole-file tag matches file evidence")
	t.ok(cs.evidence_found.has("ev_sess"), "volatile evidence preserved")
	t.eq(cs.tags[cs.tags.size() - 1]["sha256"], "s-1 user=root card=0412".sha256_text(), "tag records the file hash")


func test_volatile_expiry_and_events_follow_the_clock() -> void:
	var cs := _case()
	H.run(cs, "connect srv.test")
	t.ok(cs.fs().lookup("/run/sessions") >= 0, "session list exists early")
	while cs.clock < 20:
		H.run(cs, "ls /")
	t.eq(cs.fs().lookup("/run/sessions"), -1, "gone at minute 20")
	t.ok("\n".join(cs.take_notices()).contains("/run/sessions is gone"), "the player is told")
	t.ok(not H.run(cs, "cat /run/sessions")["ok"], "cannot read it any more")
	while cs.clock < 40:
		H.run(cs, "ls /")
	t.ok(H.out(cs, "cat /var/log/late.log").contains("added later"), "event added a file at minute 40")


func test_mail_and_report_commands() -> void:
	var cs := _case()
	var list := H.out(cs, "mail")
	t.ok(list.contains("Fixture brief"), "brief delivered at start")
	H.run(cs, "ls")
	H.run(cs, "ls")
	t.ok(H.out(cs, "mail").contains("[reply needed]"), "chat with a choice arrives at minute 2")
	var read := H.out(cs, "mail read 2")
	t.ok(read.contains("mail reply 2") and read.contains("1) Ask for written consent"), "choices listed")
	t.ok(H.run(cs, "mail reply 2 1")["ok"], "reply")
	t.ok(not H.run(cs, "mail reply 2 1")["ok"], "cannot answer twice")
	t.eq(cs.flags.get("asked"), true, "flag set")
	t.eq(cs.choice_rep["clients"], 1, "reputation from the choice")
	t.ok(not H.run(cs, "mail read 99")["ok"], "missing message")
	var rep := H.out(cs, "report")
	t.ok(rep.contains("[q_addr]") and rep.contains("1) The closing time"), "report lists questions and options")
	H.run(cs, "report answer q_what 1")
	t.eq(cs.answers["q_what"], "The closing time", "choice answered by number")
	H.run(cs, "report answer q_n 3")
	var before := cs.clock
	t.ok(H.out(cs, "report review").contains("1 wrong"), "review counts wrong answers")
	t.eq(cs.clock - before, 30, "review costs 30 minutes")
	t.ok(H.run(cs, "report file")["ok"], "file")
	t.ok(cs.filed, "filed")
	t.ok(not H.run(cs, "ls")["ok"], "a closed case refuses evidence commands")
	t.ok(H.run(cs, "report")["ok"], "but the report can still be read")


func test_redirect_only_into_home() -> void:
	var cs := _case()
	t.ok(H.run(cs, "help > ~/scratch/help.txt")["ok"], "write into home")
	t.ok(H.out(cs, "cat ~/scratch/help.txt").contains("decode"), "written")
	H.run(cs, "whoami >> ~/scratch/help.txt")
	t.ok(H.out(cs, "tail -n 1 ~/scratch/help.txt").contains("analyst"), "append")
	t.ok(not H.run(cs, "help > /etc/motd")["ok"], "outside home blocked")
	t.ok(not H.run(cs, "help > ~/../../etc/x")["ok"], "climbing out of home blocked")
	H.run(cs, "connect srv.test")
	var r := H.run(cs, "cat /etc/app.conf > /tmp/copy")
	t.ok(not r["ok"] and r["lines"][0].contains("read-only"), "evidence hosts are read-only")


func test_notes_and_completion() -> void:
	var cs := _case()
	H.run(cs, "notes add root came from outside")
	t.ok(H.out(cs, "notes").contains("root came from outside"), "notes")
	t.ok(H.run(cs, "notes del 1")["ok"], "delete note")
	t.ok(not H.run(cs, "notes del 7")["ok"], "missing note")
	var c := Shell.complete(cs, "dec")
	t.eq(c["line"], "decode ", "command completion")
	H.run(cs, "connect srv.test")
	c = Shell.complete(cs, "cat /var/log/au")
	t.eq(c["line"], "cat /var/log/auth.log ", "path completion")
	t.eq(Shell.prompt(cs), "srv.test:/ $", "prompt")


func test_command_costs_move_the_clock() -> void:
	var cs := _case()
	var c0 := cs.clock
	H.run(cs, "help")
	t.eq(cs.clock, c0, "help is free")
	H.run(cs, "connect srv.test")
	t.eq(cs.clock, c0 + 5, "connect costs 5")
	H.run(cs, "grep x /etc/app.conf | sort")
	t.eq(cs.clock, c0 + 7, "each command in a pipe costs its time")


## find -name used String.match, which backtracks exponentially: with a 64-letter file name in the home
## folder, "*a" seven times then "b" took 3.5 s and each more star about ten times longer (review).
func test_find_name_pattern_cannot_stall_the_game() -> void:
	var cs := _case()
	H.run(cs, "pwd > ~/" + "a".repeat(64))
	var t0 := Time.get_ticks_msec()
	var out := H.out(cs, "find ~ -name '" + "*a".repeat(7) + "b'")
	var took := Time.get_ticks_msec() - t0
	t.ok(not out.contains("aaaa"), "no match")
	t.ok(took < 250, "find answered in %d ms" % took)
	t.ok(H.out(cs, "find ~ -name '" + "*a".repeat(7) + "'").contains("a".repeat(64)), "the same name matches seven stars")
