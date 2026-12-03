# MS02P04 rev2: frequency sweep with recorded trajectory and whole-period statistics

**FROZEN, 3 December 2026.** Approved by the user ("Yes, freeze and run") and committed before
the run. It is not edited after the run; results and any failed prediction go in `RESULTS.md`.

- Run script: `M2/scripts/run_MS02P04_rev2.m` ('run' mode).
- Statistics function: `M2/scripts/p04_sensitivity_summary.m`.
- The script refuses a dirty repository and records the commit, the MATLAB version and both
  model MD5s. Models are loaded, simulated and closed **without saving**.
- User decision, 3 December 2026: option B (record corrections plus a rev2 run).

## Why

The audit of 3 December 2026 (`M2/audit/MS02P03_P04_audit_2026-12-03/AUDIT.md`) found that
MS02P04 (4 September 2026, `../M2_04_*.mat`) has sound numbers but weak provenance and one
analysis artefact:

1. The code that wrote `M2_04_sweep_wide.mat` and `M2_04_sweep_narrow.mat` was never committed.
2. The per-case files do not store the trajectory frequency ω_traj or the crowd stroke
   (A_d4, B_d4). The narrow stroke was a hand edit of the model.
3. The runs were made from a working tree with uncommitted changes, and no spec was frozen before
   the run.
4. The 25 s analysis window holds a non-integer number of trajectory periods (1.25 at π/10). RMS
   ratios and correlations therefore depend on where the window cuts the cycle. This explains the
   open item of 7 September (R_dyn scaling 18.30x against the expected 18.68x).
5. The growth of the recovery error with ω (2.0e-06 → 8.6e-06 N m) is the saddle damping rounding
   of MS02P01 rev2, not round-off.

6. P04 used a vertical force only. MS02P02 rev2 (2 December 2026) found that no M2 run before it
   had applied a horizontal force. Real digging resistance is mostly horizontal.

**Questions.**

1. With ω_traj and the crowd stroke set from a committed script, read back and stored, do the
   4 September results reproduce exactly? What are the P04 statistics over whole trajectory
   periods?
2. Is a horizontal load (and a horizontal + vertical one) recovered exactly at every trajectory
   frequency and on both strokes?
3. Is a horizontal load more or less distinguishable from a dipper-mass error than a vertical
   one? A mass error acts like extra weight, which is a vertical force at the centre of gravity.
   So a vertical load is the one it can imitate.

## Models

| Name | File | Notes |
|---|---|---|
| ORIG | `M2/model/M2_LoadInjection.slx`, MD5 f17dcb99… | As archived. Saddle damping 66.322512 N m/(deg/s). |
| ED | `M2/model/M2_LoadInjection_ExactDamping.slx`, MD5 571cf954… | MS02P01 rev2 copy. Damping 3800π/180. Receipt `M2_LoadInjection_ExactDamping_BUILD.txt`. |
| FXY | `M2/model/M2_LoadInjection_Fxy.slx`, MD5 0f2f8a8b… | MS02P02 rev2 copy. Exact damping. Fx sine (F0_x, ω_F) and Fy sine in one World-frame force vector; outF = [Fx Fy]. Receipt `M2_LoadInjection_Fxy_BUILD.txt`; builder `build_M2_LoadInjection_Fxy.m`. |

All three model workspaces hold ω_traj, A_d4, B_d4, F0_x, F0_y and ω_F (checked in jobs 114 and 116). Sine
Wave (q3) has amplitude 15° and bias 45°. Sine Wave1 (d4) uses A_d4 and B_d4. Both run at ω_traj.

## Setup

- **Settings:** `recover_load` defaults (30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s), as in the
  4 September runs.
- **Force:** at the bail, s = d4 + 1.5, ω_F = 2π/9, 100 kN amplitude per component.
- **Reference:** the logged applied force.

| Variable | Values |
|---|---|
| ω_traj (rad/s) | π/10 (labelled 0.314, as in the old files), 0.5, 0.7, 1.0, 1.36 |
| Crowd stroke | WIDE: A_d4 = 2, B_d4 = 8.75 m<br>NARROW: A_d4 = 0.27, B_d4 = 9.77 m (width of the Bi 2020 ρ₀ range; claims row 76) |
| Model and force | ORIG: vertical (Fy 100 kN, Fx 0), as on 4 September<br>ED: vertical<br>FXY X: horizontal only (Fx 100 kN, Fy 0)<br>FXY XY: horizontal + vertical (100 kN each, same sine, in phase) |

