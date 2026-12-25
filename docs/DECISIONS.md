# Decisions

Decisions taken while building 0.1.0, in the order they came up, with the reason. All on 2026-12-25.
The R entries at the end are the fixes of the independent review (verify agent, wave 2) in 0.1.1.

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

## R-01 A linear glob for find -name (review)

`find -name` used Godot's `String.match`, which backtracks exponentially. Measured in the review with a
64-letter file name written into the home folder: a pattern of "*a" seven times then "b" took 3.5 s, and
each further star about ten times longer, so ten stars froze the game for good. The pattern can come from
the keyboard, from a pasted mission's walkthrough (which the editor plays on Validate and Save) and from a
save's action log. `TextUtil.glob_match` now keeps a single backtrack point, so it takes at most pattern
length times name length steps. One visible change: `?` now matches a dot, as in `find`; Godot's
`String.match` never matched a dot with `?`. `test_glob_edge_cases_and_speed` and
`test_find_name_pattern_cannot_stall_the_game` fail on 0.1.0.

## R-02 JSON is limited to 64 levels of nesting (review)

The engine's JSON parser accepts about 1,000 levels. In the review, a mission nested 1,023 levels deep set
off four "Stack underflow (Engine Bug)" errors in the recursive walk that follows parsing, and more of them
appeared later in unrelated calls and at exit: the script call stack's bookkeeping was broken. A pasted
mission is untrusted input, so `TextUtil.parse_json` now measures the depth without recursion and refuses
anything deeper than 64 levels before it is walked. The bundled missions nest far less than that (the test
prints the deepest). `test_deeply_nested_json_is_refused_cleanly`; the run on 0.1.0 is recorded in
`VERIFICATION.md`.

## R-03 An open case that cannot be replayed is set aside, not the whole save (review)

A save holds the open case as its mission id, the mission's hash and the action log. When the mission had
changed, 0.1.0 refused the entire save. That locked a career away in an ordinary flow: play a case from the
editor as practice while a career is open, then change or delete that case in the editor. The autosave and
the slots then all refused to load, with the career's experience behind them. The career is the part that
matters and does not depend on the case, so `Session.load_save` now loads the career and sets the case
aside when its mission changed or is gone, or when a practice case does not replay to its saved state; the
case can be taken again from Cases. `Session.load_notice` says why and the desk shows it as a red notice.
A campaign case that does not replay to its saved state on an unchanged mission is still refused: that file
was altered or damaged. One consequence: a 0.1.0 save with Zero Day open loads with that case set aside,
because R-05 changed its brief. `test_changed_or_missing_mission_sets_the_case_aside` fails on 0.1.0.

## R-04 A choice question takes only its options (review)

`report answer q_who 99` in the terminal stored "99" as the answer to a choice question. The Report sheet
then showed "(no answer)", because no option matched, while filing scored a wrong answer; on the fatal
question that is a wrongful accusation and a failed case the player never saw coming. `CaseState.do_answer`
now takes an option's number or its text (case, spacing and a final full stop aside) and refuses anything
else with a message. A 0.1.0 save whose open case holds such an answer no longer replays to its saved
state; that case's save is refused as damaged. Only saves made with that exact mistake are affected.
`test_choice_questions_take_only_their_options` fails on 0.1.0.

## R-05 Zero Day's brief no longer counts the cases (review)

The brief said "you have seen its name in three cases now". Zero Day needs Low Tide and The Quiet Ward but
not Ink and Source, and The Flour Invoice never names Meridian, so on a career that skips Ink and Source the
player has seen it twice. The line now says "in more than one case", true on every route. It changes the
mission's hash (see R-03 for saves).

## R-06 Closed-case text from a save is cleaned (review)

The checksum of a save can be recomputed by anyone, so a save is not trusted text. The outcome, title and
stamp of each closed case are shown on the Cases board and the ending screen; `Campaign.from_dict` now
removes control and direction characters from them and caps their length (40, 160 and 40 characters)
instead of showing them as written. They are shown in plain labels, so no markup was ever at stake.
