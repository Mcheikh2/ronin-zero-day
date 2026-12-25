# Architecture

Ronin: Zero Day is a Godot 4.5.1 project in GDScript. It has three layers that never mix:

| Layer | Folder | Rule |
|---|---|---|
| Simulation | `src/core/` | Plain `RefCounted` classes. No nodes, no rendering, no file, process or network API. Pure functions of mission data, a seed and the player's actions. |
| Persistence | `src/persist/` | The only scripts allowed to touch files, and only `user://` and `res://` paths (checked at run time and by a test). JSON and `ConfigFile` only. |
| Presentation | `src/ui/`, `src/audio/` | Godot controls and `_draw` code. Reads the simulation and sends it actions; never changes simulation data directly. |

```mermaid
flowchart LR
  subgraph data[Data]
    MJ[missions/*.json<br/>user://missions/*.json]
  end
  subgraph persist[src/persist]
    MS[MissionStore]
    SS[SaveStore<br/>atomic write + backup]
    ST[SettingsStore<br/>user://settings.cfg]
  end
  subgraph core[src/core simulation]
    SCH[MissionSchema<br/>validate + sanitise]
    MB[MissionBuilder<br/>seeded vars, noise logs]
    CS[CaseState<br/>clock, hosts, mail, events,<br/>evidence, report, action log]
    SH[Shell<br/>tokenizer, pipes, commands]
    VFS[VirtualFS<br/>packed arrays]
    CI[Ciphers]
    CO[Conditions]
    CA[Campaign<br/>reputation, ranks, offers]
    MD[MissionDraft<br/>editor model]
  end
  subgraph ui[src/ui]
    DESK[Desktop window manager]
    APPS[Terminal, Mail, Evidence, Report,<br/>Cases, Mission editor]
    DEB[Debrief, Pause, Settings]
  end
  MJ --> MS --> SCH --> MB --> CS
  CS --> VFS
  SH --> CS
  SH --> CI
  CS --> CO
  CA --> CO
  APPS -- actions --> CS
  APPS --> SH
  MD --> SCH
  MD --> MS
  CS -- action log --> SS
  CA --> SS
  DESK --> APPS
```

## Simulation (`src/core/`)

- **VirtualFS** (`vfs.gd`): one host's file tree as parallel packed arrays (`names`, `parent`, `kind`,
  `content`, `owner`, `mtime`, `ctime`, `flags`) plus a path index. Paths are fictional Unix-like strings;
  nothing in this class can reach a real file. Volatile files carry an expiry minute.
- **Ciphers** (`ciphers.gd`): Caesar, ROT13, Vigenere, XOR with a hex key, base64 and hex, all written in
  GDScript so bad input gives a message, never an engine error.
- **Conditions** (`conditions.gd`): a closed vocabulary (`flag`, `not`, `all`, `any`, `evidence`,
  `answer_correct`, `score_at_least`, `campaign_flag`, `rep_at_least`, `cmd_used`, `clock_at_least`, ...)
  evaluated over plain dictionaries. Mission files cannot run code.
- **MissionSchema** (`mission_schema.gd`): validates a mission dictionary (types, ids, references, path
  syntax, sizes) and strips control and bidirectional-override characters from every string.
- **MissionBuilder** (`mission_builder.gd`): turns a validated mission and a seed into a case. Variables are
  resolved in order (`choose`, `int`, `ip` from a documentation range, `time`, and `encode`, which runs a
  cipher at build time); `{{name}}` templates are filled; `noise` generators add seeded benign log lines,
  merged by timestamp.
- **CaseState** (`case_state.gd`): the live investigation. Every change goes through `apply(action)`,
  which appends the action to an **action log**: `cmd`, `read`, `choose`, `answer`, `review`, `file`.
  Commands advance a minute-based case clock; the clock releases messages, fires events (new files,
  deletions) and expires volatile files. Tagging evidence records the host, path, line, SHA-256 and time.
  Filing the report scores answers against the mission's checks and picks the first outcome whose
  condition holds.
- **Shell** (`shell.gd`): tokenizer (quotes, `|`, `>`/`>>` into the analyst's home only), a fixed registry
  of commands mapped to methods, path resolution clamped at `/`, output limits. Commands: `help ls cd pwd
  cat head tail grep find sort uniq wc cut diff stat hash decode net connect disconnect tag untag evidence
  timeline notes mail report whoami date history clear`.
- **Campaign** (`campaign.gd`): reputation with three groups (clients, city, press), experience and ranks,
  completed cases and campaign flags, the offer rules of each mission, endings and dismissal.
- **MissionDraft** (`mission_draft.gd`): the editor's model; the editor UI calls only these methods, and the
  editor round-trip test calls the same ones.

### Determinism and saves

A case is a pure function of (mission content, seed, action log). A save stores the campaign, the mission
id and content hash, the seed, the action log and a hash of the case state. Loading rebuilds the case and
replays the log; if the mission changed or the replayed state hash differs, the save is refused with a
reason. The same mechanism proves that a loaded game continues identically (tests replay both paths).
Random numbers come only from `RandomNumberGenerator` seeded per case and used in a fixed order.

## Persistence (`src/persist/`)

- **SaveStore**: versioned JSON (`format`, `version`, `checksum` over the canonical payload). Writes go to
  `<slot>.json.tmp`, are read back and parsed, then the current file is kept as `<slot>.json.bak` and the
  temporary file is renamed into place. Damaged, truncated, wrong-typed, out-of-range and newer files are
  refused with a message; the backup can be loaded instead.
- **SettingsStore**: `user://settings.cfg` (volumes, window mode, resolution, interface scale, refresh
  flash). Values are type- and range-checked on load.
- **MissionStore**: bundled missions from `res://missions/`, user missions in `user://missions/` written
  through the same atomic writer.

## Presentation (`src/ui/`)

- `main.gd` owns the screen flow (boot, title, desktop, debrief, ending) and the pause overlay.
- `desktop.gd` is the QUIRE window manager: a status bar, a left app rail, sheets (windows) that can be
  focused, dragged and closed, e-ink "ghost" outlines that fade where a sheet was, and a dithered shadow.
- Apps (`src/ui/apps/`): terminal (custom-drawn scrollback over the Shell), mail and chat with choice
  buttons, evidence board and timeline, report, cases board (offers, rank, reputation), mission editor.
- `theme_factory.gd` builds the whole Theme in code: paper `#F3F1EB`, ink `#151515`, greys from e-ink
  levels, one alert red `#C42B1C`; Space Mono for interface and terminal, Literata for prose.
- `src/audio/` synthesises effects and a music loop into `AudioStreamWAV` at start-up; tests check them
  numerically (peak, DC offset, seam and envelope jumps, loudness).

## Isolation

`tests/test_isolation.gd` scans every script under `src/`, `scenes/` and `addons/` for process, network,
dynamic-code and file APIs and for host paths, with two documented exceptions: `src/persist/` (file access,
`user://` and `res://` only) and the studio capture addon (writes screenshots only when launched with
`--ronin-shots`). A second test feeds hostile arguments (host paths, `res://`, `user://`, `..`, real
addresses, control characters) to every command and checks that only in-game messages come back.
