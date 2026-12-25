# Roadmap

Short and honest: what is next, roughly in order. Nothing here is promised by a date.

## Next (0.2)

- **Playtesting with people.** The five cases were solved by scripted walkthroughs and by the author's
  driven runs, not by players. Difficulty, pacing and how readable the clues are need real players.
- **Exported builds.** Add export presets and build Windows, Linux and macOS executables on a machine that
  has the Godot 4.5.1 export templates (they were not installed where 0.1 was made).
- **Run the CI workflow** (`.github/workflows/ci.yml`) for the first time and fix what Linux shows.
- **Gamepad and screen-reader passes.** Keyboard and mouse work everywhere; a gamepad does not, and the
  custom-drawn parts (boot, harbour, timeline) have no accessible descriptions.
- **More hints for stuck players**: a second note from Ines after a long silence, using the existing
  tutorial step conditions.

## Later

- More cases, written with the editor, and a way to share case files between players (import from a
  file picker, not only by pasting JSON).
- A case-file printout: the evidence and timeline exported as a text report in the user folder.
- Translations: all text is in code or mission data; the interface strings would need extracting.
- Optional colour-blind and high-contrast palettes (the art uses one red; it is never the only signal).

## Not planned

- Anything that touches real systems or networks, real exploit names or real attack-tool syntax. See
  `SECURITY.md`.
- Online features, accounts or telemetry.
