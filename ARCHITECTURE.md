# Architecture

Ronin: Zero Day is a Godot 4.5.1 project in GDScript. It has three layers that never mix:

| Layer | Folder | Rule |
|---|---|---|
| Simulation | `src/core/` | Plain `RefCounted` classes. No nodes, no rendering, no clock, no file, process or network API. Pure functions of mission data, a seed and the player's actions. |
| Persistence | `src/persist/` | The only scripts allowed to touch files, and only `user://` and `res://` paths (checked at run time and by a test). JSON and a small INI reader only. |
| Presentation | `src/ui/`, `src/audio/` | Godot controls and `_draw` code. Reads the simulation and sends it actions through one function, `Main.act`; never changes simulation data directly. |

```mermaid
flowchart LR
  subgraph data[Data]
    MJ[missions/*.json<br/>user://missions/*.json]
  end
  subgraph persist[src/persist]
    FIO[FileIO<br/>res:// read, user:// write, atomic]
    MS[MissionStore]
    SS[SaveStore<br/>versioned, checksum, backup]
    ST[SettingsStore<br/>user://settings.cfg]
    PR[StorageProfile]
  end
  subgraph core[src/core simulation]
    SE[Session<br/>catalog, campaign, open case]
    SCH[MissionSchema<br/>validate + sanitise]
    MB[MissionBuilder<br/>seeded vars, noise logs]
    CS[CaseState<br/>clock, hosts, mail, events,<br/>evidence, report, action log]
    SH[Shell<br/>tokenizer, pipes, commands]
    VFS[VirtualFS<br/>packed arrays]
    CI[Ciphers]
    CO[Conditions]
    CA[Campaign<br/>reputation, ranks, offers]
    MD[MissionDraft<br/>editor model]
    WT[Walkthrough]
  end
  subgraph ui[src/ui + src/audio]
    MAIN[Main<br/>screens, act, settings, saves]
    DESK[Desktop window manager]
    APPS[Terminal, Mail, Evidence, Timeline,<br/>Report, Cases, Editor, Guide]
    SCR[Boot, Title, Debrief, Ending,<br/>Pause, Settings, Slots]
    SND[Sound + Synth]
    TOUR[Tour]
  end
  MJ --> MS --> SCH --> MB --> CS
  FIO --- MS
  FIO --- SS
  FIO --- ST
  SE --> CS
  SE --> CA
  CS --> VFS
  CS --> SH
  SH --> CI
  CS --> CO
  CA --> CO
  MD --> SCH
  MD --> WT
  MAIN -- act --> SE
  APPS -- act --> MAIN
  MAIN -- acted --> APPS
  MAIN --> SS
  MAIN --> ST
  DESK --> APPS
  MAIN --> SND
  TOUR -- same calls as the screens --> APPS
```

## Simulation (`src/core/`)

- **VirtualFS** (`vfs.gd`): one host's file tree as parallel packed arrays (`names`, `parent`, `kind`,
  `content`, `owner`, `mtime`, `ctime`, `flags`) plus a path index. Paths are fictional Unix-like strings;
  nothing in this class can reach a real file. Volatile files carry an expiry minute.
- **Ciphers** (`ciphers.gd`): Caesar, ROT13, Vigenère, XOR with a hex key, base64 and hex, written in
  GDScript so bad input gives a message, never an engine error.
- **Conditions** (`conditions.gd`): a closed vocabulary (`flag`, `not`, `all`, `any`, `evidence`, `read`,
  `chose`, `answer_correct`, `score_at_least`, `wrongful`, `timed_out`, `campaign_flag`, `rep_at_least`,
  `rank_at_least`, `completed`, `cmd_used`, `clock_at_least`) evaluated over plain dictionaries.
- **MissionSchema** (`mission_schema.gd`): validates a mission dictionary (types, ids, references, path
  syntax, documentation addresses, sizes) and strips control and bidirectional-override characters from
  every string. `docs/MISSION_FORMAT.md` documents it.
