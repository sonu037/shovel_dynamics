# MS02-HLOAD: results

**Experiment:** MS02-HLOAD, the P08B closed-loop Simscape plant with a horizontal bail force. Run kind R2 (new
experiment), evidence class VER-IND, paper A. Spec `SPEC.md` (draft `13a0bdc`, locked `e828cd4`), run record
`RUN_RECORD.md`. Run stamp `20261221_151146` (MATLAB Online, MATLAB 26.2.0.3468271 R2026b Update 2, 21 Dec 2026,
15:11:46 to 15:19 UTC, clean clone at `e828cd4`). Outputs committed unchanged in `97a02b1`: `MS02_HLOAD_log.txt`
(136 lines), `MS02_HLOAD_results.mat` (v7.3, 11,541,223 bytes), `console/` (build and smoke consoles); MD5 list
`HLOAD_TRANSFER_MD5.txt`. "Log line n" below is a line of `MS02_HLOAD_log.txt`; `R.…` is a field of the results
file. Numbers are in kN as bias / RMS / max|e| over the window t ≥ 5 s (18,001 samples at 300 Hz), unless stated.

**Status since 28 December 2026: Audited with limits. Quote only what section 5 of the audit allows (`M2/audit/horizontal_load_audit_2026-12-28/AUDIT.md`).** All numbers were reproduced.
The corrections are the dated notes in this file; nothing was deleted, and no limit was changed.

## 1. Answers

*[Audit note 2026-12-28, finding 3: E0 is not a motion of a rope shovel, because the rope would have to push for 44 % of the cycle. All E0 numbers in this file are checks of the equations, not errors of a shovel. For a shovel use E1 only.]*

**Q1. Saddle-only estimate under a horizontal force, true values.** The P08B estimator S is wrong by exactly
−F_x tan q3: the largest difference from −F_x tan q3 at any sample of the six runs is 2.773e-07 N (bound 1 N;
log lines 40, 58, 74, 90, 108, 124; `R.runs.<id>.S_identity_N`). With F_x of 100 kN amplitude:

| Motion (q3 range in the window) | Load XY (F_x and F_y) | Load X (F_x alone) | Source |
|---|---|---|---|
| E0 (30° to 60°) | +31.1093 / **85.4950** / 173.2755 | −11.3210 / **76.6042** / 170.5801 | log lines 60, 76 |
| E1 (−21° to −3°) | −2.5158 / **17.5145** / 38.2850 | +1.9975 / **17.5325** / 38.3838 | log lines 110, 126 |

In E0 the RMS error (76.6 to 85.5 kN) is larger than the RMS of the 100 kN sine itself (70.7 kN; tan q3 from 0.58
to 1.73); in E1 it is about a quarter of it (17.5 kN; tan q3 from −0.38 to −0.05). The bias depends on the window (60 s is not a whole number of periods of F_x tan q3); RMS and
maximum are the robust numbers (SPEC section 9, P1).

*[Audit note 2026-12-28, finding 5: XY and X have the same F_x, only shifted in time. The difference between 76.6 and 85.5 kN comes from the 60 s window, so the RMS of E0 is not a robust number and the two values are not a range of loads.
The RMS of E1 and the rule −F_x tan q3 are robust.]*

*[Audit note 2026-12-28, finding 9: in the window the RMS of F_x is 71.8 kN (XY) and 69.6 kN (X), not 70.7 kN. The comparison does not change.]*

*[Audit note 2026-12-28, finding 4: "exactly" here and "largest error 2e-07 N" in Q2 say that model and code agree. Plant and estimator have the same equations, so this is not an accuracy.]*

**Q2. Two-channel estimate, true values.** Yes. The estimator T (saddle and crowd channels) recovers both force
components from the closed-loop Simscape signals: largest error at any sample 2.167e-07 N in F_y and 1.385e-07 N in
F_x over all six runs (bound 0.1 N; log lines 39, 57, 73, 89, 107, 123; `R.runs.<id>.err.none.Ty`, `.Tx`).

**Q3. Wrong estimator values (M_d +5 %, I_zz +10 %, c +0.05 m).** T's errors do **not** depend on the load (largest
spread of any bias or RMS over V, XY and X: 0.00017 kN in E0, 0.00007 kN in E1; log lines 132, 133;
`R.loadfree.maxspread`), but they are **not smaller** than S's:

