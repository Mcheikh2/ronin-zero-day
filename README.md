# Ronin: Zero Day

**A digital forensics puzzle game on a fictional e-ink workstation: read the logs, follow the evidence,
name the right person.**

![The desk in the first case: terminal, mail, status strip and Ines's tutorial note](docs/screenshots/03-desktop.png)

Version 0.1.1 · status: **playable slice** (five cases, a full career with endings, no human playtest
yet) · runs from source with **Godot 4.5.1** · code MIT, original assets CC BY 4.0 · made by RONIN Labs ·
independently reviewed: [VERIFICATION.md](VERIFICATION.md)

## What it is

It is March 2031 and you are the new analyst at the Inkwell Desk, a small incident-response office in Port
Varrow. Clients call when their systems did something they should not have: a bakery paid a false
invoice, a tide gate closed two hours late, a clinic's patient list was sent out, a newspaper's drafts
leaked. You get read-only copies of the machines in scope, the client's mail and chat, a case clock and a
deadline. You work out **what** happened, **how** and **who**, and you file a report. Naming a person
the records do not support fails the case.

Everything happens on QUIRE/OS, a fictional workstation drawn like an e-paper screen. It has a terminal
(qsh) with pipes, a mail and chat sheet, an evidence board, a timeline, the report, the cases board and a
mission editor.

**Nothing in the game touches a real system.** Every command is a function over the game's own
in-memory data. Every address comes from the documentation-only ranges, and every domain ends in
`.example`. The player investigates and never breaks in. A test scans the source and feeds hostile
input to every command to prove this (see [SECURITY.md](SECURITY.md)).

## Why, and for whom

Most terminal games cast the player as the intruder: scan, crack, break in. This one plays the
defender's side, and real defensive rules have consequences in it:

- **order of volatility**: a session list disappears when a controller restarts on the case clock;
- **chain of custody**: tagging records a SHA-256 and the time, and a later case turns on a hash mismatch;
- **scope and consent**: out-of-scope hosts are refused until the client agrees in writing;
- **confidentiality**: what you tell a reporter leaks;
- **preserving evidence**: a client asks you to delete a file;
- **wrongful accusation**: the main way to fail.

Cases are **seeded**. Addresses, times, look-alike domains, cipher keys and hundreds of lines of
harmless log noise change with the seed, so a replay is a new investigation. The **mission editor**
validates a case on three seeds and plays its walkthrough before it saves.

It is for players who like Hacknet-style terminal puzzles and want to investigate rather than break in,
and for students and teachers of digital forensics who want a story to practise in. It has not been
evaluated with learners. It is also for anyone who wants to write cases: a case is one JSON file, and
the editor checks it.

**How it compares.** Hacknet, NITE Team 4 and Cyber Manhunt are well liked, but in all three the player
is the intruder. Reviewers of Hacknet note that it is the same on every play-through, and its mods are
hand-written XML that its own guide calls fragile. Bitburner, the mature open-source game in the field,
is a programming game with a hacking theme. The open-source terminal games on a fictional OS that were
found (Aurora-OS.js and a few small Godot projects) are pre-alpha or early, and none takes the
defender's side. The defensive simulators found (browser SOC trainers) are dashboards with a score, with
no story or characters. This game puts the defender's side in a story, with seeded cases and an editor
that checks them. This is from a survey of 2026-12-25; the reasons for each design choice are in
[docs/DECISIONS.md](docs/DECISIONS.md).

## Screenshots

<table>
<tr>
<td><img src="docs/screenshots/04-mail-choice.png" width="400" alt="Mail with a branching choice"><br>A reply that changes the case: ring the bank now, or wait.</td>
<td><img src="docs/screenshots/05-terminal.png" width="400" alt="Terminal mid-investigation"><br>The terminal: a mail tagged as evidence, its attachment decoded.</td>
</tr>
<tr>
<td><img src="docs/screenshots/06-evidence.png" width="400" alt="Evidence board"><br>The evidence board: WHO, HOW, WHAT, each item with its hash.</td>
<td><img src="docs/screenshots/07-timeline.png" width="400" alt="Timeline"><br>The timeline of tagged lines.</td>
</tr>
<tr>
<td><img src="docs/screenshots/09-debrief.png" width="400" alt="Debrief"><br>The debrief: findings, score and the change in reputation.</td>
<td><img src="docs/screenshots/11-editor.png" width="400" alt="Mission editor"><br>The mission editor, after validating a new case.</td>
</tr>
<tr>
<td><img src="docs/screenshots/02-title.png" width="400" alt="Title screen"><br>The title screen, with the career seed.</td>
<td><img src="docs/screenshots/14-ending.png" width="400" alt="Ending"><br>One of the final case's endings.</td>
</tr>
</table>

All 14 captures and the four made by the independent review, with what each shows and the command that
made them, are in [docs/screenshots/README.md](docs/screenshots/README.md).

## Features

- **Five campaign cases**: The Flour Invoice, Low Tide, The Quiet Ward, Ink and Source, and Zero Day. Each
  has branching replies, several outcomes and a seeded build.
- **qsh, the terminal**: `help ls cd pwd cat head tail grep find sort uniq wc cut diff stat hash decode net
  connect disconnect tag untag evidence timeline notes mail report whoami date history clear`, with pipes,
  `>` into your home folder, history (Up/Down) and completion (Tab).
- **Ciphers for `decode`**: base64, hex, ROT13, Caesar, Vigenère and XOR.
- **A case clock that moves when you act**, with volatile files, timed events, mail that arrives at set
  minutes, and a deadline that files the report as it stands.
- **Evidence board and timeline** built from what you tag; **a report** scored against the case's checks.
  Ines can review it before you file, at a cost of 30 case minutes.
- **Career**: reputation with clients, the City of Varrow and the press; experience and four ranks; case
  offers that depend on both; six endings for the final case. Two failed cases end the career.
- **Mission editor**: hosts and files, mail, evidence, questions, walkthrough and raw JSON, including a
  case pasted in as JSON. It validates on three seeds, saves to your user folder and plays the case as
  practice.
- **Saves**: an autosave and three slots, versioned, with a checksum, written atomically with a backup.
  Damaged, cut-short or newer files are refused with a message, and so is an open case whose replay does
  not match. The checksum catches damage, not a determined edit (anyone can recompute it). If an open
  case's mission changed or was removed since the save, the career loads and that case is set aside.
- **Tutorial**: Ines's notes walk the first case step by step; they can be turned off.
- **Sound**: five effects and a 16-second music loop, synthesised in code and checked in numbers.

## Requirements

- **Godot 4.5.1**, the standard build (not the .NET build): <https://godotengine.org/download/archive/4.5.1-stable/>.
- A GPU with OpenGL 3.3 (the game uses the Compatibility renderer).
- Keyboard and mouse. The layout is made for a 1600x900 window and scales with the window. Only
  1600x900 was checked by eye.
- Nothing else: no network, no accounts, no other downloads.

## Install

There are no exported executables yet (see Limitations). You run the project with Godot:

```sh
git clone <this repository> ronin-zero-day      # or unzip ronin-zero-day-0.1.1-source.zip
cd ronin-zero-day                               # ronin-zero-day-0.1.1 for the zip
godot --headless --path . --import              # first time only: imports the fonts and the icon
```

`godot` stands for the Godot 4.5.1 executable (on Windows, for example,
`Godot_v4.5.1-stable_win64.exe`).

## Launch

```sh
godot --path .
```

Or open the folder in the Godot 4.5.1 editor and press F5. **Run with Godot 4.5.1: `godot --path .`**

## Controls

| Key | Does |
|---|---|
| Ctrl+T, Ctrl+M, Ctrl+E, Ctrl+L, Ctrl+R, Ctrl+K, Ctrl+D, F1 | terminal, mail, evidence, timeline, report, cases, editor, field guide |
| Ctrl+Tab / Ctrl+W | next sheet / close the front sheet |
| Esc | pause menu (or close the top menu) |
| Up/Down, Tab, Page Up/Down | in the terminal: history, completion, scrolling |
| Up/Down, 1 to 4 | in mail: move through messages, pick a reply |
| arrows and Enter | menus |

Everything can also be done with the mouse. Sheets are dragged by their title bar and resized from the
corner. [docs/PLAYING.md](docs/PLAYING.md) explains the desk, the clock, the commands and the career.

## Configuration

**In the game:** Esc, then Settings. You can set master, music and effects volume, windowed or
fullscreen, the resolution (1280x720 to 2560x1440), the interface size (90 % to 130 %), the e-ink refresh
flash and the tutorial notes. Each change is saved at once.

**Files:** the game keeps everything in Godot's user folder for the project:

| System | Folder |
|---|---|
| Windows | `%APPDATA%\Godot\app_userdata\Ronin- Zero Day\` |
| Linux | `~/.local/share/godot/app_userdata/Ronin- Zero Day/` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Ronin- Zero Day/` |

Godot turns the colon of "Ronin: Zero Day" into a dash. Only the Windows folder has been seen in use;
the other two follow Godot's documented rules.

| Inside it | What |
|---|---|
| `settings.cfg` | the settings, an INI file (`[audio] master=0.800` and so on); bad values fall back to defaults |
| `saves/autosave.json`, `saves/slot1.json` to `slot3.json`, each with a `.bak` | saves and their backups |
| `missions/<id>.json` | cases saved from the editor |
| `profiles/capture/` | used only by the capture tour, never by normal play |
| `logs/godot.log` | Godot's own log |

**Command line:** `-- --ronin-shots=<folder>` runs the capture tour (see
[docs/screenshots/README.md](docs/screenshots/README.md)). The game reads no environment variables.

## Writing a case

Open **Mission editor** from the title screen (or press Ctrl+D at the desk). Start from a blank draft or
from one of the campaign cases as a template, then Validate, Save and Play as practice. Cases you make
are practice only: they never change your career. The format is in
[docs/MISSION_FORMAT.md](docs/MISSION_FORMAT.md). [examples/ex_regatta_board.json](examples/ex_regatta_board.json)
is a complete small case, and [examples/README.md](examples/README.md) says how to load it.

## Tests

```sh
godot --headless --path . -s res://tests/run_tests.gd                         # all suites
godot --headless --path . -s res://tests/run_tests.gd -- --only=shell,missions  # some suites
```

The exit code is 0 when every test passes and 1 otherwise. Any engine error or warning printed during a
test fails it. Last full run, 2026-12-25 on Windows 11: **107 passed, 0 failed, 1602 checks, 16.6 s**.
The output is in [tests/last-run.txt](tests/last-run.txt). The builder's checks of 0.1.0 (a fresh clone,
mutation checks, the release archive) are in [docs/VERIFICATION.md](docs/VERIFICATION.md); the independent
review of 0.1.1, with its own fresh clone, probes and windowed tour, is in [VERIFICATION.md](VERIFICATION.md).

