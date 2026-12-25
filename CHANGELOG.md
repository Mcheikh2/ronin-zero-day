# Changelog

All notable changes to this project are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); the project uses
[Semantic Versioning](https://semver.org/).

## [0.1.1] - 2026-12-25

Fixes from the independent review (verify agent, wave 2); see `VERIFICATION.md` and R-01 to R-06 in
`docs/DECISIONS.md`. Each fix has a test that fails on 0.1.0.

### Fixed

- `find -name` could freeze the game: Godot's `String.match` backtracks exponentially, and a pattern such
  as `*a*a*a*a*a*a*ab` against a 64-letter file name took 3.5 s, about ten times longer for each further
  star. The glob is now linear. `?` now matches a dot too, as in `find`.
- JSON nested about 1,000 levels deep (a pasted mission, a save) set off "Stack underflow" engine errors
  that went on to break later script calls. Missions and saves nested more than 64 levels are refused.
- A save whose open case could not be replayed because its mission changed or was removed (a case from
  the editor edited or deleted after a practice run, or a game update) was refused whole, which locked
  the career away. The career now loads and the case is set aside, with a red notice that says why.
- A choice question accepted any text in the terminal (`report answer q_who 99`): the Report sheet then
  showed "(no answer)" while filing counted a wrong answer, a wrongful accusation on the fatal question.
  A choice now takes an option's number or its text and refuses anything else.
- Zero Day's brief said Meridian's name had come up "in three cases", which is wrong on a career that
  skips Ink and Source. It now says "in more than one case".
- Closed-case text read from a save is cleaned of control and direction characters and capped in
  length before the Cases board and the ending screen show it.

### Added

- `tests/review_tour.gd`, the review's windowed tour (key events, checks, four screenshots).

## [0.1.0] - 2026-12-25

First version, built in one day by RONIN Labs. Runs from source with Godot 4.5.1.

### Added

- QUIRE/OS 4.2, a fictional e-ink workstation: boot screen, title, a desk with movable sheets (terminal,
  mail and chat, evidence board, timeline, report, cases, mission editor, field guide), status strip with
  the case clock and deadline, toasts, Ines's tutorial notes, refresh flash.
- qsh, an in-memory terminal with pipes and `>` into the analyst's home: `help ls cd pwd cat head tail grep
  find sort uniq wc cut diff stat hash decode net connect disconnect tag untag evidence timeline notes mail
  report whoami date history clear`, with history (Up/Down) and completion (Tab).
- Ciphers for `decode`: base64, hex, ROT13, Caesar (one shift or all), Vigenère and XOR with a hex key.
- Five campaign cases as JSON data, each with branching replies, several outcomes and a seeded build
  (addresses, times, look-alike domains, cipher keys and benign log noise change with the seed):
  The Flour Invoice, Low Tide, The Quiet Ward, Ink and Source, Zero Day.
- Case rules: a case clock that moves with each command; volatile files that expire; events; scope and
  written consent for hosts; evidence tags with SHA-256 and time; a report scored against the case's
  checks; a wrong accusation fails the case; the deadline files the report.
- Career: reputation with clients, the City of Varrow and the press; experience and four ranks; offers that
  depend on both; six endings for the final case (one of them a failure), and dismissal after two failed
  cases.
- Mission editor: create, edit (hosts and files, mail, evidence, questions, walkthrough, JSON), validate on
  three seeds with the walkthrough played, save to the user folder, play as practice; import a case pasted
  as JSON.
- Saves: an autosave and three slots, versioned JSON with a checksum, atomic writes with a backup, refusal
  of damaged, truncated, wrong-typed, edited or newer files with a message; load from backup.
- Settings in `user://settings.cfg`: master, music and effects volume, window mode, resolution, interface
  size, refresh flash, tutorial notes.
- Synthesised sound effects and a 16-second music loop, checked in numbers by the tests.
- Headless test suites (text and ciphers, virtual file system, shell, isolation, missions, branching,
  campaign, editor, save and load, determinism, autoplay, script compilation, audio, UI), a capture tour
  for screenshots and performance numbers.
- An example user mission, `examples/ex_regatta_board.json`.
