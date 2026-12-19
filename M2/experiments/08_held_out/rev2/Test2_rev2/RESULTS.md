# Test2 rev2: results

- **Run:** 19 December 2026, 12:34:52 (local time), MATLAB R2026b Update 3 (26.2.0.3476561), on the
  user's laptop. One run; no rerun.
- **Commits:** spec frozen in `58cb7b7` after Suhail's approval (07:03 UTC); run from clean `58cb7b7`;
  raw outputs committed in `c59236c`.
- **Script:** `M2/scripts/run_Test2_simscape_calibration.m`, unchanged, MD5
  `eaaf4667a635884f0614fc31a5e4e2d8`, called with `Save` false and `RequireClean` true.
- **Outputs:** `Test2_rev2_results.mat` (MD5 `0eea4f949b9b182c7ab8c76af05bb13f`) and
  `Test2_rev2_log.txt` (MD5 `60eb3c9ef84290c3c505171433340d57`). The 18 November logs and
  `Test2_calibration_results.mat` are unchanged.

## Verdict

All gates of the script **PASS** for E0, E1 and combined. P1 to P4 all **PASS**. Every printed result
digit equals the recorded 18 November 23:48 log.

This is a **provenance run**. It shows that the recorded Test2 numbers come from the committed script and
the saved P08B data, and that a different computer and MATLAB release do not change a printed digit. It
is **not a blind calibration** and adds no new evidence about the physics or a real machine.

## Gates

| Gate | E0 | E1 | Combined |
|---|---|---|---|
| Clean tree | PASS (one check for the whole run) | | |
| G1 input MD5 | PASS | PASS | PASS |
| G2 time base | PASS | PASS | not a separate check (set to true in the script) |
| G3 rank 7, cond < 100 | PASS (16.98) | PASS (61.37) | PASS (15.96) |
| G4 M_d, c < 0.1 %, I_zz < 1 % | PASS | PASS | PASS |
| G5 friction < 5 % | PASS (largest 0.0362 %) | PASS (largest 0.9178 %) | PASS (largest 0.1501 %) |
| G6 R² > 0.9999 | PASS | PASS | PASS |
| Invariants | PASS | PASS | PASS |

G6 and the "algebraic consistency" invariant carry almost no information (`SPEC.md`, "What the gates
cannot show").

## Predictions

| | Result | Note |
|---|---|---|
| P1 | PASS | All gates pass; overall PASS |
| P2 | PASS | All 21 estimates and 21 standard errors equal the recorded ones in every printed digit |
| P3 | PASS | Rank, cond, R² and RMS equal in every printed digit |
| P4 | PASS | 0.00e+00 three times, by construction |

A line-by-line comparison of the two logs finds only these differences: the timestamp and commit line,
which now has no [DIRTY] mark, and the two save-path lines, which are absent because `Save` was false.

## Beyond the printed digits

From `compare_test2_rev2.m` (output `compare_test2_rev2_output.txt`), which reads the two result files:

- The nine stored input signals of the fit, including the computed accelerations, are identical in E0 and
  E1.
- The largest relative difference in an identified parameter is 2.5e-11 (I_zz in E1, 7.1e-06 kg m²).
- R² and rank are identical; RMS differs by at most 3.1e-13 relative.

The inputs of the fit are identical, so the small differences arise in the linear algebra after them. The
two runs used different computers and different MATLAB releases; which of these causes them was not tested.

## Identified parameters (relative error against truth)

| | Truth | E0 | E1 | Combined |
|---|---|---|---|---|
| M_d [kg] | 54300.00 | 54300.01 (+0.0000 %) | 54300.02 (+0.0000 %) | 54300.00 (+0.0000 %) |
| c [m] | −1.3200 | −1.3200 (−0.0001 %) | −1.3200 (−0.0001 %) | −1.3200 (−0.0000 %) |
| I_zz [kg m²] | 287900.0 | 287902.3 (+0.0008 %) | 287897.7 (−0.0008 %) | 287896.9 (−0.0011 %) |
| f_v3 [N m s/rad] | 3800.00 | 3801.37 (+0.0362 %) | 3810.13 (+0.2666 %) | 3805.70 (+0.1501 %) |
| f_c3 [N m] | 340.00 | 339.91 (−0.0261 %) | 339.33 (−0.1957 %) | 339.62 (−0.1108 %) |
| f_v4 [N s/m] | 1473.00 | 1473.14 (+0.0093 %) | 1486.52 (+0.9178 %) | 1473.83 (+0.0562 %) |
| f_c4 [N] | 480.00 | 479.94 (−0.0133 %) | 478.50 (−0.3122 %) | 479.65 (−0.0725 %) |
| RMS (N m and N mixed) | | 10.96 | 7.13 | 9.25 |

The reasons for the size of the errors are in `SPEC.md`, "Physical reason for each prediction".

## What must not be claimed

- That Test2 is a calibration of an unknown load or machine: the applied 100 kN load is known and added
  back, the plant has the same equations and friction law as the fit, and there is no noise.
- That it is an "empty-dipper" test, as the script header says.
- That the standard errors are real uncertainties: the residual sits at a few samples (defect D10).

## Still open

The 11 script defects listed in `SPEC.md` are not fixed. No figure was planned or made.
