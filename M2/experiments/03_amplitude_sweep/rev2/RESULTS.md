# MS02P03 rev2: results

- **Run:** job 121, 3 December 2026, 11:35:43–11:36:27, MATLAB R2025b Update 5.
- **Commit:** `34eacb2` (frozen spec and run script). G0: the repository was clean.
- **Settings:** `recover_load` defaults (30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s). Models were
  closed without saving.
- **Log:** `MS02P03_rev2_log.txt`. The runner job is `job_121.m`.

## Verdict

G0, G1, G2 and P1–P9 all **PASS**. No prediction failed. Every gate and prediction line is
identical to smoke check 120.

## Recovery at every amplitude

Every case has slope −1.0000000 on both channels and the requested force in the log (G2). The
table gives max |error| on q3 [N m] and d4 [N].

| Amplitude | ORIG vertical (q3) | ED vertical | FXY horizontal | FXY horizontal + vertical |
|---|---|---|---|---|
| 10 kN | 1.999448e-06 | 1.965e-09 / 3.22e-10 | 1.906e-09 / 3.03e-10 | 1.855e-09 / 3.04e-10 |
| 50 kN | 1.999433e-06 | 1.921e-09 / 3.27e-10 | 2.037e-09 / 3.18e-10 | 2.328e-09 / 3.49e-10 |
| 100 kN | 1.999782e-06 | 1.979e-09 / 3.35e-10 | 1.979e-09 / 3.27e-10 | 2.328e-09 / 4.08e-10 |
| 200 kN | 1.999317e-06 | 2.095e-09 / 3.64e-10 | 2.328e-09 / 3.64e-10 | 3.260e-09 / 5.24e-10 |
| 500 kN | 2.000015e-06 | 3.260e-09 / 4.08e-10 | 4.657e-09 / 4.37e-10 | 4.191e-09 / 6.99e-10 |
| 1000 kN | 2.001412e-06 | 4.657e-09 / 6.99e-10 | 7.451e-09 / 6.40e-10 | 7.916e-09 / 1.16e-09 |

- **P1:** ORIG reproduces all six 2 September files. Signals, slope, intercept, 1−R² and max
  error are identical.
- **P2:** the ORIG error is the saddle damping rounding.
  - Correlation with Δb·q̇3 is 0.99999966–0.99999992.
  - The intercept is −2.4637e-07 to −2.4638e-07 N m at every amplitude.
  - The relative error falls as 1/F: log-log slope −0.99983.
- **P4:** with exact damping, the error is the true round-off: 1.9e-09 N m at 10–100 kN, rising
  to 4.7e-09 N m at 1000 kN. That matches the audit remainder of 2.2e-09 to 5.0e-09 N m.
- **P3:** a horizontal load, alone and with a vertical load, is recovered linearly from 10 to
  1000 kN. Relative error is 6e-16 to 4e-14. Round-off grows with the force: the largest error,
  7.9e-09 N m (horizontal + vertical at 1000 kN), is within the 1e-8 limit.

## Separability from a dipper-mass error (P5–P9)

The kinematics are identical in all 24 cases (P5), so these values hold at every amplitude.

| 1 − \|r\|, last whole period (t ≥ 10 s) | Vertical | Horizontal | Fx = Fy |
|---|---|---|---|
| Saddle channel (P6, equal to P04 rev2) | 0.21002 | 0.627486 | 0.555624 |
| Crowd channel (P7) | 2.92629e-05 | 7.6392e-03 | 0.941889 |

On the 25 s legacy window the values are: saddle 0.1778, 0.5609, 0.4913; crowd 3.27e-05,
7.73e-03, 0.9665.

**Quasi-static two-channel determinant**, static parts only, as in MS02P05 Part 1:

- **P8, this trajectory:**
  - vertical: 11.98 to 13.83 m²/s²;
  - horizontal: −113.2 to −60.17 m²/s²;
  - per sample, |det_H| is at least 5.02 × |det_V|.
- **P9, the MS02P05 grid** (q3 from −60° to +70°, d4 from 4 to 11 m):
  - the vertical determinant 2.82 g sin q3 cos q3 is exactly zero along q3 = 0;
  - the horizontal determinant −g (r cos² q3 + s sin² q3) is never zero; its smallest magnitude is
    g (4 − 1.32) = 26.28 m²/s², at q3 = 0, d4 = 4 m;
  - both closed forms match the column products to 1.5e-15.

**Meaning.** A dipper-mass error acts like extra weight, a vertical force at the centre of gravity.
So a vertical load is the one it can imitate. The MS02P05 blind spot (handle horizontal, q3 = 0)
applies to a vertical load only. A horizontal digging load stays separable there, on both channels.

## Limits

These are as stated in `SPEC.md`:
- one trajectory (wide stroke at π/10, above the WK-20 crowd-speed limit);
- noise-free and motion-prescribed;
- Fx and Fy have the same time shape;
  *[Update 2026-12-03: for the mapping and the recovery this limit is closed by MS02P02 rev3
  (`M2/experiments/02_known_load/rev3/`, job 136, commit 134a3ef). With Fx at its own frequency
  and phase, the recovery has slope −1 and error ≤ 2.8e-09 N m in all 9 cases (at 100 kN; the
  amplitude dependence was not re-tested). The P6–P9 separability values here use the load
  direction per unit force, so they do not depend on the time shape. Rev3 reports the
  time-varying version separately.]*
- only the dipper-mass error is tested;
- correlation and a static determinant, not identification with noise (P06).
