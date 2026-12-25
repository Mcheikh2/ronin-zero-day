# Status: Ronin: Zero Day (G07)

**Playable slice, version 0.1.0, 2026-12-25.** The game runs from source with Godot 4.5.1. It has five
campaign cases, a full career with reputation, ranks and endings, a mission editor, saves and settings.
The whole first case was played by keyboard and mouse events in a test. The capture tour plays the whole
career through the same calls the screens make. No person has playtested it yet, and no exported
executable exists, because the export templates are not installed.

## Done

- Research: `research/ronin-zero-day.md` in the studio workspace.
- Simulation in `src/core/` (plain `RefCounted`): virtual file system, qsh shell (31 commands, pipes,
  redirection into home), ciphers, mission schema and seeded builder, case state (clock, volatile files,
  events, scope and consent, evidence with SHA-256, report checks, outcomes), campaign (reputation, ranks,
  offers, endings, dismissal), and a session with event-sourced saves.
- Five campaign cases as JSON with walkthroughs, and one example user case.
- The QUIRE/OS desk with eight sheets, boot, title, debrief and ending screens, pause, settings, load and
  save sheets, toasts, the tutorial and the field guide.
- Persistence: versioned atomic saves with a backup and refusals, `user://settings.cfg`, user missions,
  and a separate profile for the capture tour.
- Sound synthesised in code and measured.
- Tests: 14 suites, 102 tests, 1550 checks, all passing (`tests/last-run.txt`).
- Capture tour: 14 screenshots at 1600x900, frame-time measurements (`docs/PERFORMANCE.md`).
- The open-source package: README, licences, notices, contributing, code of conduct, security,
  changelog, roadmap, architecture, docs, GitHub templates and a CI workflow (written, never run).
- Release: a source archive in `builds/ronin-zero-day/` (see `docs/VERIFICATION.md`).

## Not done

- Exported Windows, Linux or macOS executables (no export templates on the build machine).
- A human playtest, gamepad support, screen-reader support, translations.
- Running the CI workflow; any test on Linux or macOS.

## Next

See `ROADMAP.md`: a playtest with people, exported builds, the first CI run, then gamepad and
screen-reader passes.