*[Audit note 2026-12-28, finding 1: **"not smaller" is withdrawn as a general sentence.** The table compares without a horizontal force. There T's F_y error is larger for a wrong mass and smaller for a wrong centre of gravity.
With a horizontal force and all three wrong values T is better in all four runs. RMS of F_y, T against S: E1 21.6 against 25.5 kN (XY) and 29.1 kN (X); E0 24.2 against 95.6 and 76.5 kN.]*

| Wrong value | Motion | S, F_y, load V | T, F_y | T, F_x | Source |
|---|---|---|---|---|---|
| M_d +5 % | E0 | +19.1275 / 19.1404 | **+22.6678 / 22.7136** | +3.4905 / 3.5324 | log line 43 |
| M_d +5 % | E1 | +18.1326 / 18.1332 | **+18.5948 / 18.6012** | −1.7476 / 1.8786 | log line 93 |
| c +0.05 m | E0 | +2.6417 / 2.6849 | +1.4001 / 1.5728 | −1.2382 / 1.2587 | log line 45 |
| c +0.05 m | E1 | +3.0290 / 3.0341 | +2.8543 / 2.8546 | +0.6193 / 0.7047 | log line 95 |
| I_zz +10 % | E0 | −0.0041 / 0.0781 | +0.0119 / 0.0405 | +0.0018 / 0.0351 | log line 44 |
| I_zz +10 % | E1 | +0.0074 / 0.0974 | +0.0026 / 0.0909 | +0.0111 / 0.0239 | log line 94 |
| all three | E0 | +21.8971 / 21.8997 | +24.1498 / 24.1587 | +2.1922 / 2.2129 | log line 46 |
| all three | E1 | +21.3204 / 21.3247 | +21.5944 / 21.6030 | −1.0861 / 1.1336 | log line 96 |

(T values of the V runs; the XY and X runs give the same to 0.0002 kN, log lines 61 to 64, 77 to 80, 111 to 114,
127 to 130.) Under a horizontal load S carries both errors at once: with all three values wrong, S has RMS
95.6493 kN (E0 XY), 76.5045 kN (E0 X), 25.5385 kN (E1 XY) and 29.1458 kN (E1 X) (log lines 64, 80, 114, 130).

**What this says for the paper A question.** In this model class the crowd channel removes the confusion between
F_y and F_x (Q1, Q2), and its error under wrong values is a fixed offset that does not depend on the load (Q3).
It does not reduce the effect of a wrong dipper mass: for M_d +5 %, T's F_y error is larger than S's (22.67 against
19.13 kN in E0, 18.59 against 18.13 kN in E1), as SPEC section 2 predicted from r/s cos² q3 + sin² q3 ≥ r/s, and T
adds an F_x error of 3.49 kN (E0) or −1.75 kN (E1). So M_d and c must be calibrated before either estimate is used;
on these slow motions I_zz matters less than 0.1 kN in bias. These statements hold for the conditions of
SPEC section 12 only (section 6 below).

*[Audit note 2026-12-28, finding 6: "fixed offset" means that the error does not depend on the load. It does change with the position of the handle.]*

## 2. Gates (SPEC section 8)

| Gate | Result | Source |
|---|---|---|
| A0 clean repository, commit recorded | PASS: commit `e828cd4`, clean 1 | log line 1; `R.meta.commit`, `R.meta.dirty` false |
| A1 input MD5s; copy = receipt; receipt source = P08B plant | PASS: source `902455…`, copy `914cb865…` = receipt, P08B script `5149809b…`, builder `f038da04…` | log line 3; `R.md5` |
| G0 plant read-back from the copy | PASS: Md 54300.0, c −1.3200, Izz 287900.0, fv3 3800.0000 (3800.00002431, the P08B rounded damping; tolerance 1e-4 relative), fv4 1473.0, fc3 340.0, fc4 480.0, g 9.80665 | log line 4; `R.readback` |
| H0 force path | PASS: vector input on, Y input off, World frame; Sine Wave Fx uses F0_x, omega_Fx, phi_Fx; outF fed by outF Mux | log line 5; `R.readback.forceVector`, `.fxSine`, `.outF2` |
| B0 unchanged P08B script on the unchanged plant | PASS: its run 20261221_151818, G0 to G5 PASS for E0 and E1, OVERALL PASS (G5: +21.90 / +21.32 kN as predicted) | log lines 7 to 31; `R.meta.baseline_meta.allPass` |
| G1 logged F_x, F_y = commanded | PASS, all six runs: largest difference 0.00e+00 N; peaks 100.0 kN where on | log lines 35, 53, 69, 85, 103, 119; `R.runs.<id>.forcelog` |
| G2 trajectory | PASS, all six: q3 mid within 0.003°, d4 mid within 0.0008 m, half-ranges within 0.3 % | log lines 36, 54, 70, 86, 104, 120 |
| G3 wiring | PASS, all six: 0.00e+00 | log lines 37, 55, 71, 87, 105, 121; `R.runs.<id>.wiring` |
| G4 identity with F_x ≠ 0 | PASS, all six: largest 6.36e-12 of peak Q3 (E1 X) and 3.78e-15 of 100 kN (E0 V) | log lines 38, 56, 72, 88, 106, 122; `R.runs.<id>.identity` |
| H1 copy with load V = P08B plant | PASS, E0 and E1: same grid; q3, d4, q̈3, d̈4, τ3, f4 and F_y relative differences exactly 0; logged F_x exactly 0 | log lines 47, 97; `R.runs.E0_V.H1`, `R.runs.E1_V.H1` |

