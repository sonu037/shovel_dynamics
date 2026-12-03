# MS02P03 rev2: amplitude sweep with the horizontal force, and crowd-channel separability

**FROZEN, 3 December 2026.** Approved by the user ("Yes, commit and run") and committed before
the run. It is not edited after the run; results and any failed prediction go in `RESULTS.md`.

- Run script: `M2/scripts/run_MS02P03_rev2.m`, 'smoke' and 'run' modes, same structure as
  `run_MS02P04_rev2.m`.
- The script refuses a dirty repository and records the commit, the MATLAB version and the three
  model MD5s. Models are loaded, simulated and closed **without saving**.
- User decisions, 3 December 2026: the horizontal force must be included in M2 ("we will introduce
  horizontal force as well"); run the horizontal gaps before the figures ("run first then go ahead").

## Why

1. MS02P03 (2 September 2026, `../M2_03_*kN.mat`) showed linearity from 10 to 1000 kN with a
   **vertical force only**. MS02P02 rev2 found that no M2 run before 2 December had applied a
   horizontal force, and MS02P04 rev2 tested it at 100 kN only. Real digging resistance is mostly
   horizontal.
2. The P03 error (~2.0e-06 N m) is the saddle damping rounding, not round-off (audit 3 December,
   P03-1). The exact-damping floor at every amplitude has not been measured by a run.
3. MS02P04 rev2 (P10) compared a horizontal and a vertical load against a dipper-mass error on the
   **saddle channel only**. The crowd channel and the two channels together were not examined.

**Questions.**

1. Is a horizontal load (alone, and with a vertical load) recovered linearly from 10 to 1000 kN?
2. Do the six 2 September files reproduce exactly, and what is the error at each amplitude once the
   damping is exact?
3. On the crowd channel, and on both channels together, is a horizontal load easier or harder to
   tell apart from a dipper-mass error than a vertical one? In particular, at q3 = 0 (handle
   horizontal), where MS02P05 found a vertical load cannot be separated quasi-statically?

## Models

| Name | File | Notes |
|---|---|---|
| ORIG | `M2/model/M2_LoadInjection.slx`, MD5 f17dcb99… | As archived. Saddle damping 66.322512 N m/(deg/s). |
| ED | `M2/model/M2_LoadInjection_ExactDamping.slx`, MD5 571cf954… | MS02P01 rev2 copy. Damping 3800π/180. |
| FXY | `M2/model/M2_LoadInjection_Fxy.slx`, MD5 0f2f8a8b… | MS02P02 rev2 copy. Exact damping; Fx and Fy share ω_F and phase. |

## Setup

- **Settings:** `recover_load` defaults (30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s), as in the
  2 September runs.
- **Trajectory:** the P03 baseline, unchanged: q3 = 45° ± 15°, d4 = 8.75 ± 2 m (wide stroke),
  ω_traj = π/10, written and read back by the script.
- **Force:** at the bail, s = d4 + 1.5, ω_F = 2π/9.
- **Reference:** the logged applied force.

| Variable | Values |
|---|---|
| Amplitude per component | 10, 50, 100, 200, 500, 1000 kN (as on 2 September) |
| Model and force | ORIG: vertical (as on 2 September)<br>ED: vertical<br>FXY X: horizontal only<br>FXY XY: horizontal + vertical, equal amplitude, same sine |

That gives 4 × 6 = 24 simulated cases.

**Separability statistics.** These depend only on the motion, not on the force amplitude. They are
computed from each case's logged kinematics over the last whole trajectory period (t ≥ 10 s) and
over the legacy window (t ≥ 5 s). Each one is the column of JᵀF per unit force, or of the mass
error per kilogram:

| | Saddle (q3) | Crowd (d4) |
|---|---|---|
| Dipper-mass error | m3 = g r cos q3 + r² q̈3 + 2 r ḋ4 q̇3 | m4 = d̈4 − r q̇3² + g sin q3 |
| Vertical load | s cos q3 | sin q3 |
| Horizontal load | −s sin q3 | cos q3 |
| Fx = Fy | s (cos q3 − sin q3) | sin q3 + cos q3 |

Here r = d4 + c, c = −1.32 m, and s = d4 + 1.5. The script reports:

- 1 − |r| of each load column against the mass column, per channel;
- the quasi-static two-channel determinant, as in MS02P05 Part 1 (static parts only):
  det = L3 · g sin q3 − g r cos q3 · L4.
  - For a vertical load it is 2.82 g sin q3 cos q3, which is zero at q3 = 0.
  - For a horizontal load it is −g (r cos² q3 + s sin² q3). That is never zero while r > 0
    (d4 > 1.32 m).
- the same determinant on the MS02P05 grid (q3 from −60° to +70°, d4 from 4 to 11 m). This part
  is analytic and is a code check of the closed forms.

## Gates

- **G0:** the repository is clean before any file is written; the commit is recorded.
- **G1:** the three MD5s equal the values above, and the ED and FXY receipts name them.
- **G2:** in every case the ω_traj, A_d4 and B_d4 read-backs equal the set values, and the logged
  force matches the request: each non-zero component equal to its amplitude ± 0.1 %, each zero
  component exactly 0.

## Predictions

| | Prediction | Basis |
|---|---|---|
| P1 | ORIG reproduces each of the six 2 September files: τ3, e_τ3, q3 and d4 identical (difference 0); slope, intercept, 1−R² and maximum error identical | audit job 110; P02 rev2 A1; P04 rev2 P1 |
| P2 | ORIG: the q3 error correlates with Δb·q̇3 at ≥ 0.9999996 at every amplitude, and the q3 intercept is −2.464e-07 N m ± 1 % | audit P03-1 (0.99999966–0.99999992; −2.4637e-07) |
| P3 | ED, FXY X, FXY XY at every amplitude: slope −1 on both channels (\|slope + 1\| < 5e-7), max error ≤ 1e-8 N m (q3) and ≤ 1e-8 N (d4) | P01/P02/P04 rev2 floors 1.6–2.8e-09 N m; audit remainder 2.2–5.0e-09 N m |
| P4 | ED vertical: the max q3 error at each amplitude is within a factor 2 of the audit remainder (ORIG error minus Δb·q̇3), which was 2.2e-09 N m at 10 kN, rising to 5.0e-09 N m at 1000 kN. ORIG relative error falls as 1/F (log-log slope −1 ± 0.01). | audit P03-1 |
| P5 | The kinematics (q3, q̇3, q̈3, d4, ḋ4, d̈4) are identical in all 24 cases, so every separability statistic is the same at every amplitude and in every model | motion-prescribed; P04 rev2 P8/P9 |
| P6 | Saddle 1 − \|r\|, whole period: vertical 0.21002, horizontal 0.627486, Fx = Fy 0.555624 (equal to the P04 rev2 wide π/10 values to 1e-12) | job 119 (read-only, P04 rev2 file ORIG_W_w0p314) and P04 rev2 P10 |
| P7 | Crowd 1 − \|r\|, whole period: vertical 2.92629e-05, horizontal 7.6392e-03, Fx = Fy 0.941889 (to 2e-5 relative, the precision of these six-figure values). Horizontal is at least 200× the vertical value. | job 119 |
| P8 | Quasi-static determinant on this trajectory: vertical 11.98 to 13.83 m²/s²; horizontal −113.2 to −60.17 m²/s². \|det_H\| is at least 4.3× \|det_V\| at every sample. | job 119 |
| P9 | On the MS02P05 grid the vertical determinant is zero along q3 = 0. The horizontal determinant is never zero: its smallest magnitude is g (4 − 1.32) = 26.28 m²/s², at q3 = 0, d4 = 4 m. Both closed forms match the column products to 1e-12 relative. | job 119; closed forms above |

A failed prediction is reported as failed, with its value. There is no re-run with changed
settings.

**What these predictions are.** P1–P2 come from the audit of the 2 September archives. P6–P9 come
from read-only job 119 on a committed P04 rev2 file, which has the same trajectory. P3–P4 come from
earlier rev2 floors. This run is therefore a confirmation and extension run, not a blind test. What
is new: linearity of a horizontal load over 100×, the exact-damping error at each amplitude, and
the crowd-channel and two-channel separability measured on run outputs.

**Smoke check disclosure.** Job 120 ran all 24 cases with the same settings, 3 December 2026,
11:26–11:27. Outputs went to tempdir only; nothing was written to the repository and no model was
saved. Result: G1, G2 and P1–P9 all PASS.

- ORIG reproduces the six 2 September files exactly. Correlation with the damping term
  0.99999966–0.99999992; intercept −2.4637e-07 / −2.4638e-07 N m; relative-error log-log slope
  −0.99983.
- ED max q3 error 1.92e-09 N m (50 kN), rising to 4.66e-09 N m (1000 kN). Audit remainder
  2.16e-09 to 4.98e-09.
- FXY X max q3 error 1.91e-09 to 7.45e-09 N m; FXY XY 1.86e-09 to 7.92e-09 N m (largest at 1000 kN,
  within the 1e-8 limit). d4 error ≤ 1.16e-09 N. Slope −1.0000000 everywhere.
- Separability equal in all 24 cases and to job 119. The smallest per-sample \|det_H\|/\|det_V\|
  is 5.02.

## Outputs (this folder)

- `MS02P03_rev2_{ORIG,ED,FXY_X,FXY_XY}_{10,50,100,200,500,1000}kN.mat`: 24 `recover_load` R
  structs, each with `R.traj` (set and read-back trajectory settings), `R.sep` (separability
  statistics on both windows) and `R.run` (commit, MD5, requested Fx0 and Fy0)
- `MS02P03_rev2_summary.mat`, including the P05-grid determinants
- `MS02P03_rev2_log.txt`
- `RESULTS.md`, written after the run

## What stays the same

- The 2 September files and their claims rows are kept. Corrections are already written in place
  (claims row 91, 3 December).
- The P03 conclusion is expected to hold and to extend to a horizontal load: recovery is linear
  over 10–1000 kN with slope −1.

## Limits

- Noise-free, motion-prescribed, one station, one trajectory (wide stroke at π/10, which exceeds
  the WK-20 crowd-speed limit of 0.54 m/s), Machine A parameters.
- Fx and Fy have the same time shape and phase. Different shapes need a new model copy (a later,
  separate step).
- Separability here means correlation and a quasi-static determinant, not identification with
  noise and conditioning (P06). The two-channel determinant uses static parts only, as MS02P05 did.
- One mass-error direction (Md). Errors in Izz, c and friction (P07) are not included.
