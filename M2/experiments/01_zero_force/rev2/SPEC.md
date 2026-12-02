# MS02P01 rev2 — zero-force floor: what sets it (frozen 2026-12-02)

Frozen in git **before** the run. Run script: `M2/scripts/run_MS02P01_rev2.m`.
It refuses to run from a repository with uncommitted changes and records the
commit, MATLAB version and model MD5s. Decision by Suhail, 2026-12-02: keep the
original model and record the cause (A) **and** measure the floor with the
exact damping (B).

## Why
MS02P01 (2026-08-25, `../M2_null.mat`) gave a q3 floor of 1.999550e-06 N m
(relative 7.04e-13) and a d4 floor of 2.910383e-10 N. These were reported as a
numerical (round-off) floor. On 2026-12-02 the same q3 residual was traced in M1
to the revolute damping typed as 66.322512 N m/(deg/s) instead of
3800·π/180 = 66.32251157578452: a difference Δb = 4.2421548e-7 N m/(deg/s),
times the peak handle rate 15·π/10 = 4.712 deg/s, gives 2.0e-6 N m.

**Question.** Is the MS02P01 q3 floor the damping rounding (a deterministic,
q̇3-proportional model error) rather than round-off, and what is the floor
without it?

## Setup (unchanged from MS02P01)
`recover_load('Amplitude', 0, ...)` with its defaults: 30 s, RelTol 1e-10,
AbsTol 1e-12, trim 5 s, wide trajectory (q3 = 45 ± 15°, d4 = 8.75 ± 2 m,
ω = π/10), parameters from `shovel_params` (M1 values). Models are loaded,
simulated and closed **without saving**. Simulink cache in `tempdir`.

| Case | Model | Revolute damping |
|---|---|---|
| A | `M2/model/M2_LoadInjection.slx` (original, MD5 f17dcb99…) | 66.322512 N m/(deg/s) |
| B | `M2/model/M2_LoadInjection_ExactDamping.slx` (copy, MD5 571cf954…, receipt `M2_LoadInjection_ExactDamping_BUILD.txt`) | 3800*pi/180 N m/(deg/s) |

Damping signature: pred(t) = Δb · q̇3(t) · 180/π [N m].

## Gates
- **G0** repository clean before any file is written; commit recorded.
- **G1** MD5 of both models recorded; the copy's source MD5 in its receipt
  equals the MD5 of `M2_LoadInjection.slx`.
- **G2** damping read back from each loaded model: A '66.322512', B
  '3800*pi/180'; all other dialog parameters of the revolute joint equal.

## Predictions (written before the run)
| | Prediction | Basis |
|---|---|---|
| A1 | max abs e_tau3 and max abs e_f4 identical to `../M2_null.mat` (difference 0) | 19 Nov re-simulation was bit-identical; smoke check |
| A2 | corr(e_tau3, pred) > 0.99999 and max abs(e_tau3 − pred) ≤ 1e-8 N m | algebra above; smoke check 1.000000 / 2.1e-9 |
| B1 | max abs e_tau3 ≤ 1e-8 N m (≥ 200× below A) | smoke check 1.86e-9 |
| B2 | corr(e_tau3, pred) < 0.5 (damping signature gone) | smoke check 0.02 |
| B3 | max abs e_f4 within a factor 10 of A (crowd floor not affected) | prismatic damping 1473 is exact; smoke check identical |

A failed prediction is reported as failed, with the measured value; it is not
re-run with changed settings.

**Smoke check disclosure.** Before this spec, the builder was run and both
models were simulated once in the user's MATLAB (job 061, nothing saved):
A max e_tau3 1.999550e-06, corr 1.000000; B 1.862645e-09, corr 0.0208; e_f4
2.910383e-10 for both. The predictions use these numbers.

## Outputs (this folder)
`MS02P01_rev2_A.mat`, `MS02P01_rev2_B.mat` (recover_load result struct R),
`MS02P01_rev2_summary.mat`, `MS02P01_rev2_log.txt`.

## Consequence written in advance
If A2 and B1 hold, the M2 records are corrected: the q3 "numerical floor"
(P01) and the "≈ 2.00e-06 N m round-off" absolute error (P03) are the
damping rounding; the true q3 round-off floor is case B. The original model
and all archives stay as they are (they remain bit-reproducible).

## Limits
Noise-free, motion-prescribed simulation with the same equations as the
model: verification only.