`GATES OVERALL: PASS` (log line 135; `R.meta.gatesPass`). H1 also shows that the three Solver Configuration
parameters added when the copy was saved in R2026b (RUN_RECORD section 3) change no signal.

## 3. Predictions (SPEC section 9, written before the run)

| | Prediction | Outcome |
|---|---|---|
| P1 | e_y^S = −F_x tan q3 within 1 N, all samples; sizes as in the SPEC table | **Holds.** Largest 2.773e-07 N. Sizes: E0 XY +31.1093 / 85.4950 / 173.2755 (predicted +31.109 / 85.495 / 173.28), E0 X −11.3210 / 76.6042 / 170.5801 (−11.321 / 76.604 / 170.58), E1 XY −2.5158 / 17.5145 / 38.2850 (−2.516 / 17.515 / 38.29), E1 X +1.9975 / 17.5325 / 38.3838 (+1.998 / 17.532 / 38.38) |
| P2 | T within 0.1 N, all samples, six runs | **Holds.** 2.167e-07 N (F_y), 1.385e-07 N (F_x) |
| P3 | every bias and RMS within ± 0.005 kN of `hload_predict.py` | **Holds.** Largest difference 4.99e-07 kN (E0 X), which is the rounding of the predictions (stored to six decimals). Per run: 4.48e-07, 4.97e-07, 4.99e-07, 4.70e-07, 4.93e-07, 4.80e-07 kN (`R.runs.<id>.pred.P3_maxdiff`). What this agreement does and does not test: section 4 |
| P4 | T's bias and RMS differ between V, XY and X by at most 0.002 kN (predicted spread 0.00017 / 0.00007 kN) | **Holds**, with the predicted spreads: 0.00017 kN (E0), 0.00007 kN (E1) (log lines 132, 133) |
| P5 | S values of the V runs = P08B addendum Part B within 0.001 kN | **Holds.** 0.00004 kN in both motions (4.22e-05 and 4.09e-05 kN; log lines 49, 99; `R.runs.E0_V.addendum.maxdiff`) |

The consequence named in SPEC section 2 (for a mass error T's F_y error is larger than S's) holds in both motions
(section 1). The hand values at mid-stroke in SPEC section 2 were approximations, not predictions with a
tolerance; the run gives T, M_d: 22.67 / 3.49 kN (hand 22.96 / 3.66) in E0 and 18.59 / −1.75 kN (18.48 / −1.73) in
E1; T, c: 1.40 / −1.24 kN (1.30 / −1.30) and 2.85 / +0.62 kN (2.89 / +0.61).

## 4. Checks added after the run (not in the spec)

Script `check_HLOAD_tables.py` (this folder; output `check_HLOAD_tables_output.txt`, written 22 Dec 2026 in the
cloud, Python 3 with numpy, scipy, h5py). It reads only the committed results file and `hload_predict.py`, and
changes no number or verdict of the run.

1. **Independent recomputation of the tables.** Every bias, RMS and maximum of the six runs and five value sets,
   recomputed from the saved 300 Hz signals with the model and estimator of `hload_predict.py` (a Python
   implementation separate from `run_MS02_HLOAD.m`, `local_evaluate`): largest difference from the stored MATLAB
   tables 7.3e-14 kN. P1 (2.264e-07 to 2.773e-07 N) and P4 (0.00017 and 0.00007 kN) recomputed equal.
