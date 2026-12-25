# Audio

All sound is synthesised in code by `src/audio/synth.gd` when the game starts: five effects at 22 050 Hz
and a 16-second music loop at 11 025 Hz, mono, converted to 16-bit `AudioStreamWAV`. Nothing is loaded
from files. `src/audio/sound.gd` plays them on two buses, `Music` and `SFX`, under `Master`; the three
volume settings drive the buses in decibels (`linear_to_db`), and 0 mutes a bus.

| Sound | Used for |
|---|---|
| `key` | a line submitted in the terminal, a reply sent (rate-limited to one per 25 ms) |
| `refresh` | a sheet or menu opening (with the e-ink flash), a plain notice |
| `chime` | a notice of new mail or chat |
| `alert` | a red notice: something deleted, cleared or gone, or the deadline |
| `stamp` | the debrief stamp |
| music | a slow A minor add9 / F major 7 drone with four bell notes, looping |

## How it is checked

`tests/test_audio.gd` renders every sound, writes it as a WAV under `tests/tmp/` (git-ignored, for
listening) and measures it. The thresholds:

- peak below 0.99 of full scale (no clipping) and above 0.05 (audible);
- DC offset (mean sample) below 0.002 of full scale;
- first and last samples below 0.0005 (no click at start or end), and the last 2 ms quieter than 5 % of
  the peak (the tail fades out);
- for the tonal sounds (chime, alert), the largest second difference between samples below 0.12: a jump of
  that size inside a smooth waveform is what a click is;
- music: the step across the loop seam (last sample to first) no larger than the largest step inside the
  loop, the second difference across the seam no larger than inside, and a quiet last half second;
- every render identical on every run, and the 16-bit conversion never clips.

## Measurements

From the test output (`tests/last-run.txt`); the renders are deterministic, so these numbers are the same
on every run except the render time.

| Sound | Length | Peak | RMS | DC | Largest step | Largest 2nd difference |
|---|---|---|---|---|---|---|
| key | 34 ms | -10.5 dBFS | -27.0 dBFS | 0.000000 | 0.318 | 0.5270 |
| refresh | 180 ms | -14.0 dBFS | -26.7 dBFS | 0.000000 | 0.156 | 0.2142 |
| chime | 949 ms | -8.0 dBFS | -21.7 dBFS | 0.000000 | 0.154 | 0.0510 |
| alert | 420 ms | -8.4 dBFS | -12.8 dBFS | 0.000000 | 0.164 | 0.0574 |
| stamp | 320 ms | -4.4 dBFS | -18.2 dBFS | 0.000000 | 0.101 | 0.1185 |
| music loop | 16 s | -5.2 dBFS | -15.9 dBFS | 0.000000 | seam 0.05266 (inner max 0.12026) | - |

The key, refresh and stamp sounds are deliberately noisy (a click, a paper rustle, a thump with a noise
slap), so the click test on the second difference applies only to the tonal sounds; their envelopes still
start and end at silence.

Loudness is recorded as RMS in dBFS, not as LUFS: no loudness meter was run. The default volumes are
master 80 %, music 50 % and effects 80 %.

The music loop renders in under a third of a second on the build machine (273 ms in the run saved in `tests/last-run.txt`),
on a worker thread, so the title appears before it is ready; the music starts when it is.
