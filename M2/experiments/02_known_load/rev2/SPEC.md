# MS02P02 rev2 — known load: vertical AND horizontal force (frozen 2026-12-02)

Frozen in git **before** the run. Run script: `M2/scripts/run_MS02P02_rev2.m`
(refuses a dirty repository; records commit, MATLAB version, model MD5s;
models are loaded, simulated and closed **without saving**). User decision
2026-12-02: option 1 (full).

## Why
MS02P02 (2026-08-25, `../M2_100kN_0p1111Hz_sp1p50.mat`) verified
residual = −JᵀF for a **vertical** force only. On 2026-12-02 it was found that
in `M2_LoadInjection.slx` the variable F0_x exists but **no block uses it**:
the External Force and Torque block has only its Y input, and `outF` logs only
Fy. So the horizontal terms of JᵀF,

    Q_q3 = s (Fy cos q3 − Fx sin q3),   Q_d4 = Fx cos q3 + Fy sin q3,   s = d4 + 1.5,

were never exercised, although the real cutting resistance has a large
horizontal part. Also, the P02 error (2.0e-6 N m) is the damping rounding
found in MS02P01 rev2.

**Question.** Does the residual recover −JᵀF exactly when the load has a
horizontal component, alone and together with a vertical one?

## Models
| Name | File | Notes |
|---|---|---|
| ORIG | `M2/model/M2_LoadInjection.slx` (MD5 f17dcb99…) | as archived; damping 66.322512 |
| ED | `M2/model/M2_LoadInjection_ExactDamping.slx` (MD5 571cf954…) | MS02P01 rev2 copy |
| FXY | `M2/model/M2_LoadInjection_Fxy.slx` (MD5 0f2f8a8b…, receipt `M2_LoadInjection_Fxy_BUILD.txt`, builder `build_M2_LoadInjection_Fxy.m`) | exact damping + Fx sine (F0_x, ω_F) and Fy sine into one World-frame force vector; outF = [Fx Fy] |

## Setup (unchanged from MS02P02)
`recover_load` defaults: 30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s, wide
trajectory (q3 = 45 ± 15°, d4 = 8.75 ± 2 m, ω = π/10), force frequency
2π/9 rad/s, bail station (+1.5 m), reference = logged applied force.

| Case | Model | Fy0 | Fx0 |
|---|---|---|---|
| A | ORIG | 100 kN | 0 |
| B | ED | 100 kN | 0 |
| B′ | FXY | 100 kN | 0 |
| C | FXY | 0 | 100 kN |
| D | FXY | 100 kN | 100 kN (same sine, in phase) |
| D2 (analysis only) | data of D | reference built with Fx dropped from JᵀF | — |

## Gates
- **G0** repository clean before any file is written; commit recorded.
- **G1** MD5 of the three models; the FXY and ED receipts name ORIG's MD5.
- **G2** logged applied force: A, B, B′ max|Fx| = 0, max|Fy| = 100 kN ± 0.1 %;
  C max|Fx| = 100 kN ± 0.1 %, max|Fy| = 0; D both 100 kN ± 0.1 %.

## Predictions (written before the run)
| | Prediction | Basis |
|---|---|---|
| A1 | slope, intercept, 1−R², max error and NRMSE on both channels identical to the archive | 19 Nov re-simulation; smoke |
| B1 | slope −1.000000 both channels (abs(slope+1) < 5e-7); max q3 error ≤ 1e-8 N m | MS02P01 rev2; smoke 1.98e-9 |
| B′1 | tau_3, e_tau3 and q3 identical to B (difference 0) — the FXY copy is equivalent when Fx = 0 | smoke: 0 |
| C1 | slope −1.000000 both channels; max error ≤ 1e-8 N m (q3) and ≤ 1e-8 N (d4) | smoke 1.98e-9 / 3.3e-10 |
| D1 | slope −1.000000 both channels; max error ≤ 1e-8 N m and ≤ 1e-8 N | smoke 2.3e-9 / 4.1e-10 |
| D2 | with Fx dropped from JᵀF the q3-channel 1−R² > 1e-3 (the test can fail) | (cos q3 − sin q3)/cos q3 = 1 − tan q3 varies 0.42 → −0.73 over 30–60° |

A failed prediction is reported as failed, with its value; no re-run with
changed settings.

**Smoke check disclosure.** Before this spec, the FXY copy was built and the
cases run once in the user's MATLAB with the same settings (jobs 080 and 084,
nothing saved): B and B′ identical (difference 0); C max|Fx| 100.000 kN, slopes
−1.000000, max error 1.979e-09 N m / 3.274e-10 N; D slopes −1.000000, 2.328e-09
N m / 4.075e-10 N. Job 080 also showed that F0_x had no effect on ORIG/ED.

## Outputs (this folder)
`MS02P02_rev2_{A,B,Bp,C,D}.mat` (recover_load R), `MS02P02_rev2_summary.mat`,
`MS02P02_rev2_log.txt`.

## Limits
Noise-free, motion-prescribed, one station, Fx and Fy with the same time
shape. Verification of the mapping, not of load identifiability.
