# Mission format (format_version 1)

A mission (a "case") is one JSON file. The bundled cases are in `missions/` (listed in
`missions/index.json`); your own are in the `missions` folder of the game's user folder, where the editor
saves them as `<id>.json`. `examples/ex_regatta_board.json` is a complete small case that uses most of
what is below; `src/core/mission_schema.gd` is the authority, and every rule here is checked there.

Missions are data, never code: conditions are a closed vocabulary, there is no expression language, and
text is cleaned of control and bidirectional-override characters when the file is loaded.

## Top level

| Key | Type | Required | Notes |
|---|---|---|---|
| `format` | text | yes | Always `"ronin-zero-day-mission"` |
| `format_version` | integer | yes | `1`. Files from a newer version are refused with a message. |
| `id` | id | yes | 1-40 characters of `a-z 0-9 _ -`. User missions are saved as `<id>.json`. |
| `title`, `client` | text | yes | Up to 80 characters each |
| `summary` | text | no | One paragraph for the Cases sheet |
| `order` | 0-999 | no | Position on the Cases sheet (default 100) |
| `final` | bool | no | The campaign's last case: its outcome's `ending` ends the career |
| `requires` | object | no | Campaign offer rule: `completed` (all of these ids), `any_completed`, `rank` (0-3), `rep` (`{"press": 1}`) |
| `start_time` | `"YYYY-MM-DD HH:MM"` | yes | Case time at minute 0 |
| `deadline_minutes` | 30-2880 | no | When the report is filed automatically (default 480) |
| `vars` | list | no | Seeded variables, resolved in order (below) |
| `hosts` | list, 1-12 | yes | The machines (below) |
| `links` | list of `[a, b]` | no | Lines drawn by `net map`; `quire` is the analyst's workstation |
| `messages` | list, 1-60 | yes | Mail and chat (below) |
| `events` | list | no | Things that happen at a minute or when a condition holds |
| `evidence` | list | yes | What counts as proof (below) |
| `questions` | list | yes | The report (below) |
| `outcomes` | list | yes | Checked in order; the first whose `when` holds is the result. The last needs no `when`. |
| `tutorial` | list | no | Ines's notes: `{"text", "done_when": condition}` steps |
| `walkthrough` | list | no | A scripted solution; the editor and the tests play it |

## Variables and templates

Any text can contain `{{name}}`, filled from `vars` when the case is built from its seed. Filters:
`{{t|hm}}` (`HH:MM`), `hms`, `date`, `plus:N` and `minus:N` (minutes), `upper`, `lower`.

| Kind | Example | Value |
|---|---|---|
| `choose` | `{"name": "domain", "choose": ["ardenmi1l.example", "arden-mill.example"]}` | One entry |
| `int` | `{"name": "shift", "int": [3, 9]}` | A whole number in the range |
| `ip` | `{"name": "intruder_ip", "ip": "203.0.113.0/24"}` | An address in a documentation range (only `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`) |
| `time` | `{"name": "login", "time": ["2031-05-10 22:05", "2031-05-10 23:20"]}` | A time with seconds in the range |
| `value` | `{"name": "edit", "value": "{{login\|plus:3}}"}` | Text built from earlier variables |
| `encode` | `{"name": "note", "encode": {"cipher": "caesar", "key": "{{shift}}", "text": "..."}}` | The text run through `caesar`, `rot13`, `vigenere`, `xor` (hex key), `base64` or `hex` |
| `sha256` | `{"name": "h", "sha256": "{{note}}"}` | The SHA-256 of the text |

## Hosts and files

```json
{"id": "results", "name": "results.club", "address": "198.51.100.120", "scope": "in",
 "role": "results server", "desc": "...", "files": [ ... ]}
```

- `scope`: `in` (open to `connect`), `consent` (needs `consent_flag`, a case flag set when the owner
  agrees in writing, usually by an event), `out` (never opens).
- A file: `path` (absolute, `/a/b`), `text` (a string or a list of lines), optional `owner`, `mtime`,
  `ctime`, `meta` (document metadata shown by `stat`), `expires_at` (case minute when a volatile file
  vanishes), `sort_lines` (sort lines by their leading timestamp) and `noise`.
