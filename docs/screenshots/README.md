# Screenshots

There are 14 frames from the builder's capture tour (01 to 14) and four from the independent review
(`review-*.png`, at the end of this page). The 14 tour frames are captures of the running game: Godot
4.5.1, Compatibility renderer, a 1600x900 window on Windows 11. Each was taken on 2026-12-25 from the code
of commit `4bf703a`. They were made by the capture tour, `src/ui/tour.gd`, with the studio's capture
addon `addons/ronin_capture/`. Every PNG was opened and checked by eye after the run: none is blank,
black, half drawn or a placeholder.

The game code changed in two places after `4bf703a`, and neither shows in these frames. The editor now
says "Imported" after a paste (the tour never imports), and a transparent control in each sheet's resize
corner makes the corner work (D-17 in `docs/DECISIONS.md`); it draws nothing.

The review's fixes in 0.1.1 (R-01 to R-06 in `docs/DECISIONS.md`) change none of these 14 frames except
one detail: `02-title.png` shows "v0.1.0" in its bottom line, where the game now says "v0.1.1". The review
ran the capture tour again on the fixed code (before the version number changed): 14 shots, 0 problems,
ending `zero_day`, Lead Examiner, 540 xp, the same as here.

## How they were made

One run makes all 14. From the project folder, on the build machine (Git Bash, with the studio's
helpers loaded by `source "$RONIN_ROOT/tools/env.sh"`):

```sh
timeout 300 bash "$GODOT_ISO" --path . --resolution 1600x900 -- --ronin-shots="$RONIN_ROOT_WIN\\games\\ronin-zero-day\\docs\\screenshots"
```

With a plain Godot 4.5.1 it is:

```sh
godot --path . --resolution 1600x900 -- --ronin-shots="<absolute path of an output folder>"
```

The tour starts a career with seed 2031. It plays the first case through the screens' own calls
(`TerminalApp.submit`, `MailApp.select` and `choose`, `ReportApp.set_answer` and `file_report`) and plays
the other four cases through `Main.act`. It saves a frame at each stop, prints frame-time measurements
(see `docs/PERFORMANCE.md`) and quits. It uses its own emptied storage profile, `user://profiles/capture/`,
so it never touches a player's saves, settings or missions. The run's output is in
[`docs/logs/capture-tour-2026-12-25.txt`](../logs/capture-tour-2026-12-25.txt): 14 shots at 1600x900,
0 problems, ending `zero_day`.

## The frames

| File | What it shows |
|---|---|
| <img src="01-boot.png" width="320" alt="01-boot.png"> `01-boot.png` | Boot screen of QUIRE/OS 4.2, the fictional e-paper forensic workstation: the boot checks ("case networks only; no outside line", "case time, not wall time"), the 16-level grey swatch strip and the progress bar. |
| <img src="02-title.png" width="320" alt="02-title.png"> `02-title.png` | Title screen: New career with its seed box (here a random suggestion, 58350; the tour then starts seed 2031 through the same call as the button), the first-case tutorial toggle, Load, Mission editor, Settings, Quit, and the Port Varrow harbour drawn in code. |
| <img src="03-desktop.png" width="320" alt="03-desktop.png"> `03-desktop.png` | The desk in the first case, The Flour Invoice. The terminal shows `help` and `net`: the two hosts in scope and the bank, out of scope, in grey. Ines's case mail is open in the Mail sheet. The status strip shows the case clock and the deadline, with a toast and Ines's tutorial note (step 3 of 8). |
| <img src="04-mail-choice.png" width="320" alt="04-mail-choice.png"> `04-mail-choice.png` | A branching choice. Rosa Pell asks whether to ring the bank now or wait, and the two numbered replies take the 1 and 2 keys or a click. The status strip says "reply needed". Behind it, the terminal has connected to `mail.pell` and listed Rosa's inbox. |
| <img src="05-terminal.png" width="320" alt="05-terminal.png"> `05-terminal.png` | The terminal mid-investigation. The false invoice mail is read and tagged as evidence E1 with its SHA-256, then its attachment is decoded from base64 to show the new account number. Ines's note points to the next step (`grep -n`). |
| <img src="06-evidence.png" width="320" alt="06-evidence.png"> `06-evidence.png` | The evidence board: seven tagged items under WHO, HOW and WHAT. Each shows its host, file and line, its hash and the case minute it was tagged, and all seven are linked to the case questions. |
| <img src="07-timeline.png" width="320" alt="07-timeline.png"> `07-timeline.png` | The timeline: the three timed items in order (19:05 sign-off, 23:27 password typed into the fake login page, 23:30 sign-in from outside), with the gap between them. |
| <img src="08-report.png" width="320" alt="08-report.png"> `08-report.png` | The report to the client: six questions answered, some typed and some picked from lists, the last one marked ACCUSATION. "Ask Ines to review (30 min)" and "File the report" sit at the bottom. |
| <img src="09-debrief.png" width="320" alt="09-debrief.png"> `09-debrief.png` | The debrief: the SOLVED stamp, outcome "Money recovered", each finding with its points (100/100), and the change to the career (clients +3, +70 experience). |
| <img src="10-cases.png" width="320" alt="10-cases.png"> `10-cases.png` | The cases board after the first case: rank Trainee at 70 of 80 xp, three reputation bars, the solved case open for practice with a new seed, two new cases offered and the fourth still locked. |
| <img src="11-editor.png" width="320" alt="11-editor.png"> `11-editor.png` | The mission editor with a new draft, "The Harbour Lab": one host and its log file, tabs for hosts and files, mail, evidence, questions, walkthrough and JSON. The validation line says it builds on seeds 1, 2 and 3 and its 6-step walkthrough plays through. |
| <img src="12-pause.png" width="320" alt="12-pause.png"> `12-pause.png` | The pause menu (Esc): resume, save, load, settings, field guide, and save and quit. "The case clock only moves when you act." |
| <img src="13-settings.png" width="320" alt="13-settings.png"> `13-settings.png` | Settings: master, music and effects volume, window mode, resolution, interface size, the e-ink refresh flash and the tutorial notes, saved to `settings.cfg` in the user folder. |
| <img src="14-ending.png" width="320" alt="14-ending.png"> `14-ending.png` | The ending after the whole campaign: ZERO DAY, five cases solved at 100/100, Lead Examiner, 540 xp, clients +6, City +7, press +7, career seed 2031. |

