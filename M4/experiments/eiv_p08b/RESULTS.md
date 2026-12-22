# MS04-EIV: results

**Experiment:** MS04-EIV, how sensor noise biases the calibration of the seven parameters and how much of it reaches the load estimate. Run kind R2 (new
experiment), evidence class VER-IND, paper B. Spec `SPEC.md` (draft `6915ff7`, locked `8f44175`). Run on 22 Dec 2026, 09:29:27 UTC, from the clean commit `f01b7d5`, with
`python -I run_MS04_EIV.py --data simscape --out results` (cloud, Python 3.13.18, numpy 2.5.5, scipy 1.18.1, h5py 3.16.0; 1,000 noise records per level, seed 20261222). One run, no restart.
Outputs committed unchanged in `4174c71`: `results/MS04_EIV.log`, `.json` and `_records.npz` (every single calibration). "Log" below is `results/MS04_EIV.log`.

All numbers are simulation numbers. The noise levels C1 to C3 and the encoder data are **assumptions without a source from a real machine**.

**Status: Audited, 22 December 2026** (`M4/audit/MS04_new_experiments_audit_2026-12-22/AUDIT.md`, accepted by Suhail, card, 11:36 UTC). Only the statements in section 6 of that report may be quoted.
Corrections of that audit are marked *[Correction 2026-12-22, M4B-…]* below. No number was changed and nothing was run again. Values marked *diagnostic* were computed in the audit and may not be quoted.

## 1. Answers

![MS04-EIV: inertia error and load error of five calibration methods](MS04_EIV_figure.png)

Calibration from E0 and E1 together, at three noise levels: C1 (speeds 1 mrad/s and 1 mm/s, saddle torque 10 kN m, crowd force 1 kN), C2 (3 times larger), C3 (10 times larger).

**Q1. How large are the bias and the scatter?** Inertia Izz: mean error in % (standard deviation of **one** calibration in brackets). Source: log, rows `E0+E1/C1` to `C3`.

| Arm | C1 | C2 | C3 |
|---|---|---|---|
| LS, raw speeds | −583.09 (9.12) | −914.36 (9.79) | −967.12 (9.75) |
| LSF, zero-phase low-pass 1.5 Hz | −3.65 (2.70) | −27.32 (8.36) | −235.81 (30.32) |
| LSP, encoder positions | +0.50 (2.47) | +0.62 (7.40) | +0.96 (23.79) |
| IV, instrument with the P08B wrong parameters | −0.56 (2.64) | −0.38 (7.89) | −0.32 (25.51) |
| IVX, instrument from a badly known machine | −0.99 (3.15) | −0.92 (9.42) | −0.43 (31.16) |
| IVO, oracle instrument (not possible in the field) | −0.56 (2.64) | −0.38 (7.89) | −0.32 (25.51) |

- With raw speeds the inertia comes out **negative** (error below −100 %), and the scatter of about 10 % is small beside the bias. Repeating the calibration does not reveal the error.
  *[Correction 2026-12-22, M4B-4: wrong example. With raw speeds the inertia is negative in 100 % of the calibrations, so the error is visible. The hidden case is LSF at C2: −27 % with a scatter of 8 %, never negative.]*
- *[Added 2026-12-22, M4B-3: these percentages have a small denominator. Izz is only 8.8 % (E0) and 12.8 % (E1) of the inertia the saddle motor feels, J = Izz + Md (d4 + c)². At C2 the error of J is −80 / −117 % for LS and
  −2.4 / −3.5 % for LSF (diagnostic). A paper must show both.]*
- Mass and lever arm suffer much less: with LS Md is wrong by −0.48 / −0.61 / −0.77 % and c by +2.69 / +3.23 / +0.37 %; with LSP, IV and IVX both are within 0.03 % on average.
- The mean is right for LSP, IV and IVX, but **one** calibration still scatters. At C2 only 49 % (LSP, IV) and 41 % (IVX) of the calibrations are within 5 % of the true Izz; at C3 13 to 15 %.
- **Friction of the saddle (fv3, fc3) cannot be identified by any arm.** The smallest scatter of one calibration is 118 % of the true value (LSP, C1, fc3).

