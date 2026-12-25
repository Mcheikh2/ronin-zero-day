# Performance

What was measured, how, and the numbers. Everything comes from one machine on 2026-12-25. Anything not
measured is listed at the end as "not recorded".

## Machine

| | |
|---|---|
| OS | Windows 11 Pro (10.0.26300) |
| CPU | AMD Ryzen 9 7900X, 12 cores, 24 threads |
| Memory | 63.2 GB |
| GPU | NVIDIA GeForce RTX 5070 Ti, driver 621.40 |
| Engine | Godot 4.5.1 stable (official), Compatibility renderer (OpenGL 3.3) |
| Window | 1600x900, windowed, vsync on |

The display paced frames at about 180 Hz: the mean frame interval was 5.5 ms whenever a frame's work
fitted. **The machine was shared**: other agents were compiling and running their own projects while
these numbers were taken, so the maxima and the spread between runs are partly other programs' load.

## How it is measured

### Frame times in the running game

The capture tour (`src/ui/tour.gd`, `_measure`) measures two windows while it plays a career at
1600x900. It takes four series per frame:

- **frame interval**: the time between two `SceneTree.process_frame` signals, read with
  `Time.get_ticks_usec()`. With vsync on, it sits at the display's refresh interval while the frame's work
  fits.
- **scene CPU**: from `process_frame` (the start of the process step) to
  `RenderingServer.frame_pre_draw` (the start of drawing). It covers scripts, signals, deferred calls and
  GUI layout. The game has no physics.
- **render CPU** and **render GPU**: `RenderingServer.viewport_get_measured_render_time_cpu` and `_gpu`
  for the root viewport, with `viewport_set_measure_render_time` turned on for the window.

The two windows:

1. **Desk, idle**: 240 frames after the report screenshot. Five sheets are open (terminal, mail, evidence,
   timeline, report), with full text on each and nothing typed.
2. **Terminal typing**: 180 frames at the start of the second case, with the sheets open. A command is
   typed into the terminal every sixth frame, 30 in all, cycling through `help pwd whoami date history notes
   evidence timeline mail`. These cost no case time, so the case does not move. The command runs inside
   the measured frame: the shell, the scrollback update and the RichTextLabel layout.

Each series is reported as mean / p95 / max. p95 is the sorted sample at index `floor(0.95 * (n - 1))`.

### One player action

`Main.act` times `Session.act(action)` for every action in the tour (198 in all): the simulation step
alone. That covers the shell command or reply applied to the case state, events, volatile files, the
action log and the state hash. It does not cover drawing or the autosave.

### Headless suites

`tests/test_missions.gd` times the case builder (the mean of 20 builds per bundled case, seeds 0 to 19)
and six walkthroughs per case, each on its own seed, built and played. `tests/test_audio.gd` times the
music render. The runner prints how long each test and the whole suite took. These come from
`tests/last-run.txt`.

## Results

### Frame times (ms, mean / p95 / max)

The tour ran three times on 2026-12-25. Run 3 is the one whose screenshots are in `docs/screenshots/`.
The logs are in [`docs/logs/capture-tour-2026-12-25.txt`](logs/capture-tour-2026-12-25.txt).

| Window | Series | Run 1 (14:18) | Run 2 (14:25) | Run 3 (14:49, final) |
|---|---|---|---|---|
| Desk idle, 240 frames | frame interval | 5.53 / 5.63 / 6.11 | 5.87 / 7.64 / 44.67 | 5.54 / 5.96 / 6.48 |
| | scene CPU | 0.04 / 0.07 / 0.59 | 0.09 / 0.20 / 0.77 | 0.11 / 0.22 / 0.64 |
| | render CPU | 1.01 / 1.25 / 1.47 | 1.27 / 1.75 / 2.43 | 1.90 / 2.53 / 3.30 |
| | render GPU | 0.12 / 0.28 / 1.05 | 0.14 / 0.31 / 0.90 | 0.20 / 0.50 / 1.68 |
| Typing, 180 frames, 30 commands | frame interval | 5.74 / 5.75 / 13.97 | 5.74 / 5.99 / 15.16 | 6.21 / 8.75 / 29.81 |
| | scene CPU | 0.95 / 3.27 / 12.78 | 1.02 / 3.95 / 13.91 | 1.68 / 6.22 / 27.95 |
| | render CPU | 0.66 / 0.86 / 1.41 | 0.73 / 0.95 / 1.26 | 1.26 / 1.75 / 3.75 |
| | render GPU | 0.12 / 0.29 / 0.62 | 0.13 / 0.28 / 0.64 | 0.19 / 0.56 / 1.22 |