## Which frame covers which requirement

| Requirement | Frames |
|---|---|
| Boot and title | 01, 02 |
| Desktop with windows | 03 (also 04 to 08) |
| Terminal mid-investigation | 05 |
| Evidence board or timeline | 06, 07 |
| Mail with a branching choice | 04 |
| Mission editor | 11 |
| Debrief with a reputation change | 09 (and the career's total in 14) |

## Review frames (independent review, wave 2)

Four captures made by the independent review on 2026-12-25 from commit `e0871e3` (version 0.1.1), Godot
4.5.1, Compatibility renderer, Windows 11. They were made by `tests/review_tour.gd`, which drives the real
screens in a window, mostly with key events (commands are typed into the terminal key by key, buttons are
given the keyboard and pressed with Enter), and checks each step: 36 checks, 0 failed. The log is
[`docs/logs/review-tour-2026-12-25.txt`](../logs/review-tour-2026-12-25.txt). The tour uses its own emptied
storage profile, `user://profiles/review/`, and ends by pressing "Save and quit the game" in the pause
menu. Every PNG was opened and checked by eye.

From the project folder, with the studio's helpers loaded (`source "$RONIN_ROOT/tools/env.sh"`):

```sh
bash "$GODOT_ISO" --path . -s res://tests/review_tour.gd -- --out="<absolute path of docs/screenshots>"
```

With a plain Godot 4.5.1: `godot --path . -s res://tests/review_tour.gd -- --out=<absolute folder>`.

| File | What it shows |
|---|---|
| <img src="review-terminal-refusal.png" width="320" alt="review-terminal-refusal.png"> `review-terminal-refusal.png` | 1600x900. The first case's terminal after four typed commands: a file with a 64-letter name written into the home folder; `find ~ -name '*a*a*a*a*a*a*ab'` answered at once (2.9 ms; 3.5 s before fix R-01); `report answer q_who 99` refused in red, "'q_who' is a choice: answer with its number, 1 to 4, or the text of an option" (R-04); `report answer q_who 1` stored as the option's text. |
| <img src="review-load-notice.png" width="320" alt="review-load-notice.png"> `review-load-notice.png` | 1600x900. Continue after a practice case from the editor was retitled while open: the career loads (Trainee, 70 xp, The Flour Invoice solved) and the red notice says the practice case was set aside and why (R-03). Before the fix this autosave, and the slot saved beside it, were refused. The three toasts above it are from the seconds before. |
| <img src="review-130-percent-720p.png" width="320" alt="review-130-percent-720p.png"> `review-130-percent-720p.png` | A real 1280x720 window at interface size 130 %, set through the settings calls: Low Tide open with the terminal, mail, report and evidence sheets. The review's check found no button or text field outside the window. |
| <img src="review-settings-130-percent.png" width="320" alt="review-settings-130-percent.png"> `review-settings-130-percent.png` | The settings sheet at 130 % in the 1280x720 window, opened from the pause menu with the keyboard; it shows the resolution and interface size just chosen, and every control fits. |