2. **What P3 tests.** The same tables computed on the commanded motion (the reference sines, no closed loop, no
   tracking error) differ from the run's tables by at most 0.00017 kN for T, and by up to 0.019 kN for S (E0 XY;
   0.011 kN E1 XY, 0.003 kN E0 X). The run's tracking errors are at most 0.0225° and 2.2 mm (E1 XY, E0 XY). So:
   - For T, the error tables are fixed by the commanded motion and the model equations (SPEC section 2). P3's
     agreement for T confirms the arithmetic and that the Simscape plant obeys Q = JᵀF with F_x ≠ 0; it is not
     a test of the closed-loop integration.
   - For S under a horizontal load, the term −F_x tan q3 depends on the actual q3, and the 0.0175° tracking error
     in E0 XY moves the RMS by 0.019 kN, more than the P3 tolerance. P3's agreement to 5e-07 kN therefore also
     shows that the Python closed loop of `hload_predict.py` reproduces the Simscape tracking errors.
   - In neither case is P3 an independent test of the model class: plant and estimator have the same equations
     and friction law (SPEC section 12).

## 5. Reported, not gates

- Smoke (RUN_RECORD section 4): the baseline P08B smoke prints G1 and G2 FAIL over 2 s; P08B does not count them in
  a smoke (its own rule), and the full baseline passes them (log lines 14, 15, 23, 24).
- Wall time per 65 s simulation: 5.1 to 11.2 s (log lines 13, 22, 34, 52, 68, 84, 102, 118).
- The results file keeps all 300 Hz signals from t = 0 (19,501 samples per signal and run), the commanded
  references, the model variables of each run, every error table (`R.runs.<id>.err`) and the predictions
  (`R.pred`).

## 6. What may be claimed, and what may not

May be claimed (registry status Recorded until audited):
- In the P08B closed-loop Simscape plant (VER-IND: independent integration, same model class), a horizontal force
  at the bail biases the saddle-only load estimate by exactly −F_x tan q3 (to 3e-07 N). With a 100 kN horizontal
  sine, RMS 76.6 to 85.5 kN at q3 = 30° to 60° (E0) and 17.5 kN at q3 = −21° to −3° (E1).
- The two-channel estimate recovers F_x and F_y from the same signals to 2.2e-07 N with true values.
- With wrong values (M_d +5 %, c +0.05 m, I_zz +10 %), the two-channel errors do not depend on the load (spread
  0.00017 kN or less) and are F_y +24.15 / +21.59 kN and F_x +2.19 / −1.09 kN with all three wrong (E0 / E1). For
  a mass error the two-channel F_y error is larger than the saddle-only one (22.67 against 19.13 kN in E0).
- Hence, for this model class: the second channel separates F_x from F_y; it does not remove mass or COG errors,
  which must be calibrated first.

May not be claimed:
- Validation of any kind, or anything about the real machine (rope- and rack-driven; M1 findings M1-01, M1-03).
- Anything with sensor noise, quantisation or 30 Hz sampling (the estimator uses Simscape's sensed acceleration),
  fast motions, loads away from the bail point (P05 audit finding P05-4), a payload mass instead of a bail force,
  or other sizes and signs of the wrong values.
- That P3 is an independent check of the numbers (section 4).
- That the copy equals the P08B plant with F_x ≠ 0 beyond what G1 to G4, P1 and P2 show: H1 compares them with
  load V only.

*[Audit note 2026-12-28, further limits:]*
- *Finding 2: the crowd friction was known exactly and was tiny (at most 1.4 kN). An error of the crowd force goes directly into the two-channel reading. So "two channels are better" is not shown for a real crowd drive.*
- *Finding 7: each wrong value had one size and one sign. Errors of opposite sign can hide each other.*
- *Finding 8: gate G1 (logged force = commanded force) compares two copies of the same sine and cannot fail. Gate G4 and the energy balance of the audit show that the force acts as intended.*
- *Finding 10: P1 to P5 follow almost completely from the equations or from earlier runs. "All predictions hold" is no proof.*
- *Finding 13: reading both parts of the digging force from the drives is known (Hu 2013, Palomba 2019, Madau 2021, Werner 2025). This test is a supporting check for paper A, not a contribution of its own.*

## 7. Records

Run record `RUN_RECORD.md`; outputs `97a02b1`; added check `check_HLOAD_tables.py` and its output; registry rows
`MS02-HLOAD` (EXPERIMENTS: Recorded), `MS02-HLOAD/smoke` and `MS02-HLOAD/1` (RUNS), ARTEFACTS rebuilt; dated notes
in `M2_README.md` (MS02P08 Part B) and in the `claims.md` rows of MS02P08B rev2 and the MS02P08B addendum; research
log entry of 22 Dec 2026.
