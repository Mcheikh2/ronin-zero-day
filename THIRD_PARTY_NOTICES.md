# Third-party notices

Ronin: Zero Day bundles two font families. Everything else in this repository was written for it
(see `LICENSE` and `ASSETS_LICENSE.md`).

## Space Mono

- Files: `assets/fonts/SpaceMono-Regular.ttf`, `assets/fonts/SpaceMono-Bold.ttf`
- Copyright 2016 The Space Mono Project Authors (https://github.com/googlefonts/spacemono)
- Designer: Colophon Foundry
- Licence: SIL Open Font License, Version 1.1. Full text: `assets/fonts/OFL-SpaceMono.txt`
- Source: the google/fonts repository on GitHub, folder `ofl/spacemono` (with its `METADATA.pb`, kept as
  `assets/fonts/METADATA-SpaceMono.pb`). The files are unmodified.
- SHA-256: Regular `95837e182baeeada83368f7748db28357f0a1b75c6b84ff7065b5edf933c8e18`,
  Bold `405e73d41afb7e5906efce206a326af5c956f38e255f35421c260e861e599c59`
- Used for: the interface, the terminal and all headings.

## Literata

- File: `assets/fonts/Literata-Variable.ttf` (the upstream file `Literata[opsz,wght].ttf`, renamed; the
  contents are unmodified)
- Copyright 2017 The Literata Project Authors (https://github.com/googlefonts/literata)
- Designer: TypeTogether
- Licence: SIL Open Font License, Version 1.1. Full text: `assets/fonts/OFL-Literata.txt`
- Source: the google/fonts repository on GitHub, folder `ofl/literata` (with its `METADATA.pb`, kept as
  `assets/fonts/METADATA-Literata.pb`).
- SHA-256: `b41138c9373112f32abb589cc22e8674b06ed4048b0c513be922bdd26f274440`
- Used for: mail, chat, briefs, report questions and the debrief prose.

## Godot Engine (not bundled)

The game runs on Godot Engine 4.5.1 (MIT licence, (c) 2014-present Godot Engine contributors and
(c) 2007-2014 Juan Linietsky, Ariel Manzur; https://godotengine.org/license). The engine is not part of
this repository or of the source archive in `builds/`; you install it yourself.

## RONIN Labs capture addon

`addons/ronin_capture/ronin_capture.gd` is the studio's own screenshot helper, written by RONIN Labs and
copied into this project; it is covered by this repository's MIT licence. It does nothing unless the game
is started with `--ronin-shots=<folder>`.
