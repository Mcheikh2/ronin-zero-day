# Verification: Ronin: Zero Day (G07)

* **Date:** 2026-12-25
* **Reviewer:** verify agent, wave 2 (independent review; roles: game QA tester, narrative reviewer,
  defensive security reviewer). The builder's own record of 0.1.0 is `docs/VERIFICATION.md`; this file
  is the independent one.
* **Reviewed commit:** `3276133` (the builder's last, version 0.1.0). The review's fixes are commit
  `e0871e3` (version 0.1.1); this file, the review frames and the manifest updates come in the commit
  after it.
* **Verdict:** **verified with issues.** The builder's claims reproduced from a fresh clone: the import,
  102 of 102 tests, a windowed launch, the capture tour (14 shots, 0 problems, the `zero_day` ending), and
  all 14 screenshots are real captures that match their captions. The review then found five real
  defects behind claims that read as true: `find -name` could freeze the game for seconds to hours, a
  deeply nested mission broke the script engine's call stack, one ordinary editor flow locked a whole
  career out of every save, a typed choice answer could turn into a wrongful accusation the Report sheet
  did not show, and the last case's brief miscounted the cases on some routes. All five are fixed, four
  of them with a test that fails on 0.1.0 (the fifth is text). The docs claimed that edited saves are
  refused; the checksum only catches damage, and the docs now say so. What remains open is of low
  severity, apart from the absence of any human playtest.

## Environment

* Windows 11 Pro (10.0.26300); Godot reported "OpenGL API 3.3.0 NVIDIA 621.40 - Compatibility - Using
  Device: NVIDIA - NVIDIA GeForce RTX 5070 Ti". Windowed runs at 1600x900 unless noted.
* Godot 4.5.1 (`4.5.1.stable.official.f62fdbde1`), always through the studio's isolation wrapper
  `tools/godot-iso.sh` (`$GODOT_ISO`), which points Godot's user data at `.godot-home/` in the working
  folder (git-ignored), never at the user's own `%APPDATA%`.
* The machine was shared with other agents. `bash "$RONIN_ROOT/tools/mem-guard.sh" 3` ran before every
  windowed run and reported 23 to 32 GB free.
* Scratch work went to `scratch/` (git-ignored) and was deleted at the end: a fresh clone, headless probe
  scripts (`scratch/review/probe.gd`, `play.gd`) and their output. The numbers from them are recorded
  below. The windowed review tour is kept in the repository as `tests/review_tour.gd`.

## What was run, and what happened

### Reproducing the builder's claims as a newcomer

| # | Command (project folder unless noted) | Result |
|---|---|---|
| 1 | `git log`, `git status` | branch `master`, 10 commits, HEAD `3276133`, clean tree |
| 2 | `sha256sum -c SHA256SUMS.txt` in `builds/ronin-zero-day/` | all files OK (the builder's 0.1.0 archive) |
| 3 | `git clone . scratch/fresh-clone`, then in the clone `bash "$GODOT_ISO" --headless --path . --import` | exit 0 in 7 s, no errors or warnings |
| 4 | In the clone: `bash "$GODOT_ISO" --headless --path . -s res://tests/run_tests.gd` | **102 passed, 0 failed**, 1550 checks, 15.8 s, exit 0; no engine error or warning in the log (isolation: 42 scripts scanned, 2088 hostile commands, 0 leaks) |
| 5 | In the clone: `bash "$GODOT_ISO" --path . --quit-after 900` (windowed) | ran 900 frames (10 s) from the boot screen, exit 0, no errors, no leak warnings |
| 6 | Opened all 14 PNGs in `docs/screenshots/` | all real captures at 1600x900 that match their captions (details below) |
| 7 | `bash "$GODOT_ISO" --path . --resolution 1600x900 -- --ronin-shots="<abs>/scratch/review/builder-shots"` (the builder's capture tour, run on the fixed code) | 14 shots, "0 problem(s)", ending `zero_day`, Lead Examiner, 540 xp, rep clients 6, city 7, press 7 (as in `14-ending.png`). Idle desk: frame interval mean 5.53 ms (vsync); typing: max 21.83 ms; `Main.act` mean 0.15 / max 0.61 ms over 198 actions |

### Screenshots checked

All 14 frames were opened and looked at: boot (01), title with seed 58350 (02), desk (03), a mail choice
(04), terminal with a base64 decode and a tag (05), evidence board with seven items (06), timeline with
three items (07), report with six answers (08), debrief 100/100 with clients +3 and +70 xp (09), cases
board (10), editor with a validated draft (11), pause (12), settings (13), the ZERO DAY ending with 540 xp
(14). None is blank, black, half drawn or a placeholder. Small things seen in them, none blocking:
evidence card paths are cut off (the E1 file name in 06), `ls -l` misaligns the owner `maint-shared`,
the `net` role column is cut at 22 characters, and the ending line mixes case ("clients +6 · City +7 ·
press +7"). `02-title.png` shows "v0.1.0"; the game now says "v0.1.1".

### Playing and probing beyond the builder's tests

Headless probes (`scratch/review/probe.gd`, `play.gd`, run with `bash "$GODOT_ISO" --headless --path .
-s res://scratch/review/probe.gd -- --only=<part>`; storage redirected to `user://review-tmp/`):

* **Narrative.** Read all five cases' mail, files and outcomes. Played Low Tide (seed 777) with my own
  command sequence, not the walkthrough: the Caesar-6 note in the maintenance home ("MERIDIAN PAYS THE
  SECOND HALF ON THURSDAY"), the volatile session list (session s-4471 on console B with card 0412,
  02:19 to 02:26; gone at case minute 45 with a notice), the schedule diff (01:40 to 03:55), the gate log
  (config write 02:22:20 by `maint-shared`, session s-4471), the card list (0412 reported lost by Saoirse
  Quinn), the badge log and the car park log (Iker Baptiste's plate, 02:01 to 02:37) all point the same
  way, and the statements agree. The clues are readable and fair. One inconsistency: Zero Day's brief
  said Meridian's name had come up "in three cases now", but Zero Day needs only Low Tide and The Quiet
  Ward, and The Flour Invoice never names Meridian; skipping Ink and Source gives two. Fixed (R-05).
  A scan of the mission text found no CVE numbers or real attack-tool names, no real domains and no
  addresses outside the documentation ranges.
* **Determinism.** My own Low Tide command sequence with a reply and a review, seed 31337: the same seed
  gives the same state hash, another seed a different one; saved after 7 actions with
  `SaveStore.encode`/`decode` and reloaded into a new session, the case continued identically.
* **Saves.** A good save loads. Refused with a clear message: empty, cut in half, last byte cut, not
  JSON, an array, wrong format, version as text, as a decimal, as 0, newer (2), xp edited without the
  checksum, payload null, non-UTF-8. With the checksum recomputed after the edit (anyone can: it is a
  SHA-256 of the canonical payload, not a secret): negative xp, reputation 99, an extra action, the
  actions replaced, a decimal seed were refused by the session; **xp 500 (in range) and a direction
  character in a closed case's title loaded.** The docs said edited files are refused; they now say
  what the checksum does and does not catch, and closed-case text is now cleaned (R-06). The atomic
  write left the slot, its `.bak` and no `.tmp`.
* **Settings.** Out-of-range, NaN, unknown keys, garbage lines, `Object(...)` values and duplicate
  sections all fall back to the defaults with the rejections listed.
* **Shell.** The regex step budget holds; pipes over 6 stages, writes outside the home folder (also via
  `~/../../etc`), out-of-scope `connect` (by name and by address) and bad cipher keys are refused. Quirks
  that differ from real tools (left open, low): `grep -E` has no groups and splits on `|` even when
  escaped, and an empty pattern matches nothing (`grep -c ""` prints 0).
* **Defect: `find -name` freezes the game (fixed, R-01).** `find` used Godot's `String.match`, which
  backtracks exponentially. On a 64-letter file name written into the home folder, `find ~ -name` with
  "*a" k times then "b" took: k=2 0.1 ms, 3 0.4, 4 2.9, 5 31.8, 6 369.5, 7 3531 ms, ten times longer per
  star after that. The pattern can be typed, can come from a pasted mission's walkthrough (the editor
  plays it on Validate and Save) or from a save's action log. After the fix: 2.9 ms for k=7 in the
  window, under 1 ms headless for twelve stars.
* **Defect: deep JSON breaks the script engine (fixed, R-02).** Missions nested 100, 500 and 1,000
  levels deep were refused cleanly, but 1,023 levels set off four "Stack underflow! (Engine Bug)" errors
  (`gdscript.h:538 exit_function`), and more appeared later in unrelated code and at exit; 1,100 levels
  were refused by the engine's parser. JSON deeper than 64 levels is now refused before it is walked.
* **Defect: one editor flow locks the career away (fixed, R-03).** A career with the first case solved
  (70 xp), then a practice run of an editor case; after that case was retitled in the editor, the save
  was refused ("the mission 'rv_lab' changed since this save was made, so the case cannot be replayed")
  and the career stayed at 0 xp; after the case was deleted: "the save's case 'rv_lab' is not
  installed". The autosave and every slot saved since hold the same practice case, so the career was
  out of reach. Now the career loads, the case is set aside and a red notice says why.
* **Defect: a typed choice answer becomes a hidden wrongful accusation (fixed, R-04).** `report answer
  q_who 99` stored "99"; the Report sheet showed "(no answer)" while the status counted the question
  answered, and filing scored it as a wrong answer on the fatal question: "Wrongful accusation", a failed
  case. Choice questions now take only an option's number or text.

### After the fixes

| # | Command | Result |
|---|---|---|
| 8 | `bash "$GODOT_ISO" --headless --path . --import` | exit 0; the only warning was about the scratch clone's own `project.godot`, gone with the scratch folder |
| 9 | `bash "$GODOT_ISO" --headless --path . -s res://tests/run_tests.gd > tests/last-run.txt 2>&1` | **107 passed, 0 failed**, 1602 checks, 16.6 s and 21.6 s in two runs, exit 0, no engine errors or warnings. Five new tests: `test_glob_edge_cases_and_speed`, `test_find_name_pattern_cannot_stall_the_game`, `test_deeply_nested_json_is_refused_cleanly`, `test_choice_questions_take_only_their_options`, `test_changed_or_missing_mission_sets_the_case_aside` |
| 10 | The five new and changed test files copied into the 0.1.0 clone, then its suite run | 98 passed, **5 failed**, 24.9 s: the glob test (3,244 ms; `?` did not take a dot and `*` did not match an empty name), the `find` test (4,583 ms), the choice test (all five bad answers stored), the set-aside test (the editor-retitled save refused), and `test_isolation.gd` could not load because it calls `TextUtil.data_depth`, which 0.1.0 does not have (the 0.1.0 failure itself is the probe result above) |
| 11 | `bash "$GODOT_ISO" --path . -s res://tests/review_tour.gd -- --out="<abs>/docs/screenshots"` (windowed, from commit `e0871e3`) | **36 checks passed, 0 failed**, exit 0 in 14 s, no leak warnings; log in `docs/logs/review-tour-2026-12-25.txt`. Four screenshots, opened and checked (`docs/screenshots/README.md`, "Review frames") |

What the review tour did, with key events into the real window: typed four commands into the first case's
terminal (the `find` above in 2.9 ms; the bad choice answer refused in red, nothing stored; `report
answer q_who 1` stored as the option's text); printed 2,000 lines at once (the shell cuts there, the
terminal keeps 1,600 paragraphs); closed the case by its walkthrough; imported a starter case in the
editor, pressed Play, typed a command, retitled and saved the case while its practice was open, saved to
slot 1, pressed Save and quit to title, then Continue: the career came back with its 70 xp and the red
notice; set the resolution to 1280x720 and the interface size to 130 % (the real window resized to
1280x720), opened Low Tide with four sheets, then the pause and settings sheets, and checked that no
button or text field reached outside the window; and finally pressed "Save and quit the game", after
which the process exited and `autosave.json` in the review profile had been written that second (Low
Tide open, 70 xp, The Flour Invoice closed).

Measured in the window: `pwd` took 2 to 4 ms from Enter to its output; printing 2,000 lines took 26, 41
and 46 ms in three runs (one long frame; the terminal appends and trims line by line), after which frames
were back at about 5.7 ms.

### Code, security and licences

* **Architecture.** A clean split: `src/core/` is plain data and logic with no nodes (case = mission +
  seed + action log, replayed for saves), `src/persist/` is the only file access, `src/ui/` draws and
  sends actions through one `Main.act`. The isolation test scans every script for process, network,
  dynamic-code and file APIs.
* **Boundaries checked.** File access stays in `user://` and `res://`; mission text is sanitised and
  escaped before rich text; conditions are a fixed vocabulary; the regex has a step budget. The two
  holes found were resource limits (R-01, R-02), now closed with tests.
* **Licences.** Code MIT (`LICENSE`), original assets CC BY 4.0 (`ASSETS_LICENSE.md`), Space Mono and
  Literata under the SIL OFL 1.1 with their licence texts; the font files' SHA-256 match
  `THIRD_PARTY_NOTICES.md`. The open-source files are all present: README, LICENSE, ASSETS_LICENSE,
  THIRD_PARTY_NOTICES, CHANGELOG, CONTRIBUTING, CODE_OF_CONDUCT, SECURITY, ROADMAP, ARCHITECTURE, issue
  and pull request templates, `.gitignore`, a CI workflow (never run).
* **Design.** The e-ink look is distinctive and consistent: paper ground, two type families, black
  title strips, flat drawn art, a refresh flash. At 130 % in 1280x720 everything fits, though sheets
  open over each other and up to four toasts can cover the lower left of a sheet for five seconds.

## Fixes made by the review (commit `e0871e3`, version 0.1.1)

Each is described with its reason in `docs/DECISIONS.md` (R-01 to R-06) and in `CHANGELOG.md`.

1. **R-01** `find -name`: a linear glob in place of `String.match` (`src/core/text_util.gd`); `?` now
   matches a dot, as in `find`.
2. **R-02** JSON nested more than 64 levels is refused before it is walked (`TextUtil.parse_json`).
3. **R-03** A save whose open case cannot be replayed because its mission changed or is gone, or whose
   practice case does not replay, loads the career and sets the case aside with a red notice
   (`Session.load_save`, `Main.load_from_slot`, `Desktop.toast`).
4. **R-04** Choice questions take only an option's number or text (`CaseState.do_answer`).
5. **R-05** Zero Day's brief: "in more than one case" instead of "in three cases".
6. **R-06** Closed-case text from a save is cleaned of control and direction characters and capped
   (`Campaign.from_dict`).
7. Docs: README, SECURITY, ARCHITECTURE and PLAYING no longer say that edited saves are refused; they say
   what the checksum catches. `ronin.project.json` corrected (tests, claims, untested items, review).

## Open issues

| Severity | Issue |
|---|---|
| medium | No human playtest: difficulty and how readable the clues are for players are unchecked (one reviewer's reading found them fair). |
| low | Printing about 2,000 lines in one command costs one frame of 26 to 46 ms; the terminal appends and trims one line at a time. |
| low | The save checksum is not tamper-proof: an in-range hand edit (for example 500 xp) loads. Documented; the game is single-player. |
| low | qsh differs from real tools: `grep -E` has no groups and splits on an escaped `\|`; an empty pattern matches nothing. |
| low | Cosmetic: evidence card paths cut off, `ls -l` owner column misaligned for `maint-shared`, `net` role column cut at 22 characters, mixed case in the ending's reputation line, toasts can cover part of a sheet. |
| low | Saves from 0.1.0: an open Zero Day case is set aside on load (its brief changed), and an open case holding a typed non-option choice answer no longer replays, so that save is refused as damaged. |
| low | Settings are written without a backup (saves and missions keep one). |
| low | Not exercised: fullscreen, interface sizes 90 % and 115 % on screen, Linux and macOS, other Windows machines; no exported executables (no export templates). |

## Build

`builds/ronin-zero-day/` is rebuilt from the commit that adds this file: the 0.1.0 archive is replaced by
`ronin-zero-day-0.1.1-source.zip`, made with
`git archive --format=zip --prefix=ronin-zero-day-0.1.1/ -o "../../builds/ronin-zero-day/ronin-zero-day-0.1.1-source.zip" HEAD`
in the project folder, next to `LICENSE`, `THIRD_PARTY_NOTICES.md` and `ASSETS_LICENSE.md`. The
archive's commit, its SHA-256 (`SHA256SUMS.txt`) and the result of unzipping it, importing it and running
its tests are in `builds/ronin-zero-day/BUILD.txt`, written after this commit because the archive cannot
contain its own hash.
