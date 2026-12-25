# Status: Ronin: Zero Day (G07)

Started 2026-12-25 by the G07 builder agent. Status: **incomplete** (work in progress).

## Plan
1. Research competitors and open-source implementations (research/ronin-zero-day.md).
2. ARCHITECTURE.md: simulation (RefCounted, no Nodes) apart from the UI; persistence modules are the only file I/O.
3. Core: in-memory filesystem, shell parser and commands, ciphers, mission schema, builder (seeded variables, noise logs), case state (messages, events, evidence, report checks), campaign (reputation, ranks, offers).
4. Five missions as JSON data files with walkthroughs used by the tests.
5. Fictional OS UI: boot, title, desktop window manager, terminal, mail and chat, evidence board and timeline, report, cases board, mission editor, pause, settings, debrief.
6. Persistence: versioned atomic saves with backup, settings.cfg, user missions.
7. Tests: parser and commands on fixtures, solution checks, branching, editor round trip, isolation scan, save/load, determinism, autoplay, audio numbers.
8. Capture tour, screenshots, art-direction pass, performance numbers, docs, release folder.

## Next steps
- Research, then core simulation.