**Q2. Which method removes the bias without knowing the exact motion?** Two do: an instrument from a simulation (IV, and also IVX with a mass wrong by 20 %, an inertia wrong by 50 % and a
five times slower controller), and simply differentiating the encoder positions instead of the noisy speeds (LSP). A low-pass filter alone does not (LSF). The bias comes from the noise of the
speeds, not of the torques: LSF gives −27.55 % with speed noise only (level V2) and −0.59 % with torque noise only (T2).
*[Correction 2026-12-22, M4B-5: "a low-pass filter alone does not" holds at 1.5, 3 and 6 Hz; the small value at 0.75 Hz is a cancellation (table below). LSF depends strongly on the cut-off, IV and LSP hardly. In the **load**, LSF costs at most 0.10 kN at C1 and
0.44 kN at C2 (97.5 % of the calibrations), so at these levels it is good enough for the load. M4B-6: LSP is the usual method of robot identification (Janot et al. 2014, abstract read), not a new way.
M4B-7: the instrument of IV equals the true motion within 0.004 mrad and 0.05 mm, so only IVX shows that a badly known machine is enough.]*

**Q3. How many kN reach the load?** Fy error that the parameter error alone causes on the noise-free P08B motions, rms over t ≥ 5 s, in kN: median of the 1,000 calibrations (value that 97.5 % of them
stay below).

| Arm | C1, on E0 | C1, on E1 | C2, on E0 | C2, on E1 | C3, on E0 | C3, on E1 |
|---|---|---|---|---|---|---|
| LS | 4.16 (4.28) | 5.55 (5.71) | 6.66 (6.82) | 8.75 (8.94) | 7.76 (8.08) | 9.92 (10.25) |
| LSF | 0.05 (0.10) | 0.05 (0.10) | 0.25 (0.38) | 0.29 (0.44) | 1.82 (2.30) | 2.29 (2.89) |
| LSP | 0.05 (0.08) | 0.05 (0.08) | 0.12 (0.22) | 0.12 (0.21) | 0.41 (0.75) | 0.39 (0.70) |
| IV | 0.05 (0.09) | 0.04 (0.08) | 0.13 (0.26) | 0.13 (0.23) | 0.45 (0.89) | 0.43 (0.79) |
| IVX | 0.06 (0.16) | 0.06 (0.13) | 0.18 (0.46) | 0.17 (0.36) | 0.62 (1.48) | 0.57 (1.20) |

For comparison: the uncalibrated P08B wrong set (Md +5 %, Izz +10 %, c +0.05 m) costs 21.90 kN (E0) and 21.32 kN (E1) under the 100 kN load (MS02P08B rev2 and addendum). So on these motions
a calibration with LSP or IV leaves less than 1 kN in 97.5 % of the cases, even at C3, although Izz itself may be wrong by 25 %: slow motions excite the inertia weakly, so its error costs
little load. This would not hold for a fast motion.

**The filter setting matters for LSF, hardly for the others** (level C2, E0 and E1 together, Izz mean error in %; no best value was picked):

| Cut-off | 0.75 Hz | 1.5 Hz (main) | 3 Hz | 6 Hz |
|---|---|---|---|---|
| LSF | −0.86 | −27.32 | −177.38 | −638.03 |
| IV | +4.30 | −0.38 | +0.24 | +0.21 |
| LSP | +3.13 | +0.62 | +0.70 | +0.29 |

At 0.75 Hz the filter itself starts to distort the motion: IV and LSP then carry a bias of 3 to 4 %, and the small value of LSF is two errors of opposite sign that happen to cancel, not a good method.

**Calibration from one motion alone** is worse: at C2 the scatter of Izz with IV is 16.73 % from E0 alone and 9.23 % from E1 alone, against 7.89 % from both; LSF is biased by −63.24 % and −15.19 %.
A fit to E1 alone judged on E0 (IV, C2) costs 0.18 (0.36) kN; a fit to E0 alone judged on E1 costs 0.22 (0.42) kN.

## 2. Gates (SPEC section 5)

| Gate | Result | Source |
|---|---|---|
| G1 input files (MD5) and 30 Hz time grid | **PASS**, largest time error 1.4e-14 s | log |
| G2 LS without noise = saved Test2 rev2 parameters (1e-6 relative) | **PASS**, largest difference 3.1e-11 | log |
| G3 instrument simulation with true parameters = Simscape motion (1e-6) | **PASS**, largest difference 9.3e-9 | log |

## 3. Predictions (SPEC section 6), marked by the script

| | Bound | Measured | Result |
|---|---|---|---|
| P1 | 798 medians within 0.25 of the scatter of the stand-in table | largest 0.129 | **holds** |
| P2 | LS: Izz below −500 %, load error above 4 kN, C1 to C3 | −583 % and 4.16 kN at the least bad level | **holds** |
| P3 | LSF: the bias comes from the speed noise (about −27 % at V2, below 2 % at T2) | −27.6 %, −0.59 % | **holds** |
| P4 | LSF: Izz about −4 / −28 / −234 % | −3.6 / −27.3 / −236 % | **holds** |
| P5 | LSP, IV, IVX, IVO: mean error of Md, c, Izz within 4 % | largest 0.99 % | **holds** |
| P6 | 97.5 % of the load errors at most 1.0 kN (LSP, IV), 1.8 kN (IVX) | 0.89 kN, 1.48 kN | **holds** |
| P7 | Scatter of fv3 and fc3 above 100 % in every arm | smallest 118 % | **holds** |
| P8 | IV = IVO in every record (Izz within 1 %) | largest difference 0.00 % | **holds** |

