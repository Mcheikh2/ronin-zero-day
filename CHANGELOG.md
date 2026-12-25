# Changelog

All notable changes to this project are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); the project uses
[Semantic Versioning](https://semver.org/).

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