- `noise` adds seeded, harmless log lines: `{"count": 30, "from": time, "to": time, "lines": ["{{t}} ..."],
  "pools": {"who": ["a", "b"], "ip": {"ip": "198.51.100.0/24"}, "n": {"int": [1, 6]}}}`. `{{t}}` is a
  random time in the range; pool names are filled per line.

## Messages

```json
{"id": "marek1", "thread": "marek", "channel": "chat", "from": "Marek Hale", "subject": "The board",
 "at": 8, "when": {"flag": "..."}, "body": "text or a list of lines",
 "choices": [{"id": "copy_first", "label": "...", "reply": "...", "set": {"copied_first": true}, "rep": {"clients": 1}}]}
```

A message is delivered at minute `at` once `when` (optional) holds. Choices are the player's replies: the
reply is added to the thread, `set` sets case flags and `rep` changes reputation.

## Events

```json
{"id": "purge", "at": 40, "when": {"flag": "staff_briefed"},
 "do": [{"delete_file": {"host": "door-sys", "path": "/var/log/car-park.log"}}, {"notice": "..."}]}
```

Actions: `add_file` (`host`, `path`, `text`, `owner`), `delete_file`, `set_flag` (`name`, `value`) and
`notice` (a line in the terminal and a toast).

## Evidence, questions and outcomes

```json
{"id": "ev_login", "host": "results", "path": "/var/log/auth.log",
 "line_contains": "login ok user=ada from={{intruder_ip}}", "label": "...", "kind": "who"}
```

Without `line_contains` the item is the whole file. `kind` is `who`, `how`, `what`, `when`, `where` or
`other` (the evidence board's columns).

```json
{"id": "q_who", "prompt": "Who changed the results?", "kind": "choice", "options": ["...", "..."],
 "answer": ["..."], "evidence": ["ev_login"], "points": 30, "fatal": true}
```

`kind` is `text`, `choice`, `time` (answered as `HH:MM` or a full time) or `number`. `answer` lists the
accepted answers. A right answer earns its `points` (1-50) when its `evidence` is tagged, half without it.
A wrong answer to a `fatal` question is a **wrongful accusation**: the outcome `{"wrongful": true}` applies.

Outcomes: `{"id", "when", "title", "stamp" ("SOLVED", "CLOSED", "FAILED"...), "text", "xp", "rep",
"failed", "campaign_flags", "ending"}`.

## Conditions

`{"flag": name}`, `{"not": c}`, `{"all": [c...]}`, `{"any": [c...]}`, `{"evidence": id}` (tagged),
`{"read": message}`, `{"chose": [message, choice]}`, `{"cmd_used": "connect"}`, `{"clock_at_least": 30}`,
and in outcomes `{"answer_correct": question}`, `{"score_at_least": 80}`, `{"wrongful": true}`,
`{"timed_out": true}`; across the campaign `{"campaign_flag": name}`, `{"rep_at_least": {"city": 2}}`,
`{"rank_at_least": 1}`, `{"completed": mission}`.

## Walkthrough steps

`{"read": message}`, `{"cmd": "connect results.club"}`, `{"tag_grep": [path, text]}` (runs `grep -n` and
tags the first matching line), `{"choose": [message, choice]}`, `{"answer": [question, text or option
number]}`, `{"file": true}` and `{"expect": outcome}`. Text may use `{{variables}}`. In the editor's
Walkthrough tab the same steps are written one per line: `read brief`, `cmd connect results.club`,
`tag_grep /var/log/auth.log | from={{intruder_ip}}`, `choose marek1 copy_first`, `answer q_ip
{{intruder_ip}}`, `file`, `expect restored`.

## Validation

The editor's Validate button (and the tests) check the schema, then build the case on seeds 1, 2 and 3
and check that every evidence line exists after the templates and the noise, that answers are filled
and match their options, and that every address is still in a documentation range; then, if there is a
walkthrough, play it on each seed and check its `expect`. Only a valid mission can be saved.

Limits: 64 000 characters per file, 4 000 noise lines per file and 20 000 per case, 1 500 000 characters of
text per case.