The 14 suites cover text and ciphers, the virtual file system, every shell command on fixture trees, the
isolation scan, missions (their solutions, evidence, wrong accusations, fictional addresses), branching,
campaign, the editor round trip, save and load, determinism (including save and reload at every step),
autoplay of the first case, script compilation, audio measurements, and the UI. The UI suite includes
playing the first case, and dragging and resizing sheets, by keyboard and mouse events alone.

## Platforms

| Platform | State |
|---|---|
| Windows 11 (x64) | run, tested (including the first case played by input events) and captured, on one machine |
| Linux | not tested. A CI workflow for Ubuntu is written (`.github/workflows/ci.yml`) but has never run |
| macOS | not tested |
| Web, Android, iOS | not targeted |

## Limitations

- **No exported executables.** The Godot export templates were not installed on the build machine, so the
  release is the source project, run with Godot 4.5.1.
- **No human playtest yet.** Every case is solved by its scripted walkthrough on several seeds. The first
  case was also played by keyboard and mouse events alone in a test, and the capture tour plays the
  whole career. Difficulty and how readable the clues are have not been checked with players.
- Keyboard and mouse only: **no gamepad**. **No screen-reader support**, and the drawn parts (boot,
  harbour, timeline) have no text descriptions.
- English only.
- Five campaign cases. Cases from the editor are practice only.
- Measured on one fast Windows machine only: see [docs/PERFORMANCE.md](docs/PERFORMANCE.md). One frame
  of about 28 ms was seen while typing on that busy machine; the cause was not investigated.
