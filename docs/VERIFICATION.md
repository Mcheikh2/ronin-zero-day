# Verification

This file records what was run to check version 0.1.0, with the commands and results. Everything ran on
2026-12-25 on the build machine (Windows 11 Pro, Ryzen 9 7900X, RTX 5070 Ti; see `docs/PERFORMANCE.md`).
Godot 4.5.1 was always started through the studio's isolation wrapper `tools/godot-iso.sh`
(`$GODOT_ISO`). The wrapper points Godot's `APPDATA` at `<project>/.godot-home/`, so no run read or wrote
the machine owner's own Godot folders. With a plain Godot, replace `bash "$GODOT_ISO"` with `godot`.

## Summary

| Check | Result |
|---|---|
| Import | exit 0, no errors or warnings |
| Full test suite | **102 passed, 0 failed**, 1550 checks, 15.8 s ([`tests/last-run.txt`](../tests/last-run.txt)) |
| Fresh clone of commit `aa614a7`: import, tests, windowed launch | import exit 0; 102 passed, 0 failed; 900 windowed frames, exit 0, no errors |
| The first case played by keyboard and mouse events alone | debrief reached, outcome "recovered" |
| Capture tour, windowed at 1600x900 | 14 screenshots, 0 problems, the whole career to the `zero_day` ending |
| Screenshots opened and checked by eye | 14 of 14 good |
| Mutation checks (a test must fail when the thing it guards is broken) | 4 of 4 failed as they should |
| Release archive unzipped, imported and tested | recorded in `builds/ronin-zero-day/BUILD.txt` of the studio workspace |

## 1. Import

```sh
timeout 300 bash "$GODOT_ISO" --headless --path . --import > scratch/import-final3.txt 2>&1
```

Exit code 0, and no line of its output contains ERROR or WARNING. The game code was final when this ran.

## 2. Test suite

```sh
timeout 400 bash "$GODOT_ISO" --headless --path . -s res://tests/run_tests.gd > tests/last-run.txt 2>&1
```

It started at 14:16 UTC and exited with code 0: **102 passed, 0 failed, 1550 checks, 15.8 s**, with no
ERROR, WARNING or FAIL line. The runner fails a test if the engine reports any error or warning while it
runs.

| Required by the brief | Suite (tests in it) |
|---|---|
| Parser and every command on fixture trees | `test_shell.gd` (15), `test_text_ciphers.gd` (9), `test_vfs.gd` (4) |
| Mission solution checks | `test_missions.gd` (12): every walkthrough on six seeds, full evidence, a wrong accusation fails each case, fictional addresses and domains |
| Branching state | `test_branching.gd` (11) |
| Editor round trip | `test_editor.gd` (6) and `test_ui.gd`'s editor test (make, validate, save, play; import a pasted case) |
| Isolation scan | `test_isolation.gd` (4) |
| Save and load | `test_save_load.gd` (8) |
| Deterministic seeds, with reload continuity | `test_determinism.gd` (6): save and reload after every step continues identically |
| Autoplay of the first mission | `test_autoplay.gd` (4) |
| Campaign: reputation, ranks, offers, endings, dismissal | `test_campaign.gd` (10) |
| Audio checked in numbers | `test_audio.gd` (4), see `docs/AUDIO.md` |
| Every script compiles | `test_scripts.gd` (1) |
| Screens, keyboard and mouse | `test_ui.gd` (8) |

## 3. Played by input

`test_ui.gd` instantiates the real main scene (headless) and pushes key and mouse events into its viewport
with `Viewport.push_input`. They reach the controls through Godot's normal GUI path. Two tests use only
such events:

- `test_input_events_alone_play_the_first_case`: Space twice skips to the title, the focus is on "New
  career", and Enter starts it. Then the whole first case is played. Commands are typed into the terminal
  (at least 15), and messages are opened by clicking them in the mail list. Each reply is chosen by
  moving to its message with Up and Down and pressing its number key. The first written answer is typed
  into its field on the report sheet after a click. The other answers, including the picks from lists,
  are typed as `report answer` commands, and two clicks on the file button file the report. The debrief shows outcome "recovered", and Enter returns to the desk with the case recorded.
- `test_sheets_drag_and_resize_with_the_mouse`: the mail and terminal sheets are dragged by their title
  strip and resized from their corner grip.

These are events sent by a test, not a person at the keyboard. No human has played the game yet.

## 4. Mutation checks

Each check broke what a test guards, confirmed the test failed, then restored the code or data:

