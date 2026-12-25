# Security

Ronin: Zero Day is a game about investigating intrusions. It contains no intrusion functionality, and
it is built so that nothing typed in it can reach your computer or a network.

## What the game can and cannot do

- **No network access.** No script uses Godot's networking classes (HTTP, TCP, UDP, WebSocket, ENet,
  WebRTC). Hosts, addresses and "connections" in the game are entries in mission data. Addresses come only
  from the RFC 5737 documentation ranges, which are never routed on the internet.
- **No processes.** No script starts programs, opens URLs or reads environment variables
  (`OS.execute`, `OS.create_process`, `OS.shell_open`, `OS.get_environment` and similar are absent).
- **Files only in two places.** Only the scripts in `src/persist/` touch files. They read `res://` (the
  game's own folder, read-only) and read and write `user://` (the game's user-data folder: settings, saves
  and your own missions). Paths with `..`, drive letters, absolute paths, `file://` or other schemes are
  refused at run time. The in-game terminal's file system is in memory; `>` redirection writes only into the
  analyst's home folder of that in-memory system.
- **Mission files are untrusted data.** They are parsed as JSON only (no objects, no scripts, no
  resources), checked against a closed schema with size limits, and control and bidirectional-override
  characters are removed from every string. Conditions in missions are a small fixed vocabulary, not code;
  the game has no expression evaluator. Mission text is never passed to anything that loads resources:
  where it is shown in a rich-text view (the terminal, the editor's messages) its `[` is escaped, so a
  file in a mission cannot insert markup such as an image tag.
- **Saves are checked.** A save is versioned JSON with a checksum. Loading replays the case from its
  action log and compares the state hash, so a damaged, truncated, wrong-typed or newer file is refused
  with a message instead of being trusted. The checksum is not a secret and does not stop a player who
  edits their own save: such an edit is caught only where the range checks or the replay catch it, and
  text from a save is cleaned of control and direction characters before it is shown. JSON nested more
  than 64 levels deep (missions and saves) is refused before it is walked. Writes go to a temporary
  file first and keep a backup.

## How this is tested

`tests/test_isolation.gd`:

1. scans every game script under `src/`, `scenes/` and `addons/` for process, network, dynamic-code and
   file APIs and for host paths, with two documented exceptions (`src/persist/` and the capture addon,
   which writes screenshots only when the game is started with `--ronin-shots=<folder>`);
2. checks that the file layer refuses host paths, traversal and other schemes;
3. runs every terminal command with hostile arguments (host paths, `res://`, `user://`, `..`, real-looking
   addresses, control characters) and checks that only in-game messages come back;
4. feeds hostile mission data (oversized text, bad paths, non-documentation addresses, control characters)
   and checks that it is refused or neutralised.

`tests/test_missions.gd` also checks that the bundled cases use only documentation addresses and
`.example` domains and contain no names of real attack tooling.

## Reporting a problem

If you find a way for game input (commands, mission files, saves, settings) to reach files outside the
two folders above, start a process, open a network connection or crash the game, please report it
privately: open an issue titled "Security contact request" with no details, and a maintainer will reply
with a private way to send them. Please include the Godot version, your platform and the smallest mission
file or command line that shows the problem.

## Supported versions

Only the latest commit on the main branch is supported. There are no released binaries.