- Loudness is measured as RMS and peak, not LUFS ([docs/AUDIO.md](docs/AUDIO.md)).
- Settings are written atomically but without a backup. Saves and cases keep one.

## Project layout

```
src/core/      the simulation: virtual file system, shell, ciphers, mission schema and builder,
               case state, campaign, session (plain RefCounted classes, no nodes, no files, no clock)
src/persist/   the only file access: saves, settings, user missions, storage profile
src/ui/        the desk, the sheets (src/ui/apps/), the screens (src/ui/screens/), theme, drawing, tour
src/audio/     the synthesiser and the sound player
missions/      the five campaign cases (JSON) and their order
examples/      an example user case
tests/         the headless suites and their runner
addons/        the studio's capture addon (screenshots)
assets/        fonts and their licences
docs/          playing guide, mission format, decisions, audio, performance, verification, screenshots
```

[ARCHITECTURE.md](ARCHITECTURE.md) explains how these fit together.

## Contributing

Cases, bug reports and fixes are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md) and the
[Code of Conduct](CODE_OF_CONDUCT.md). The ground rule is that the game stays defensive and fictional,
and the isolation tests enforce it. Report security problems as described in [SECURITY.md](SECURITY.md).
Plans are in [ROADMAP.md](ROADMAP.md), and changes in [CHANGELOG.md](CHANGELOG.md).

## Licence

- Code: MIT, see [LICENSE](LICENSE).
- Original assets (case writing, drawings made in code, synthesised sound, the icon): CC BY 4.0, see
  [ASSETS_LICENSE.md](ASSETS_LICENSE.md) and [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md).
- Fonts: Space Mono and Literata under the SIL Open Font License 1.1, see
  [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