Run 1 used the working tree just before commit `fa7335b`, run 2 commit `fa7335b`, and run 3 commit
`4bf703a`. Between runs 2 and 3 the code changed only in keyboard focus (`870c8f4`) and documentation
(`4bf703a`), with no change to drawing. So the slower render CPU in run 3 (1.90 against 1.27 ms idle)
is most likely the machine's load, not the game.

### One player action (Main.act, 198 actions, ms)

| Run 1 | Run 2 | Run 3 |
|---|---|---|
| 0.10 / 0.19 / 0.49 | 0.12 / 0.23 / 0.57 | 0.22 / 0.45 / 0.88 |

### Headless (`tests/last-run.txt`, the run of 2026-12-25 at 14:16 UTC on the released code)

| What | Time |
|---|---|
| Build one case (variables, hosts, files, log noise), mean of 20 seeds | m1 3.18 ms, m2 2.91 ms, m3 5.86 ms, m4 3.31 ms, m5 0.97 ms |
| Six walkthroughs of a case (six seeds, built and played) | m1 28.1 ms, m2 32.3 ms, m3 47.0 ms, m4 30.6 ms, m5 17.8 ms |
| Save, encode, decode and reload after every step of two whole cases (m2, m4) | 3838 ms for the test |
| Render the 16-second music loop at 11 025 Hz | 273 ms (once, at start-up) |
| Whole suite, 102 tests, 1550 checks | 15.8 s (0.1.1 with the review's tests: 107 tests, 1602 checks, 16.6 s) |

A run seven minutes earlier, on the same code except for one test and the resize corner (D-17), was
slower. Its case builds and walkthroughs took about twice as long (for example the m3 build 10.92 ms and
its walkthroughs 93.2 ms), the reload test 4243 ms, the music render 290 ms and the suite 18.7 s. Before
that run the memory guard reported 8.4 GB free, and 24.2 GB before this one: the shared machine was
busier. Read these numbers as this machine's range, not as fixed costs.

## Reading the numbers

- On this machine the game's work per frame is small: a mean below 2 ms of render CPU and below 2 ms of
  scene time even while commands are typed. Idle frames stay at the vsync interval.
- **One slow frame while typing.** In run 3 one frame of the typing window spent 27.95 ms in the scene
  step, and its frame interval was 29.81 ms. At 60 Hz that is one or two missed frames at a keypress. Runs
  1 and 2 had maxima of 12.78 and 13.91 ms in the same window. The cause was not investigated. Two
  candidates: re-laying out the terminal's rich text after a long output (`help`, `mail`), or the
  machine's load. The p95 stayed at 3.3 to 6.2 ms.
- **Long output, measured by the review.** `tests/review_tour.gd` printed 2,000 lines in one command
  (`cat` of the mail server log eight times) in a 1600x900 window: the frame that runs the command took
  26, 41 and 46 ms in three runs, and the following frames were back at about 5.7 ms. `pwd` took 2 to
  4 ms. The terminal appends and trims its rich text one line at a time (`TerminalApp._print_line`), so
  this is the first candidate above; batching the lines of one result would likely remove it.
- The 44.67 ms frame interval in run 2's idle window came with a scene CPU max of 0.77 ms and a render
  CPU max of 2.43 ms. That frame was waiting on something outside the game's own work, so it is most
  likely the shared machine.
- The simulation is cheap: one action costs well under 1 ms. Loading a save rebuilds the case from its
  seed and replays its action log, and the stored state hash must match. The reload test above does that
  after every step of two cases.

## Not recorded

- Memory use, start-up time and load time.
- Any other machine: no low-end GPU, integrated graphics, Linux or macOS was measured.
- Frame times at other resolutions or interface sizes.
- Loudness in LUFS (see `docs/AUDIO.md`).