**This is weaker evidence than eight correct predictions sound.** The stand-in has the same equations as the Simscape plant and the noise is added by the script, so the numbers were nearly known (SPEC
section 6). The predictions check the work; they are not a test of the model class.

*[Added 2026-12-22. M4B-8: the table has 819 medians; P1 leaves out the 21 of V2/LSP, whose scatter is zero because speed noise does not reach LSP. M4B-9: the script fixed the bounds of P3 and P4 before the run:
V2 below −20 %; C1 / C2 / C3 within −6 to −2, −30 to −24 and −245 to −220 %.]*

## 4. Independent check

`check_EIV_tables.py` (written after the run; it uses nothing from `eiv_lib.py`), output `check_EIV_tables_output.txt`:

1. **All 2,529 table values** recomputed from the saved single calibrations: largest difference 1.3e-3 of the scatter of one calibration (the saved records are single precision); load error 9.5e-6 kN.
2. **Own re-run** of LS, LSF and IV at C2 with 300 other noise records, its own regressor, filter call and solver, and the reference motion itself as instrument: Izz −914.7, −27.1 and −0.4 %, all means within
   1.2 standard errors of the locked run.

The check was written by the same author as the study. It does not replace the protocol's audit; the status stays **Recorded** until then.
*[Update 2026-12-22: audited, see the top of this file. M4B-11: this check takes the plant values and joint equations from `hload_predict.py`, which the study also uses. The audit derived the equations again and
used its own code; it agrees.]*

## 5. What paper B may say (SPEC section 7)

- A regression on differentiated noisy speeds gives a wrong inertia with a small scatter; repeatability does not show the bias.
  *[Correction 2026-12-22, M4B-4: say this for speeds low-passed at 1.5 Hz (C2: −27 ± 8 %). With raw speeds the inertia is negative and the error is visible.]*
- A simulated instrument removes the bias, also one from a badly known machine. Using the encoder positions does the same. **The instrumental variable is not the only cure**, so it cannot be sold as necessary.
  *[Correction 2026-12-22, M4B-6 and M4B-16: this is known. Least squares with band-pass filtered positions is the usual method (Janot et al. 2014). Neither this nor the bias is a new result.]*
- After such a calibration, sensor noise at the assumed levels leaves below 1 kN in the load (IV, LSP; 97.5 % of the calibrations, these motions). The error budget is then set by other errors.
- Saddle friction values from such a calibration must not be reported as identified.

**Earlier statements.** The MS04P03 numbers (−210 % and −4.7 % for Izz, 100 trials) stay not quotable. The paper 1 draft (`paper1_tmech.tex`, line 217) names the instrumental variable as the way to
remove the bias; this run shows a second, simpler way (LSP). *[M4B-6: LSP is the usual method, not a new one.]* To be corrected in Phase 4 with the other M4 numbers of that draft.

## 6. Limits

Simulation, Machine A. The model structure is exactly right: no rope, gear or structural flexibility (gap G1). Bail load known during the calibration. White, normal, independent noise; no torque scale
error, no encoder offset, no clock offset between sensors: errors of that kind do not average out and are not covered. Assumed noise levels and encoder data (LSP depends on the 12-bit motor
encoders of MS04-IND1). Two slow motions (0.05 and 0.08 Hz), which excite Izz weakly. Only the direct effect of the parameter error on Fy is counted; noise of the load estimate itself is the subject of MS04-NOISE.
*[Added 2026-12-22, M4B-7: IV and IVX need the recorded reference motion, the control structure and the load. A shovel driven by an operator has no recorded reference. M4B-10: two statements were not tested, that the result
would not hold for a fast motion, and that repeating the instrument simulation moves IVX towards the oracle.]*

## 7. Files

| File | Content |
|---|---|
| `results/MS04_EIV.log`, `.json`, `_records.npz` | outputs of the locked run, unchanged |
| `check_EIV_tables.py`, `check_EIV_tables_output.txt` | independent check (section 4) |
| `plot_EIV.py`, `MS04_EIV_figure.png`, `.pdf`, `plot_EIV_output.txt` | figure, drawn from the `.json` only, and the plotted values |