That gives 4 × 2 × 5 = 40 cases. ω_traj is written into the model workspace by the script and read back.
A_d4 and B_d4 are written and read back by `recover_load`.

**Statistics** (`p04_sensitivity_summary.m`, r = d4 + c, c = −1.32 m):

- s_load = (d4 + 1.5) cos q3
- s_grav = g r cos q3
- s_in = r² q̈3
- s_co = 2 r ḋ4 q̇3
- s_full = s_grav + s_in + s_co
- mean-removed Pearson r(s_load, ·)
- R_dyn = RMS(s_in + s_co) / RMS(s_grav)
- in/co = RMS(s_in) / RMS(s_co)
- maximum |ḋ4| and |d̈4|
- horizontal load column s_loadx = −(d4 + 1.5) sin q3
- combined load column s_loadxy = (d4 + 1.5)(cos q3 − sin q3), for Fx = Fy

The last two are the saddle row of JᵀF per unit force. Their distinguishable fraction from a mass
error is reported as 1 − |r|, because the sign of r depends on the direction convention.

These are computed on two windows:
- **legacy:** t ≥ 5 s, the 4 September window, kept for reproduction;
- **periods:** the last whole trajectory periods after 5 s (1, 1, 2, 3 and 5 periods).

## Gates

- **G0:** the repository is clean before any file is written; the commit is recorded.
- **G1:** the three MD5s equal the values above, and the ED and FXY receipts name their own MD5
  and ORIG's.
- **G2:** in every case the ω_traj read-back equals the set value, and the logged applied force
  matches the request: each non-zero component 100 kN ± 0.1 %, each zero component exactly 0.

## Predictions

| | Prediction | Basis |
|---|---|---|
| P1 | ORIG reproduces each of the ten 4 September files: τ3, e_τ3, q3 and d4 identical (difference 0), and the q3 slope, 1−R² and maximum error identical | 19 Nov re-simulation (bit-identical); P02 rev2 A1 |
| P2 | Legacy-window statistics from ORIG equal the stored `D04`/`D04n` arrays (R_dyn, the four r values, max ḋ4, max d̈4) to ≤ 1e-12 | audit job 111 C: largest difference 1.1e-16 |
| P3 | The realised trajectory matches the commanded one in all 20 cases. The fitted ω is within 1e-4 rad/s of ω_traj. The q3 and d4 amplitudes, divided by the filter gain 1/(1+(0.05 ω)²), are within 1e-4 (relative) of 15° and A_d4. The biases are within 1e-3° and 1e-4 m. | audit job 112 |
| P4 | Whole periods: R_dyn(1.36)/R_dyn(π/10) is within 0.5 % of (1.36/(π/10))² × gain ratio = 18.659, in both families | job 112: 18.633 and 18.662 |
| P5 | Whole periods: in/co is in [2.40, 2.50] (wide) and [18.0, 18.3] (narrow), with a spread under 2 % within each family | job 113: 2.457–2.467 and 18.10–18.19 |
| P6 | Whole periods, narrow: 1−r(s_load, s_full) at 0.5 rad/s is below one tenth of its value at π/10 and at 0.7 rad/s (the dip is real). At 1.36 rad/s it is 8.94e-05 ± 2 %. | job 113: 4.51e-07; 8.94e-05 |
| P7 | ED: slope −1 on both channels (\|slope + 1\| < 5e-7) and max q3 error ≤ 1e-8 N m in every case. ORIG max-error ratio (1.36 against π/10) is between 4.2 and 4.4; the ED ratio is below 2. | MS02P01 rev2; error ∝ q̇3 ∝ ω |
| P8 | ED kinematics (q3, q̇3, q̈3, d4, ḋ4, d̈4) are identical to ORIG in every case, so all sensitivity statistics are the same in both models | motion-prescribed: damping changes torque, not motion |
| P9 | FXY X and XY, every frequency, both strokes: slope −1 on both channels (\|slope + 1\| < 5e-7), max error ≤ 1e-8 N m (q3) and ≤ 1e-8 N (d4), kinematics identical to ORIG | MS02P02 rev2 C1/D1 at π/10 (1.98e-09 / 2.33e-09 N m) |
| P10 | Whole periods, at every frequency: horizontal 1 − \|r(s_loadx, s_full)\| ≥ 2.5 × the vertical 1 − r (wide) and ≥ 50 × (narrow). The combined Fx = Fy value is ≥ the vertical value. | job 116 (read-only, 4 Sep kinematics): horizontal wide 0.627 → 0.145 and narrow 9.5e-03 → 7.3e-03, against vertical 0.210 → 7.7e-04 and 7.8e-06 → 8.9e-05. Smallest ratios 3.0 (wide) and 81 (narrow). |

