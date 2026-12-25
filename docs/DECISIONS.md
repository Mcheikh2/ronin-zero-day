# Decisions

Decisions taken while building 0.1.0, in the order they came up, with the reason. All on 2026-12-25.

## D-01 Engine and language

Godot 4.5.1, GDScript only, the Compatibility renderer (OpenGL 3.3). The game is text and flat drawing;
Compatibility runs on the widest range of machines and needs no Vulkan. No GDExtension, no C#.

## D-02 Simulation as plain objects, event-sourced

All rules are `RefCounted` classes in `src/core/` with no nodes, files or clock. A case is a pure function
of (mission content, seed, action log): every change goes through `CaseState.apply(action)`, which appends
to the log. Saves store the log and a hash of the state; loading replays the log and compares the hash.
This gives three things at once: deterministic seeds that can be proven in a test, saves that cannot be
edited into an impossible state, and a mission editor that can play a scripted walkthrough headless.

## D-03 Defender, not intruder; fictional by construction

The player investigates. The shell has reading, searching, decoding and evidence commands, never
scanning, cracking or exploiting. Addresses can only come from the RFC 5737 documentation ranges and
domains end in `.example` (both checked by the schema and the tests). No real exploit names, vulnerability
identifiers, payloads or real attack-tool syntax appear; `test_missions.gd` scans the bundled cases for
a list of such names.

## D-04 One file layer, scanned

Only `src/persist/` touches files, through `FileIO`, which accepts `res://` (read) and `user://` (read and
write) and refuses traversal, absolute paths, drive letters and other schemes. `test_isolation.gd` scans
every script for process, network, dynamic-code and file APIs, so the rule cannot be broken silently. The
capture addon is the one other exception (it writes screenshots only with `--ronin-shots`).

## D-05 Settings parsed by our own reader

`settings.cfg` is INI text, but it is read by a small parser in `SettingsStore` that accepts only numbers,
`true`/`false` and quoted text, then type- and range-checks each value. Godot's `ConfigFile` reads values
with the engine's variant syntax, which is more than a settings file needs from a file a player can edit.
The file is still written in a form `ConfigFile` can read.

## D-06 Missions as JSON with a closed schema

JSON parsed with `JSON` (no objects), validated by `MissionSchema` with size limits, cleaned of control
and bidirectional characters. Conditions are a fixed vocabulary evaluated over dictionaries; there is no
`Expression`. This keeps shared mission files safe to open, and lets the editor explain every error in
words.

## D-07 Seeded cases with noise

Each case resolves its variables (addresses, times, look-alike domains, cipher keys, amounts) from the seed
and adds seeded harmless log lines, merged by timestamp. A replay with another seed is a different
investigation; answers cannot be memorised. Practice replays of solved cases use new seeds and do not
touch the career.

## D-08 Consequences the genre usually skips

Volatile files that expire on the case clock (order of volatility), evidence tags with SHA-256 (chain of
custody, used by the last case), hosts that need written consent or stay out of scope, replies that leak
or destroy evidence, and a wrong accusation as the main way to fail. The deadline files the report as it
stands. Two failed cases end the career.

## D-09 Mission editor that proves a case

The editor validates on seeds 1, 2 and 3 and plays the case's walkthrough on each before it will save.
User missions are practice only: they never change the campaign.

## D-10 Look: an e-ink workstation

Paper `#F3F1EB`, ink `#151515`, greys from e-ink levels, a single red `#C42B1C` for alerts and accusations;
Space Mono for the interface and terminal, Literata for prose. Shadows and the harbour are dithered with a
2x2 checker; sheets flash briefly when they open, like an e-paper refresh (can be turned off). No green on
black, no glow, no rain of characters. All art is drawn in code.

## D-11 Sound made in code

Five effects and a 16-second loop are synthesised into 16-bit PCM at start-up (the music on a worker
thread). The loop's frequencies are multiples of 1/16 Hz so it loops without a seam. The PCM bytes are
cached as plain arrays, not as engine objects, so nothing is reported as leaked at exit. The tests render
every sound and check it in numbers (see `docs/AUDIO.md`).

## D-12 One action path for screens, tests and the tour

`Main.act(action)` is the only way the screens change a case; it emits `acted`, which every sheet listens
to. The tests and the capture tour call the same functions the buttons and keys call, and one UI test
plays the first case with input events only.

## D-13 No vendored studio addons

The studio's wave-1 addons were looked at as references: WorldKit (procedural worlds; HEAD `904b17c` when
looked at, `61dfa0b` when this was written), Behavior and Sim solve problems this game does not have. The
save and narrative addons of this wave (`ronin-save` at `22b1901`, `ronin-narrative` at `7ebede5`) were
being written at the same time and had no README yet, so the game could not depend on them. Its saves
need replay verification and its dialogue is part of the mission data, so it keeps its own small modules.

## D-14 No exported build

The Godot export templates are not installed on the build machine, so no export was attempted. The game is
released as a source archive and runs with Godot 4.5.1 (`godot --path .`).

## D-15 Capture tour in its own profile

`--ronin-shots=<folder>` runs a scripted career through the real screens (seed 2031) and saves frames. It
first switches storage to `user://profiles/capture/` and empties it, so a capture never reads or
overwrites a player's saves, settings or missions.

## D-16 The keyboard follows the front sheet

Found while writing the input-events test: after Ctrl+M the terminal prompt kept the keyboard, so Up, Down
and the number keys went to the terminal instead of the mail. A sheet brought to the front now takes the
focus from the sheet behind, and the mail sheet gives it to its message list. The test fails without the
fix.

## D-17 The resize corner is its own control

Found while writing the drag-and-resize test: dragging a sheet by its title strip worked, but the resize
corner drawn on every sheet did nothing, because the sheet's content fills it up to the frame and took the
press. A small transparent control now sits above the content in that corner and hands its mouse events to
the sheet. It draws nothing, so no frame changes. The test fails without it.
