# Contributing

Thanks for wanting to help. Cases, bug reports and fixes are all welcome.

## Ground rules

1. **Defensive and fictional, always.** The player investigates; they never break in. Commands work only
   on the game's own in-memory data. Do not add anything that touches real files, processes or networks,
   and do not add real exploit names, vulnerability identifiers, payloads or the syntax of real attack
   tools. `tests/test_isolation.gd` checks the source and the bundled cases for this; a contribution that
   needs it relaxed will not be merged.
2. **Fictional data only.** Addresses come from the documentation ranges `192.0.2.0/24`, `198.51.100.0/24`
   and `203.0.113.0/24`; domains end in `.example`; people, companies and places are invented.
3. **Simulation apart from the screens.** Game rules live in `src/core/` (plain `RefCounted` classes, no
   nodes, no files, no clock). Only `src/persist/` touches files. See `ARCHITECTURE.md`.
4. **Every change keeps the tests green**, and a new behaviour comes with a test.

## Setting up

You need Godot 4.5.1 (the standard build). From the repository folder:

```sh
godot --headless --path . --import                         # once, and after adding fonts or images
godot --headless --path . -s res://tests/run_tests.gd      # all suites; exits 0 if all pass, else 1
godot --headless --path . -s res://tests/run_tests.gd -- --only=shell,missions   # some suites
godot --path .                                             # play
```

The test runner fails a test on any engine error or warning printed while it runs, so a clean run prints
only `ok` lines and the measurements.

## Adding a case

The easiest way is the in-game editor (title screen, "Mission editor"): it validates the case on three
seeds, plays its walkthrough, saves it to your user folder and lets you play it as practice. Its JSON tab
shows the file. `docs/MISSION_FORMAT.md` describes every field, and `examples/ex_regatta_board.json` is a
complete small case.

To propose a case for the campaign, add the file to `missions/` and its name to `missions/index.json`, give
it a walkthrough that reaches its best outcome, and run the tests: `test_missions.gd` builds every bundled
case on several seeds, plays its walkthrough, tags all its evidence, checks that a wrong accusation fails
it and that its addresses and domains are fictional.

## Adding a command

Commands are entries in `Shell.COMMANDS` (usage, description, case minutes) mapped to a method in
`src/core/shell.gd`. A command reads only the case's virtual file systems and state. Add it to the tests in
`tests/test_shell.gd`, including hostile arguments (the isolation suite runs every command with them).

## Pull requests

- One topic per pull request, with a short description of what changed and how you tested it.
- Run the full suite and paste the last line (`N passed, 0 failed, ...`).
- For visual changes, attach a screenshot from the running game (see `docs/screenshots/README.md` for the
  capture tour).
- By contributing you agree that your code is released under the MIT licence and your art, sound and case
  writing under CC BY 4.0, as described in `LICENSE` and `ASSETS_LICENSE.md`.

Please follow the [Code of Conduct](CODE_OF_CONDUCT.md).
