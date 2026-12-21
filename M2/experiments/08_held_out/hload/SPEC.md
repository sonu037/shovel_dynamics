# MS02-HLOAD: the P08B closed-loop plant with a horizontal bail force

**LOCKED SPECIFICATION** (21 Dec 2026, after Suhail's typed yes). Draft `13a0bdc`; nothing was run
before the lock. **Approval (D3):** Suhail typed "yes" in the project chat on 2026-12-21 at 13:29:05 UTC
(18:59 IST), in reply to the request for "yes to both" (MS02P05 rev3 and this experiment); it covers
the build, this lock commit, the smoke check and the run (section 10), provided the build passes its
own checks and the smoke passes with no file changed. Any change comes back to him. **Build (section
10, step 1):** `build_M2_TorqueDriven_Validation_Fx.m` (MD5 `f038da04baf803d166306d88dd7ef350`) run on
MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2, from a git worktree of draft `13a0bdc` at
`/tmp/hload_build`, from an empty temporary folder; all its checks passed and it wrote the receipt at
2026-12-21 14:46:30 UTC (receipt time). Model copy `M2/model/M2_TorqueDriven_Validation_Fx.slx`
(126,657 bytes, MD5 `914cb8650740ae769e4fadf6e2493b35`); receipt
`M2/model/M2_TorqueDriven_Validation_Fx_BUILD.txt` (606 bytes, MD5 `ad5af3d1f5fc5695e117fbceea954aac`);
console `/MATLAB Drive/hload_logs/build_console_20261221.txt`. The lock commit adds only these two files
and fills this paragraph and the last row of section 6. This file is not edited after the lock;
results and any failed prediction go in `RESULTS.md` in this folder.

**Plan:** master plan (Claude Doc "Master plan: re-audit and rerun of every milestone", approved
19 Dec 2026), Phase 1, item "P06 to P08B with a horizontal load", run kind R2 (new experiment),
MATLAB Online, paper A. **Evidence class:** VER-IND (independent Simscape integration of the same
model class, as MS02P08B).

**Protocol followed:** `RESEARCH_PROTOCOL/` (experiment defensibility sections 1 to 21, claims
integrity, code explainability).

## 1. Why

Audit 2026-12-03 (`M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md`, finding 12): every P06, P07,
P08A and P08B Simscape analysis had F_x = 0. Since then:

| Experiment | Horizontal load now? | Evidence |
|---|---|---|
| MS02P06 rev2 | Yes, analytically: load cases V, H and VH, crowd rows s_Fx4 = cos q3 | `06_identifiability/rev2/SPEC.md` lines 72, 103, 112 |
| MS02P07 rev2 | Yes: validation on the held-out P04 rev2 `FXY_XY` files (F_x and F_y sines), F_x and F_y errors reported | `07_model_perturbation/rev2/SPEC.md` lines 31, 55, 75 to 83 |
| MS02P08B rev2 and addendum | **No.** "Vertical load only (F_x = 0) and saddle channel only" | `08_held_out/rev2/P08B_addendum/SPEC.md`, "Scope and limits" |

So the open gap is P08B only: the one test in which the load is recovered from an independent,
closed-loop, torque-driven Simscape integration (VER-IND) has never carried a horizontal force, and
its estimator uses the saddle channel alone. The P08B plant cannot apply F_x as it is: its External
Force and Torque block (SID 62) has only the Y input enabled; `run_MS02P08B_simscape.m` sets
`F0_x = 0`, but no block uses that variable (read from the model file, 21 Dec 2026).

**Questions.**

1. Q1. When a horizontal force acts at the bail, how large is the error of the P08B saddle-only load
   estimate, with true parameter values?
2. Q2. Does the two-channel estimate (saddle and crowd) recover both force components from the
   closed-loop Simscape signals?
3. Q3. With the wrong estimator values of P08B (M_d +5 %, I_zz +10 %, c +0.05 m), what errors do the
   two estimators make in F_y and F_x, and does the two-channel error depend on the load?

## 2. What is expected, and why (physical and mathematical model)

The generalised forces of a world-frame force [F_x, F_y] at the bail, a distance s = d4 + 1.5 m from
the saddle pivot along the handle (`M2/scripts/recover_load.m:211`; verified in Simscape with
F_x ≠ 0 by MS02P02 rev2 and rev3, slope −1 on both channels):

    Q3 = s (F_y cos q3 − F_x sin q3)        (saddle torque)
    Q4 = F_x cos q3 + F_y sin q3            (crowd force)

The estimator residuals are R3 = τ3,model − τ3,cmd and R4 = f4,model − f4,cmd, with the M1 equations of
`run_MS02P08B_simscape.m` (`local_model`). With true values, R3 = Q3 and R4 = Q4 (P08B gate G4).

- **Estimator S (P08B, saddle only):** F̂_y = R3/(s cos q3). With true values its error is exactly
  **−F_x tan q3**: the saddle cannot tell a vertical force from a horizontal one.
- **Estimator T (two channels):** the 2 × 2 system above has determinant s (never zero), so
  F̂_y = cos q3 R3/s + sin q3 R4 and F̂_x = −sin q3 R3/s + cos q3 R4. With true values both errors are
  zero.
- **Wrong values in T.** A mass error adds the weight ΔM_d g at the centre of gravity (r = d4 + c from
  the pivot), not at the bail. T returns the bail force that gives the same two generalised forces:
  ΔF̂_y ≈ ΔM_d g (r/s cos² q3 + sin² q3) and ΔF̂_x ≈ ΔM_d g sin q3 cos q3 (1 − r/s) (gravity terms
  only). A lever error Δc adds the torque M_d g Δc cos q3 to R3 only: ΔF̂_y ≈ M_d g Δc cos² q3/s,
  ΔF̂_x ≈ −M_d g Δc sin q3 cos q3/s. These errors depend on the motion, not on the load.

Hand values at mid-stroke (ΔM_d g = M_d g Δc = 26.63 kN (m)):

| | E0 (q3 = 45°, r/s = 7.43/10.25) | E1 (q3 = −12°, r/s = 6.005/8.825) | Predicted mean (section 8) |
|---|---|---|---|
| S error, F_x alone, true values, range | −F_x tan q3, tan q3 from 0.58 to 1.73 | tan q3 from −0.38 to −0.05 | peaks 171 and 38 kN |
| T, M_d +5 %: ΔF̂_y, ΔF̂_x | 22.96, 3.66 kN | 18.48, −1.73 kN | 22.67, 3.49 / 18.59, −1.75 |
| T, c +0.05 m: ΔF̂_y, ΔF̂_x | 1.30, −1.30 kN | 2.89, +0.61 kN | 1.40, −1.24 / 2.85, +0.62 |
| S, M_d +5 % (P08B addendum) | ΔM_d g r/s = 19.3 kN | 18.1 kN | 19.13 / 18.13 |

A consequence worth testing: for a mass error, **T's F_y error is larger than S's**, because
r/s cos² q3 + sin² q3 ≥ r/s whenever r < s. Adding the crowd channel removes the confusion with F_x; it
does not reduce the effect of a wrong mass.

## 3. Symbols

As `P08B_addendum/SPEC.md` ("Symbols"), plus:

| Symbol | Meaning | Unit | Status here |
|---|---|---|---|
| F_x | Horizontal force at the bail, World frame, positive along +x | N | applied, logged (`outF` column 1) |
| F_y | Vertical force at the bail, World frame, positive up | N | applied, logged (`outF` column 2) |
| ω_Fx, φ_Fx | Frequency and phase of F_x | rad/s, rad | fixed per load case |
| f4 | Crowd force commanded by the controller (`f4_cmd`) | N | simulated measurement |
| R3, R4 | Residuals τ3,model − τ3,cmd and f4,model − f4,cmd | N m, N | derived |
| S, T | Saddle-only estimator (P08B) and two-channel estimator | | derived |
| e_y^S, e_y^T, e_x^T | F̂ − F for S (F_y) and T (F_y, F_x) | kN | result |
| V, XY, X | Load cases (section 5) | | fixed |

## 4. Quantities

- **Independent (varied on purpose):** the load case (V, XY, X); the estimator (S, T); the wrong
  estimator value (none, M_d, I_zz, c, all; sizes of `MS02P08B_SPEC.md`).
- **Dependent:** bias, RMS and maximum of e_y^S, e_y^T, e_x^T over the window, per run and value.
- **Controlled (held fixed, as P08B):** plant parameters (Machine A, Rasuli 2014 Table II, read back
  by G0), controller (PID per joint, 15 rad/s), friction law, solver (ode15s, 1e-8/1e-9, MaxStep
  1e-3), motions E0 and E1, 65 s with the window t ≥ 5 s (18,001 samples at 300 Hz), F_y shape
  (100 kN, 2π/9 rad/s).
- **Baseline:** load V on the copy, which must equal the unchanged P08B plant (gate H1) and the P08B
  addendum values (prediction P5).

## 5. Experimental matrix (fixed before execution)

Motions (P08B, `run_MS02P08B_simscape.m` lines 92 to 95): **E0** q3 = 45° ± 15°, d4 = 8.75 ± 2 m,
π/10 rad/s; **E1** q3 = −12° ± 9°, d4 = 7.325 ± 0.275 m, 0.51 rad/s.

| Load | F_y | F_x | Source of the shape |
|---|---|---|---|
| V | 100 kN sin(2π/9 t) | 0 | MS02P08B (the baseline) |
| XY | 100 kN sin(2π/9 t) | 100 kN sin(π/9 t + π/2) | MS02P02 rev3 case E4 ("different frequency and phase") |
| X | 0 | 100 kN sin(π/9 t) | MS02P02 rev3 case E1 ("F_x alone") |

That is 6 simulations on the copy, plus the 2 baseline simulations (E0, E1, load V) by the unchanged
P08B script on the unchanged P08B plant. Each run is evaluated with S and T and the five value sets.
The 100 kN amplitude and the frequencies are test choices with these project sources, not measured
shovel loads.

## 6. Inputs and model copy

| File | MD5 | Role |
|---|---|---|
| `M2/model/M2_TorqueDriven_Validation.slx` (unchanged) | `902455804eb0efb7f6f341e74b52bc7b` | P08B plant; source of the copy; baseline |
| `M2/scripts/run_MS02P08B_simscape.m` (unchanged; git blob, LF) | `5149809b39da9edd274211bb7da5fa44` | baseline, called with `Save` false |
| `M2/scripts/build_M2_TorqueDriven_Validation_Fx.m` (new) | `f038da04baf803d166306d88dd7ef350` | builds the copy |
| `M2/scripts/run_MS02_HLOAD.m` (new) | `63baee14fcbe67ffbd971fed29f49dca` | this experiment |
| `M2/experiments/08_held_out/hload/hload_predict.py` (new) | `143e4c2edd74c48489974bd8b2c3713a` | predictions (section 8) |
| `M2/model/M2_TorqueDriven_Validation_Fx.slx` and `_BUILD.txt` (built 2026-12-21, lock commit) | `914cb8650740ae769e4fadf6e2493b35` and `ad5af3d1f5fc5695e117fbceea954aac` | the copy and its receipt |

**The copy** (`build_M2_TorqueDriven_Validation_Fx.m`) makes exactly the force-path changes that
`build_M2_LoadInjection_Fxy.m` made for MS02P02 rev2 (changes 2 to 4 there), with the F_x frequency
and phase of `build_M2_LoadInjection_FxInd.m` (MS02P02 rev3):

1. A new Sine Wave "Sine Wave Fx": amplitude `F0_x`, frequency `omega_Fx`, phase `phi_Fx`.
2. External Force and Torque (SID 62): Y input off, vector input on, World frame as before; input
   [F_x; F_y; 0] through the existing Simulink-PS Converter2 (SID 66).
3. `outF` (SID 67) logs [F_x F_y].

Not changed: plant, controller, friction, the rounded revolute damping of P08B, solver, logging,
and the empty model workspace. The block numbers (SIDs 62, 65, 66, 67) and their settings were read
from the P08B model file on 21 Dec 2026; the builder checks each one and stops if the source differs.
The MS02P02 rev2 damping change is **not** made, so the copy keeps the P08B plant.

## 7. Method

1. A0 to A1: clean repository at the lock commit; input MD5s (section 6; the copy against its
   receipt).
2. G0 and H0: the plant read back from the copy (P08B G0), and the new force path.
3. Baseline: `run_MS02P08B_simscape('Save', false, 'RequireClean', true)`; its own gates G0 to G5 must
   pass (B0).
4. The six runs on the copy. For each: gates G1 to G4, then S and T with the five value sets. For the V
   runs, gate H1 compares the copy with the baseline signals.
5. Predictions P1 to P5 are printed with PASS or FAIL by the script; the tolerances are in the script
   and in section 8.
6. One results file, `MS02_HLOAD_results.mat` (v7.3; provenance, MD5s, read-back, gates, every error
   table and all 300 Hz signals). The script refuses to overwrite it.

## 8. Gates (must pass; otherwise no claim)

| Gate | Condition | Source of the bound |
|---|---|---|
| A0 | Repository clean, commit recorded | protocol |
| A1 | The MD5s of section 6; copy MD5 = receipt; receipt source MD5 = P08B plant | this plan |
| G0 | Plant read-back from the copy equals Machine A (P08B G0 tolerances) | `MS02P08B_SPEC.md` section 4 |
| H0 | Force block: vector input on, Y input off, World frame; Sine Wave Fx uses `F0_x`, `omega_Fx`, `phi_Fx`; `outF` fed by outF Mux | this plan (the builder's own checks) |
| B0 | The unchanged P08B script passes its own gates on the unchanged plant | `MS02P08B_SPEC.md` |
| G1 | Logged F_x and F_y equal the commanded sines within 0.1 N (1e-6 of 100 kN); each component that is on peaks within 0.5 % of 100 kN | P08B G1 (0.5 %); 1e-6 = P08B identity bound |
| G2 | Trajectory: q3 mid within 0.5°, d4 mid within 0.02 m, half-ranges within 5 % | P08B G2 |
| G3 | Wiring: joint torque = command − Coulomb within 1e-6 relative | P08B G3 |
| G4 | With true values, R3 = Q3 within 1e-6 of peak Q3 and R4 = Q4 within 1e-6 of 100 kN, with F_x ≠ 0 | P08B G4 |
| H1 | Load V on the copy = the baseline: same time grid (1e-9 s); q3, d4, q̈3, d̈4, τ3, f4 and F_y within 1e-6 of their peaks; logged F_x exactly 0 | P08B grid check and identity bound |

## 9. Predictions (fixed before execution)

**P1. S under a horizontal load (Q1).** With true values, e_y^S = −F_x tan q3 at every sample, within
1 N. Bound: the P08B G4 bound (1e-6 of peak Q3, about 1.7e6 N m here) divided by the smallest
s cos q3 in the window (at least 8.25 m × cos 60° = 4.1 m in E0, 8.0 m in E1) is 0.42 N; 1 N rounds it
up. Sizes (kN, bias / RMS / max over
the window):

| Motion | XY | X |
|---|---|---|
| E0 | +31.109 / 85.495 / 173.28 | −11.321 / 76.604 / 170.58 |
| E1 | −2.516 / 17.515 / 38.29 | +1.998 / 17.532 / 38.38 |

The bias depends on the window (60 s is not a whole number of periods of F_x tan q3); RMS and maximum
are the robust numbers.

**P2. T recovers both components (Q2).** With true values, |e_y^T| and |e_x^T| ≤ 0.1 N at every sample,
in all six runs.

**P3. The full error tables (Q3).** Every bias and RMS of e_y^S, e_y^T and e_x^T, for the five value
sets and six runs, within **± 0.005 kN** of the table printed by `hload_predict.py` (stored in
`hload_predict_output.txt` and copied into `run_MS02_HLOAD.m`, `local_predictions`). Selected values
(bias / RMS, kN):

| Run | Values | S, F_y | T, F_y | T, F_x |
|---|---|---|---|---|
| E0 V | all wrong | +21.897 / 21.900 | +24.150 / 24.159 | +2.192 / 2.213 |
| E0 XY | all wrong | +53.006 / 95.649 | +24.150 / 24.159 | +2.192 / 2.213 |
| E0 X | M_d +5 % | +7.806 / 75.990 | +22.668 / 22.714 | +3.490 / 3.532 |
| E1 V | all wrong | +21.320 / 21.325 | +21.594 / 21.603 | −1.086 / 1.134 |
| E1 XY | all wrong | +18.805 / 25.538 | +21.594 / 21.603 | −1.086 / 1.134 |
| E1 X | c +0.05 m | +5.027 / 18.155 | +2.854 / 2.855 | +0.619 / 0.705 |

Why ± 0.005 kN: `hload_predict.py` integrates the same closed loop (plant equations, P08B controller,
the plant's rounded damping) in Python (Radau, relative tolerance 1e-10; unchanged to six decimals at
1e-12). With load V it reproduces the Simscape values of the P08B addendum (19 Dec, R2026b, MATLAB
Online) to all four printed decimals, for all ten values of both motions (largest difference below
0.00005 kN). ± 0.005 kN is the addendum's own P1 tolerance, kept unchanged.

**P4. T's error does not depend on the load.** For each motion and each wrong value, the bias and RMS
of e_y^T and e_x^T differ between V, XY and X by at most 0.002 kN (predicted spread 0.00017 kN in E0,
0.00007 kN in E1). Reason: the error is the difference of two model evaluations along the motion
(section 2), and the loads change the motion only through millimetre tracking errors.

**P5. The baseline is reproduced.** The S values of the V runs on the copy equal the P08B addendum's
printed values (Part B) within 0.001 kN (the addendum's P4 criterion).

**Status of the predictions.** P1, P2 and P5 follow from the equations and from earlier runs; they test
that the copy applies F_x as `recover_load.m` assumes, inside a closed loop. P3 and P4 are numbers
nobody has produced in Simscape; they come from an independent integration in another language.

## 10. Steps after approval (MATLAB Online, as MS02P08B addendum and R0-M1M2-26b)

Suhail's typed approval of this draft covers steps 1 to 5 if the build passes its own checks and the
smoke check passes with no file changed. Anything else is reported and comes back to him.

1. **Build.** In `/MATLAB Drive/shovel_dynamics`, fetch the draft commit and add a git worktree of it
   outside the clone (`/tmp/hload_build`). From an empty temporary folder:
   `addpath('/tmp/hload_build/M2/scripts'); build_M2_TorqueDriven_Validation_Fx`. Console kept in
   `/MATLAB Drive/hload_logs/`. Download the `.slx` and the receipt (Files panel), then remove the
   worktree.
2. **Lock commit** (laptop): check the downloaded `.slx` against the receipt's MD5; commit it and the
   receipt to `M2/model/`, and fill the status paragraph of this file (build time, MATLAB version,
   both MD5s). Nothing else changes. Push.
3. **Smoke check** from the lock commit (clean clone, detached), from an empty temporary folder:
   `run_MS02_HLOAD('SmokeTest', true)`: 2 s of E0 V and E0 XY on the copy and of E0 on the P08B plant;
   gates A0, A1, G0, H0, B0, G3, G4 and H1; saves nothing. It must print `GATES OVERALL: PASS` and
   leave `git status` clean.
4. **One full run** from the lock commit, from an empty temporary folder, console captured outside
   the repository with `diary`:

```matlab
d = tempname; mkdir(d); cd(d);
addpath('/MATLAB Drive/shovel_dynamics/M2/scripts');
diary('/MATLAB Drive/hload_logs/MS02_HLOAD_log.txt'); R = run_MS02_HLOAD; diary off
```

5. **Transfer**: the results file and the log are downloaded, checked by MD5 on the laptop and
   committed unchanged in this folder. If MATLAB stops for a technical reason before the results file
   is written, the same command is started again and the stop is recorded in `RESULTS.md`.

## 11. If a gate or prediction fails

- **A0, A1, G0, H0, B0 or the build checks fail:** nothing is claimed; report and stop.
- **G1 to G4 or H1 fail:** the copy does not apply or log the load as intended, or differs from P08B;
  no estimator result is claimed. Investigate at the input, model and signal levels (protocol
  section 20) under a new plan.
- **P1 or P2 fails** while the gates pass: the closed-loop plant does not obey Q = JᵀF with F_x; this
  would contradict MS02P02 rev2 and rev3 and is reported as such.
- **P3 or P4 fails:** report each value and its difference. The Python integration is then the first
  suspect, not the Simscape run; its code is in this folder.
- **P5 fails:** the copy does not reproduce P08B; no comparison with P08B is claimed.
- No tolerance, case or script is changed after the lock, and there is no second run without a new,
  approved plan.

## 12. Scope and limits

- **Same model class.** Plant and estimator use the same rigid two-joint equations and the same tanh
  friction law; only the integration (Simscape Multibody, closed loop) is independent. This is
  VER-IND, not validation (M1 findings M1-01 and M1-03: the real machine is rope- and rack-driven).
- Noise-free signals; the acceleration is Simscape's sensed value (no real sensor has it; noise is
  Milestone 4).
- Machine A values; two slow motions; one load station (the bail point); sine loads of 100 kN. The
  loads are test shapes from MS02P02 rev3, not a digging-force model.
- The force acts at the bail point only. A real digging force acts on the bucket lip, away from the
  handle axis (P05 audit finding P05-4): such an offset is not tested here.
- One size and one sign per wrong value, as P08B.

## 13. Code checks done before this draft (21 Dec 2026, cloud, no MATLAB)

- Both MATLAB files parse in GNU Octave 8.4.0.
- The evaluation functions of `run_MS02_HLOAD.m` (copied out unchanged into separate files) were run in
  Octave on signals exported from `hload_predict.py`: every gate the signals allow passes and the
  printed tables equal the predictions (P3 maximum difference 0.00000 kN; P4 spreads 0.00017 and
  0.00007 kN; P5 0.00004 kN).
- Negative checks: a logged F_x with the wrong sign fails G4, P1, P2 and P3; a saddle torque 0.1 %
  too high fails G4 and P3; a copy that differs from the baseline by 1e-5 in q3 fails H1.
- Files and outputs: `code_tests/` in this folder.
- Not checkable without MATLAB: Simulink calls (`load_system`, `sim`, block parameters), the builder
  as a whole, and the P08B script call. The build step and the smoke check are their first runs.

## 14. After the run (only if approved)

`RESULTS.md` (answers to Q1 to Q3, gates, predictions, numbers with sources), the log and the results
file, registry rows (EXPERIMENTS, RUNS, ARTEFACTS), a dated note in `M2_README.md` and in the claims
rows of P08B, and an entry in `research_log.md`. No figure is planned; any figure is drawn later from
the saved results file by a committed script.