- **MissionBuilder** (`mission_builder.gd`): turns a validated mission and a seed into a case. Variables are
  resolved in order (`choose`, `int`, `ip`, `time`, `value`, `encode`, `sha256`); `{{name|filter}}`
  templates are filled; `noise` generators add seeded benign log lines, merged by timestamp.
- **CaseState** (`case_state.gd`): the live investigation. Every change goes through `apply(action)`, which
  appends the action to an **action log**: `cmd`, `read`, `choose`, `answer`, `review`, `file`. Commands
  advance a minute-based case clock; the clock releases messages, fires events (new files, deletions,
  flags, notices) and expires volatile files. Tagging evidence records the host, path, line, SHA-256 and
  time. Filing scores answers (full points with their evidence tagged, half without), detects a wrongful
  accusation and picks the first outcome whose condition holds. The deadline files automatically.
- **Shell** (`shell.gd`): tokenizer (quotes, `|`, `>`/`>>` into the analyst's home only), a fixed registry
  of commands mapped to methods, each with a case-minute cost, path resolution clamped at `/`, output
  limits, completion. Commands: `help ls cd pwd cat head tail grep find sort uniq wc cut diff stat hash
  decode net connect disconnect tag untag evidence timeline notes mail report whoami date history clear`.
- **Campaign** (`campaign.gd`): reputation with three groups (clients, city, press; -20 to +20),
  experience and four ranks, completed cases and campaign flags, the offer rules of each mission, endings
  and dismissal after two failures. Each case's seed is derived from the career seed and the mission id.
- **Session** (`session.gd`): the catalog (bundled and user missions), the campaign and the open case;
  starts cases (campaign or practice), routes actions, applies results, and turns all of it into a save
  payload and back (refusing inconsistent payloads).
- **MissionDraft** (`mission_draft.gd`): the editor's model. Validation = schema, then a build check on
  seeds 1-3 (evidence lines exist after templates and noise, answers match options, addresses stay in
  documentation ranges), then the walkthrough played on each seed.
- **Walkthrough** (`walkthrough.gd`): plays scripted steps the way a player would (types `grep -n` and reads
  its output to find the line to tag). Used by the tests, the editor and the capture tour.

### Determinism and saves

A case is a pure function of (mission content, seed, action log). A save stores the campaign, the mission
id and content hash, the seed, the action log and a hash of the case state. Loading rebuilds the case and
replays the log; if the replayed state hash differs, the save is refused with a reason (a practice case
is set aside instead, since it never counts for the career). If the mission changed or is gone (a game
update, or an editor case edited or deleted since), the log cannot be replayed: the career loads, the case
is set aside and `Session.load_notice` says why (review fix R-03 in `docs/DECISIONS.md`). The same mechanism proves that a loaded game continues identically (`test_determinism.gd` saves
and reloads at every step of a case and compares). Random numbers come only from
`RandomNumberGenerator` objects seeded per case and used in a fixed order; `test_determinism.gd` also scans
`src/core/` for clock and unseeded-random calls.

## Persistence (`src/persist/`)

- **FileIO**: the only file access. Reads `res://` and `user://`, writes `user://` only; refuses `..`,
  absolute paths, drive letters, other schemes and control characters. `write_atomic` writes
  `<file>.tmp`, reads it back, keeps the current file as `<file>.bak` (saves and missions; not settings)
  and renames the temporary file into place.
- **SaveStore**: `user://saves/<slot>.json` for `autosave`, `slot1`-`slot3`; JSON with `format`, `version`
  and a `checksum` over the canonical payload. Damaged, truncated, wrong-typed, out-of-range and newer
  files are refused with a message; the backup can be loaded instead. The checksum is not secret: it
  catches damage, and a hand edit that recomputes it is caught only where the range checks or the replay
  catch it. JSON nested more than 64 levels deep is refused before anything walks it (`TextUtil.parse_json`).
- **SettingsStore**: `user://settings.cfg` (volumes, window mode, resolution, interface scale, refresh
  flash, tutorial notes), read by its own INI parser (numbers, booleans, quoted text only) and range-checked.
- **MissionStore**: bundled missions from `res://missions/` (listed in `index.json`), user missions in
  `user://missions/<id>.json`, written through the atomic writer.
- **StorageProfile**: points the three stores at `user://profiles/<name>/` and empties it; the capture
  tour runs in the `capture` profile so it never touches a player's files.

## Presentation (`src/ui/`, `src/audio/`)

- **Main** (`main.gd`, root of `scenes/main.tscn`) owns the Session, the settings, the sound and the
  screens: boot, title, the desk, the debrief and the ending, plus overlays (pause, settings, save slots).
  `act(action)` is the single path for every change to a case; it times the call, emits
  `acted(action, result, prompt_before, notices)`, autosaves every five actions and opens the debrief when
  a report is filed. Main also handles Esc and the Ctrl shortcuts in `_input` (InputMap actions created in
  code), applies settings (bus volumes, interface scale, window mode and size) and saves on window close.
- **Desktop** (`desktop.gd`) is the QUIRE/OS window manager: a status strip (case, case time, deadline,
  mail), a left rail of apps, sheets (`sheet.gd`) that can be focused, dragged, resized and closed, e-ink
  ghost outlines where a sheet was, a dithered shadow, toasts for notices and Ines's tutorial card. The
  keyboard follows the front sheet.
- **Apps** (`src/ui/apps/`): terminal (scrollback in a RichTextLabel with escaped text, history,
  completion), mail and chat (message list, thread, numbered replies), evidence board (WHO/HOW/WHAT
  columns), timeline (custom-drawn), report (fields per question, review, two-step filing), cases (rank,
  reputation bars, offers, practice), mission editor (tabs for hosts and files, mail, evidence, questions,
  walkthrough, JSON; validate, save, play), field guide.
- **Screens** (`src/ui/screens/`): boot (QUIRE/OS self-test), title (career seed, tutorial, continue, load,
  editor, settings, quit), debrief (findings, score, stamp, reputation and experience changes), ending,
  and the overlays.
- **Look** (`palette.gd`, `theme_factory.gd`, `ui_kit.gd`, `art.gd`): the whole Theme is built in code:
  paper `#F3F1EB`, ink `#151515`, greys, one red `#C42B1C`; Space Mono and Literata; a 2x2 checker texture
  tinted for dithered shadows and backdrops; the harbour drawing for the title and ending.
- **Audio** (`src/audio/`): `Synth` renders the effects and the music loop into float buffers (static
  functions, deterministic); `Sound` converts them to 16-bit `AudioStreamWAV`, caches the PCM bytes, renders
  the music on a worker thread, and plays effects on six voices on the `SFX` bus and the loop on `Music`.
- **Tour** (`tour.gd`): runs only with `--ronin-shots=<folder>`. It plays a career with seed 2031 through
  the same calls the screens make (`TerminalApp.submit`, `MailApp.select` and `choose`,
  `ReportApp.set_answer` and `file_report`, the editor's functions, `Main.act`), saves screenshots through
  the capture addon, and prints frame and action timings (`docs/PERFORMANCE.md`).

## Tests (`tests/`)

`run_tests.gd` is a `SceneTree` script: it loads each suite, runs every `test_*` function (awaiting the
ones that need frames), counts checks, and fails a test if the engine prints any error or warning while it
runs (a `Logger` is attached). The exit code is 0 when every test passes and 1 otherwise. Suites: text and ciphers,
virtual file system, shell, isolation, missions, branching, campaign, editor, save and load,
determinism, autoplay, script compilation, audio, UI. The UI suite instantiates `scenes/main.tscn`
headless and drives it with the same calls and with real input events; it writes only under
`user://test-tmp/`.

## Isolation

`tests/test_isolation.gd` scans every script under `src/`, `scenes/` and `addons/` for process, network,
dynamic-code and file APIs and for host paths, with two documented exceptions: `src/persist/` (file access,
`user://` and `res://` only) and the studio capture addon (writes screenshots only when launched with
`--ronin-shots`). A second test feeds hostile arguments (host paths, `res://`, `user://`, `..`, real
addresses, control characters) to every command and checks that only in-game messages come back. See
`SECURITY.md`.
