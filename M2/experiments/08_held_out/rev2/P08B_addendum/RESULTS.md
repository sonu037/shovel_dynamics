# MS02P08B addendum: results

- **Run:** 19 December 2026, 14:20:45 local time (script header `20261219_142045`; the unchanged P08B
  script printed `20261219_085046`, the same moment in UTC). MATLAB Online, R2026b Update 2
  (26.2.0.3468271), Linux. One run; no rerun.
- **Commits:** spec frozen in `c4e031d` after Suhail's approval (08:49 UTC); run from clean `c4e031d`
  (`clean 1`, `smoke 0`); raw outputs committed in `1f2d531`.
- **Started as the spec says:** from an empty temporary folder, with `run_MS02P08B_addendum` and no
  arguments. The console was captured outside the repository in MATLAB Drive and downloaded unchanged.
- **Script:** `M2/scripts/run_MS02P08B_addendum.m`, MD5 `5ce52a8c07e30de24e990310fc0ebad1`; it calls the
  unchanged `run_MS02P08B_simscape.m` (MD5 `5149809b39da9edd274211bb7da5fa44`) with `Save` false and
  `RequireClean` true.
- **Outputs:** `MS02P08B_addendum_results.mat` (4,042,234 bytes, MD5 `35b22004fa8463a4413545d3470267e7`)
  and `MS02P08B_addendum_log.txt` (90 lines, MD5 `89fa822de29f14a3834675777b4b4d28`).
- **Before the run:** smoke check 1 on the laptop stopped at the start of E0 (memory); smoke check 1 on
  MATLAB Online failed at A1 (a recorded hash of a CRLF copy). Both are recorded in `SPEC.md`,
  Amendment 1. Smoke check 2 passed from `fccaad4`.

## Verdict

A0, A1, A2 and G0 to G5 **PASS**. P1, P2, P3 and P4 all **PASS**.

With the wrong estimator values of MS02P08B rev2, the F_y bias comes almost entirely from the mass error
(+19.13 kN in E0, +18.13 kN in E1). The COG lever error adds +2.64 and +3.03 kN. The inertia error adds
almost nothing (−0.004 and +0.007 kN bias, 0.08 and 0.10 kN RMS) in these slow motions. The three parts
do not add up exactly: the remainder (+0.13 and +0.15 kN) is 0.05 times the COG part at every sample, as
the equations require. A new simulation on MATLAB Online R2026b reproduces the 18 November signals to
about 1e-11 kN.

This is close to an **algebraic result** (`SPEC.md`, "Scope and limits"): plant and estimator have the same
equations, so the split is the difference of two model evaluations along the simulated motion. It is not
an independent test of the decomposition, and it adds no evidence about a real machine.

## Gates

| Gate | E0 | E1 |
|---|---|---|
| A0 clean repository, commit recorded | PASS (`c4e031d`, one check for the run) | |
| A1 input MD5 (`.mat`, `.slx`, P08B script) | PASS (all three) | |
| G0 plant read-back | PASS (one check) | |
| G1 force peak | PASS (100.0 kN) | PASS (100.0 kN) |
| G2 trajectory | PASS (q3 mid +45.00°, half 15.01°; d4 mid 8.750 m, half 2.001 m) | PASS (−12.00°, 9.02°; 7.325 m, 0.275 m) |
| G3 wiring | PASS (0) | PASS (0) |
| G4 identity | PASS (2.73e-12 of peak Q3, 3.78e-15 of F0_y) | PASS (2.15e-12, 1.13e-15) |
| G5 mismatch | PASS (bias +21.90 kN, pred 21.9) | PASS (+21.32 kN, pred 21.3) |
| A2 "all" equals the P08B script | PASS (0.00e+00 kN in Parts A and B) | PASS (0.00e+00 kN) |

E0 simulated 65 s in 7.2 s and E1 in 4.7 s of wall time.

## Results (F_y error in kN, bias / RMS, 18,001 samples from t = 5 s)

Parts A (18 November signals) and B (new simulation) print the same values to four decimals.

| Motion | none | M_d +5 % | I_zz +10 % | c +0.05 m | All | Interaction (bias) |
|---|---|---|---|---|---|---|
| E0 | −0.0000 / 0.0000 | +19.1275 / 19.1404 | −0.0041 / 0.0781 | +2.6417 / 2.6849 | +21.8971 / 21.8997 | +0.1321 |
| E1 | −0.0000 / 0.0000 | +18.1326 / 18.1332 | +0.0074 / 0.0974 | +3.0290 / 3.0341 | +21.3204 / 21.3247 | +0.1514 |

Share of the combined bias: M_d 87.4 % (E0) and 85.0 % (E1); c 12.1 % and 14.2 %; interaction 0.6 % and
0.7 %; I_zz below 0.04 %.

## Predictions

| | Result | Values |
|---|---|---|
| P1 each part and all, ± 0.005 kN | PASS | Largest difference from the prediction table: bias 0.0007 (E0) and 0.0004 kN (E1), RMS 0.0007 kN (both). The I_zz bias is near zero as required; its sign is not tested |
| P2 interaction = 0.05 × (c alone), every sample, within 1e-6 kN | PASS | Largest difference 3.02e-13 / 2.32e-13 kN (Part A), 3.22e-13 / 2.48e-13 kN (Part B) |
| P3 Part B "all" equals 18 November | PASS | +21.90 / 21.90 kN (E0) and +21.32 / 21.32 kN (E1) |
| P4 Parts A and B within 0.001 kN | PASS | Largest difference 1.310e-11 kN (E0) and 1.067e-11 kN (E1) |

The P1 and P3 numbers were known before the plan (job 137 and the 18 November run), so P1 and P3 are
provenance checks, not blind predictions. P2 follows from the equations. P4 was not known: it shows that
R2026b Update 2 on Linux gives the same signals as R2025b Update 5 on the lab PC, to about 1e-11 kN.

## What must not be claimed

- That inertia errors do not matter in general: only these two slow motions were tested (q̈3 up to about
  0.04 rad/s²). The hand estimate for the fast 1.36 rad/s case is about 1.9 kN peak (`SPEC.md`, optional
  item); it was not run.
- That this validates the estimator against an independent plant: same equations and friction law,
  noise-free sensed acceleration, F_x = 0, one load station, Machine A values.
- That the split is a measured property of a shovel: it is a model-difference calculation along a
  simulated motion.

## Still open

- The optional fast-motion case needs its own plan and Suhail's decision.
- No figure was planned or made.
