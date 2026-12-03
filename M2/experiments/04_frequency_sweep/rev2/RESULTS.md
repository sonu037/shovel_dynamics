# MS02P04 rev2: results

- **Run:** job 118, 3 December 2026, 11:13:37–11:15:27, MATLAB R2025b Update 5.
- **Commit:** `ad90608` (frozen spec, run script and statistics function). G0: the repository was clean.
- **Settings:** `recover_load` defaults (30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s). Models
  were closed without saving.
- **Full log:** `MS02P04_rev2_log.txt`. The runner job is `job_118.m`.

## Verdict

G0, G1, G2 and P1–P10 all **PASS**. No prediction failed. Every number is identical to smoke
check 117.

## Results

### Reproduction of 4 September

- **P1:** ORIG reproduces all ten 4 September files exactly.
- **P2:** the legacy-window statistics equal the stored `D04`/`D04n` arrays. The largest
  difference is 1.1e-16.
- **P3:** the realised trajectory matches the commanded one in all 40 cases. The stored files now
  record ω_traj and the crowd stroke.

### Whole periods against the 25 s window

| | Wide, whole periods | Wide, 25 s | Narrow, whole periods | Narrow, 25 s |
|---|---|---|---|---|
| R_dyn(1.36)/R_dyn(π/10), predicted 18.659 | **18.633** | 18.267 | **18.662** | 18.334 |
| in/co | 2.457–2.467 | 2.459–2.616 | 18.10–18.19 | 18.08–18.99 |
| 1−r at π/10 | 0.2100 | 0.1778 | 7.84e-06 | 8.07e-06 |
| 1−r at 1.36 | 7.75e-04 | 7.69e-04 | 8.94e-05 | 8.46e-05 |

- The 7 September open item (18.30× against 18.68×) was an artefact of the window.
- **P6:** the narrow dip at 0.5 rad/s is real: 4.51e-07, against 7.84e-06 and 9.87e-06 at its
  neighbours.

### Exact damping (P7, P8)

| | ORIG max q3 error | ED max q3 error |
|---|---|---|
| π/10 | 2.00e-06 N m | 1.98e-09 N m (wide), 2.10e-09 N m (narrow) |
| 1.36 | 8.62e-06 N m | 2.10e-09 N m (wide), 2.79e-09 N m (narrow) |
| Growth from π/10 to 1.36 | 4.31× | 1.06× (wide), 1.33× (narrow) |

The kinematics are identical in both models.

### Horizontal load (P9, P10)

**P9:** the FXY X and XY cases have slope −1.0000000 on both channels, with max error 1.79–2.75e-09 N m (q3) and 2.5–4.1e-10 N (d4). The kinematics equal ORIG.

*Per-case values (added 3 December 2026, after the run; copied from log lines 132–151, job 118).*
Each case: 100 kN per non-zero component, read back as requested (G2, log lines 26–45); slope
−1.0000000 on both channels; kinematics equal to the ORIG case at the same ω and stroke. Max |error|
is given as q3 [N m] / d4 [N].

| ω (rad/s) | Wide, Fx | Wide, Fx = Fy | Narrow, Fx | Narrow, Fx = Fy |
|---|---|---|---|---|
| π/10 | 1.979e-09 / 3.274e-10 | 2.328e-09 / 4.075e-10 | 1.863e-09 / 3.420e-10 | 2.095e-09 / 4.075e-10 |
| 0.5 | 2.023e-09 / 2.556e-10 | 1.804e-09 / 3.492e-10 | 2.154e-09 / 3.783e-10 | 2.037e-09 / 3.783e-10 |
| 0.7 | 1.804e-09 / 2.474e-10 | 1.790e-09 / 2.474e-10 | 2.212e-09 / 2.474e-10 | 2.357e-09 / 2.619e-10 |
| 1.0 | 2.095e-09 / 2.765e-10 | 2.154e-09 / 2.910e-10 | 2.568e-09 / 3.186e-10 | 2.445e-09 / 2.910e-10 |
| 1.36 | 1.979e-09 / 2.910e-10 | 2.154e-09 / 3.347e-10 | 2.503e-09 / 2.474e-10 | 2.750e-09 / 3.783e-10 |

There is no growth with ω like the ORIG damping-rounding error (P7): the horizontal cases use exact
damping, so their error is round-off, as in the ED cases.

**P10:** distinguishable fraction from a dipper-mass error, 1 − |r|, over whole periods.

| ω (rad/s) | π/10 | 0.5 | 0.7 | 1.0 | 1.36 |
|---|---|---|---|---|---|
| Wide, vertical | 0.210 | 0.0682 | 0.0196 | 0.00349 | 0.000775 |
| Wide, horizontal | 0.627 | 0.378 | 0.251 | 0.178 | 0.145 |
| Wide, Fx = Fy | 0.556 | 0.319 | 0.202 | 0.136 | 0.107 |
| Narrow, vertical | 7.84e-06 | 4.51e-07 | 9.87e-06 | 4.46e-05 | 8.94e-05 |
| Narrow, horizontal | 0.00954 | 0.00899 | 0.00842 | 0.00777 | 0.00725 |
| Narrow, Fx = Fy | 0.00297 | 0.00267 | 0.00237 | 0.00203 | 0.00178 |

The horizontal value is at least 3.0× the vertical one on the wide stroke and at least 81× on the
narrow stroke. A horizontal load is much easier to tell apart from a mass error than a vertical
one, because a mass error acts like extra weight, which is vertical.

## Limits

These are as stated in `SPEC.md`:
- noise-free, motion-prescribed, one station;
- Fx and Fy have the same time shape;
  *[Update 2026-12-03: for the mapping and the recovery this limit is closed by MS02P02 rev3
  (`M2/experiments/02_known_load/rev3/`, job 136, commit 134a3ef). With Fx at its own frequency
  and phase, the recovery has slope −1 and error ≤ 2.8e-09 N m in all 9 cases. The P10 values
  here use the load direction per unit force, so they do not depend on the time shape. Rev3
  reports the time-varying version separately.]*
- P10 is a saddle-channel correlation, not identification (that is P06);
- the wide stroke exceeds the WK-20 crowd-speed limit.
