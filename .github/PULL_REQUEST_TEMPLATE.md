## What this changes

## Why

## How it was tested

- [ ] `godot --headless --path . --import` ran without errors
- [ ] `godot --headless --path . -s res://tests/run_tests.gd` passes; last line:
      `N passed, 0 failed, ...`
- [ ] New behaviour has a test (or the PR says why not)
- [ ] For visual changes: a screenshot from the running game is attached

## Ground rules (see CONTRIBUTING.md)

- [ ] Commands and missions still touch only in-memory game data; no file, process or network access
      outside `src/persist/`
- [ ] Only documentation addresses, `.example` domains and invented names; no real exploit names,
      vulnerability identifiers, payloads or attack-tool syntax
- [ ] Simulation changes stay in `src/core/` (no nodes, files or clock there)

By opening this pull request I agree that my code is released under the MIT licence and my art, sound and
case writing under CC BY 4.0.
