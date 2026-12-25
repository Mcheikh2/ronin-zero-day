# Assets licence

The original art, sound, writing and example content of Ronin: Zero Day are licensed under the
**Creative Commons Attribution 4.0 International licence (CC BY 4.0)**.

Full legal code: <https://creativecommons.org/licenses/by/4.0/legalcode>
Summary: <https://creativecommons.org/licenses/by/4.0/>

Copyright (c) 2026 RONIN Labs.

## What this covers

| Asset | Where it comes from |
|---|---|
| The harbour drawing on the title and ending screens | Drawn with lines and rectangles by `src/ui/art.gd` |
| The QUIRE/OS look: paper, ink and red palette, dithered shadows, sheet frames, boot screen, stamps | Drawn in code by `src/ui/palette.gd`, `src/ui/theme_factory.gd`, `src/ui/sheet.gd`, `src/ui/desktop.gd` and `src/ui/screens/` |
| Sound effects (key, refresh, chime, alert, stamp) and the music loop | Synthesised at start-up by `src/audio/synth.gd` |
| The five campaign cases: their story, characters, mail, chat, logs, documents and questions | `missions/*.json` |
| The example user mission | `examples/ex_regatta_board.json` |
| The application icon | `icon.svg` |
| Screenshots | `docs/screenshots/*.png` |

The scripts themselves are source code under the MIT licence (see `LICENSE`). If you reuse the code,
MIT applies; if you take the pictures, sounds, cases or icon as assets, CC BY 4.0 applies.

Suggested credit: "Ronin: Zero Day by RONIN Labs, CC BY 4.0".

## What this does not cover

The fonts in `assets/fonts/` (Space Mono and Literata) are third-party works under the SIL Open Font
License 1.1. Their licence texts are next to them, and their credits are in `THIRD_PARTY_NOTICES.md`.