A failed prediction is reported as failed, with its value. There is no re-run with changed
settings.

**What these predictions are.** They come from the audit's read-only recompute of the 4 September
archives and from the smoke check below. This run is therefore a reproduction and provenance run
with a stated window change, not a blind test. Its value: every P04 number becomes traceable to a
committed script, a clean commit and result files that record ω_traj and the stroke.

**Smoke check disclosure.** Smoke checks ran with the same settings in the user's MATLAB. Outputs
went to tempdir only; nothing was written to the repository and no model was saved.

- **Job 115** (the 20 vertical cases, before the horizontal force was added): G1, G2 and P1–P8 all
  PASS.
  - Whole periods: wide 1−r = 0.2100 → 7.75e-04; narrow 7.84e-06, 4.51e-07, 9.87e-06, 4.46e-05,
    8.94e-05.
  - R_dyn ratio 18.633 / 18.662. in/co 2.457–2.467 / 18.10–18.19.
  - ED max q3 error 1.6–2.8e-09 N m (ORIG 2.0e-06 → 8.6e-06). Kinematics identical.
- **Job 117** (all 40 cases, 11:07:07–11:09:26): G1, G2 and P1–P10 all PASS.
  - The vertical numbers are identical to job 115.
  - FXY X and XY: slope −1.0000000 on both channels, max error 1.79–2.75e-09 N m (q3) and
    2.5–4.1e-10 N (d4), kinematics identical to ORIG.
  - Horizontal 1−|r|: wide 0.627, 0.378, 0.251, 0.178, 0.145; narrow 9.54e-03 → 7.25e-03.
    Fx = Fy: wide 0.556 → 0.107; narrow 2.97e-03 → 1.78e-03. Smallest horizontal/vertical ratio
    3.0 (wide) and 81.1 (narrow).

## Outputs (this folder)

- `MS02P04_rev2_{ORIG,ED,FXY_X,FXY_XY}_{W,N}_w{0p314,0p500,0p700,1p000,1p360}.mat`: 40
  `recover_load` R structs, each with `R.traj` (set, read-back and realised ω, amplitudes and biases),
  `R.sens_legacy`, `R.sens_periods` and `R.run` (commit, MD5).
- `MS02P04_rev2_summary.mat`
- `MS02P04_rev2_log.txt`

## What stays the same

- The 4 September files and their claims rows are kept. Corrections are written in place, with
  nothing deleted.
- The P04 conclusions are expected to hold:
  - a common trajectory frequency does not re-weight inertia against Coriolis;
  - the effect of frequency depends on the stroke;
  - r(s_load, s_grav) is the discriminator.

## Limits

- Noise-free, motion-prescribed, one station, Machine A parameters.
- Fx and Fy have the same time shape, as in MS02P02 rev2.
- The horizontal separability (P10) is a correlation of the saddle channel only; the crowd
  channel and joint two-channel conditioning belong to P06.
- The trajectory frequency is common to q3 and d4; decoupled frequencies are not tested.
- Correlations between sensitivity columns are not identification or conditioning (that is P06).
- Whole periods at π/10 means one period (20 s) in a 30 s run. A longer run would give more
  periods but changes the frozen 30 s setting, so it is not done here.
- The wide family exceeds the WK-20 crowd-speed limit of 0.54 m/s at every frequency (claims
  row 127); the narrow family stays inside it.