| Broken | Test | Result |
|---|---|---|
| The example case's expected outcome set to `traced` | `test_editor.gd` `test_example_missions_validate_and_play` | failed, restored |
| The keyboard-focus fix of D-16 removed | `test_ui.gd` `test_input_events_alone_play_the_first_case` | failed ("Up and Down did not reach rosa1"), restored |
| The resize-corner control of D-17 not yet added | `test_ui.gd` `test_sheets_drag_and_resize_with_the_mouse` | failed: the mail sheet stayed 900x600 instead of 970x630, the terminal 860x560 instead of 930x590; passes with it |
| The imported example's expected outcome set to `traced` in the test | `test_ui.gd` `test_editor_round_trip_from_the_title` | failed, restored |

## 5. Capture tour and screenshots

```sh
timeout 300 bash "$GODOT_ISO" --path . --resolution 1600x900 -- --ronin-shots="$RONIN_ROOT_WIN\\games\\ronin-zero-day\\docs\\screenshots"
```

This ran windowed on the code of commit `4bf703a`. It made 14 shots at 1600x900 with 0 problems and
played the career to the `zero_day` ending (Lead Examiner, 540 xp, reputation city 7, clients 6,
press 7). All 14 PNGs were opened and checked by eye. Two code changes came after that commit: the
editor's import message and the invisible resize-corner control. Neither appears in any frame. The log
is in [`docs/logs/capture-tour-2026-12-25.txt`](logs/capture-tour-2026-12-25.txt), and the frames are
listed in [`docs/screenshots/README.md`](screenshots/README.md).

## 6. Performance

See [`docs/PERFORMANCE.md`](PERFORMANCE.md): frame times from three tour runs, action times, and the
headless timings from the test log.

## 7. Fresh clone

```sh
git clone . scratch/fresh-clone            # commit aa614a7
cd scratch/fresh-clone
timeout 300 bash "$GODOT_ISO" --headless --path . --import
timeout 400 bash "$GODOT_ISO" --headless --path . -s res://tests/run_tests.gd
timeout 120 bash "$GODOT_ISO" --path . --resolution 1600x900 --quit-after 900
```

- Import: exit 0 in 17.2 s, with no ERROR or WARNING line.
- Tests: exit 0, **102 passed, 0 failed, 1550 checks, 16.6 s**.
- A windowed launch of the normal game for 900 frames: exit 0, with no ERROR or WARNING line. No frames
  were captured in this run.

The log is in [`docs/logs/fresh-clone-2026-12-25.txt`](logs/fresh-clone-2026-12-25.txt). The commit after
`aa614a7` adds only this file and that log and updates the manifest and README: no code, test or data
changes.

## 8. Release archive

The source archive in `builds/ronin-zero-day/` (studio workspace, outside this repository) was made with
`git archive` from the final commit. It was then unzipped into a scratch folder, imported and tested
there. `BUILD.txt` in that folder records the commit, the commands and the result, and
`SHA256SUMS.txt` holds the checksums. No executable was exported: the Godot export templates are not
installed on the build machine.

## 9. The hard rule: nothing real

- `test_isolation.gd` scanned 42 game scripts (`src/`, `scenes/`, `addons/`) for 59 forbidden tokens
  (process, network, dynamic code and OS calls, and file access outside `src/persist/` and the capture
  addon): **0 problems**.
- It ran 2088 commands with hostile arguments: every command except `report` and `clear`, which
  `test_shell.gd` covers. The arguments include Windows and Unix host paths, `..` traversal, `res://` and
  `user://` paths, a `file://` URL, a network share, environment variables, shell command substitution and
  separators, loopback and public addresses, terminal escape codes and a bidirectional override. They
  printed 11 762 output lines: **0 leaks**, meaning no line held text from the real files those paths
  name.
- Hostile mission files are refused or neutralised, and the persistence layer refuses host paths.
- `test_missions.gd` checks that every address in every case is in the documentation ranges
  (RFC 5737), that every domain is fictional, and that no case contains real attack tooling.

## 10. Not verified

- Linux and macOS. The CI workflow (`.github/workflows/ci.yml`) is written but has never run.
- Exported executables (export templates not installed).
- A person playing the game, a gamepad, a screen reader.
- Fullscreen and resolution changes on a real window, and the "Save and quit the game" button.
- The sound as heard by a person (it was checked in numbers), loudness in LUFS, and memory use.

## Scratch

The logs this file relies on were copied to `docs/logs/`. The git-ignored `scratch/` folder was deleted
afterwards.
