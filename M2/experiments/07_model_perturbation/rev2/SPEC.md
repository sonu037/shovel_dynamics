# MS02P07 rev2: what a wrong COG lever arm c does to a real identifier, and to the load

**FROZEN, 18 December 2026.** Approved by Suhail (12:22 UTC) as drafted in commit `1d42803`; only this
status line differs. Committed before the full run and not edited after it; results and any failed
prediction go in `RESULTS.md`. Run script:
`M2/scripts/run_MS02P07_rev2.m`.

**Protocol followed:** `RESEARCH_PROTOCOL/`, as far as it is readable. Two files are truncated in git
(one committed version each, `e296fec`): `CLAIMS_INTEGRITY_PROTOCOL.md` stops in section 9 and
`CODE_EXPLAINABILITY_PROTOCOL.md` stops in section 6. Their later sections could not be checked.

## Symbols

From `M2/experiments/00_design/M2_nomenclature.md` where the symbol exists there. A dot is a time
derivative.

| Symbol | Meaning | Unit | Status here |
|---|---|---|---|
| q3, q̇3, q̈3 | Saddle rotation angle from horizontal; its velocity and acceleration | rad, rad/s, rad/s² | prescribed motion |
| d4, ḋ4, d̈4 | Crowd extension of the handle from the 1.5 m datum; its velocity and acceleration | m, m/s, m/s² | prescribed motion |
| M_d | Combined dipper and handle mass | kg | identified |
| I_zz | Inertia about the COG | kg m² | identified (nominal in C) |
| f_v3 | Viscous friction, saddle | N m s/rad | identified (nominal in C) |
| f_v4 | Viscous friction, crowd | N s/m | identified (nominal in S) |
| c | Net lever constant of the COG, r = d4 + c; c0 is the nominal value | m | held at c0 + Δc; identified in the control only |
| Δc | Deliberate error in c | m | varied |
| r | Pivot-to-COG lever arm, d4 + c | m | derived |
| x_ref | Datum-to-bail offset along the handle (the load station) | m | fixed |
| s | Pivot-to-bail distance, d4 + x_ref | m | derived |
| g | Gravitational acceleration | m/s² | fixed |
| F_x, F_y | External force at the bail, world frame, horizontal and vertical | N (errors in kN) | injected; recovered |
| Q_q3, Q_d4 | Generalized force of F on q3 (a torque) and on d4 (a force) | N m, N | derived |
| Qq3_pred, Qd4_pred | Q_q3 and Q_d4 computed from the known injected F | N m, N | derived |
| tau3_meas, f4_meas | Simscape saddle torque and crowd force | N m, N | simulated measurement |
| tau3_model, f4_model | Torque and force from the M1 equations | N m, N | derived |
| y3, y4 | Left-hand sides of the fit: measured plus known load | N m, N | derived |
| θ | Identified parameter vector [M_d, I_zz, f_v3, f_v4] | mixed | result |
| θ_b | Control parameter vector, with M_d·c as its own entry | mixed | result |
| L_n | Weight on the crowd rows in J, which turns force into torque units | m | varied (design choice) |

Sign convention (`recover_load.m:43`): tau_measured − tau_model = −J'F, so Q = model − measured.

## Why

Audit 2026-12-03 (findings 5, 6, 12; next step 4): the 9 Nov P07
(`M3/m2_audit_archive/m2_p07_model_perturbation.m`) projected the wrong-model error onto the nominal
regressor (`Phi3 \ err3`) instead of identifying, so "+415,995 kg m² (+144.5 %)" has the wrong sign
and meaning (identifying with c 0.10 m wrong gives I_zz −122,381, f_v3 −3,394.2; job 137). One
trajectory (P02), saddle only, Fx = 0; single-parameter cases exact by construction.

Questions:

1. With c held wrong by Δc, what M_d, I_zz, f_v3, f_v4 does least squares return, per channel choice
   and calibration set?
2. With those values and the same wrong c, what F_y and F_x errors on held-out trajectories carrying
   both loads?
3. Control: with c identified too (as M_d·c), does the identifier return the truth?

## Input data (no new simulation)

Frozen MS02P04 rev2 run (job 118, spec `ad90608`, results `2f3882c`): ED model, motion-prescribed,
30 s, first 5 s trimmed (stored TrimStart).

**Calibration** (vertical load only, π/10):

| Name | File (`M2/experiments/04_frequency_sweep/rev2/`) | MD5 |
|---|---|---|
| CAL_W | `MS02P04_rev2_ED_W_w0p314.mat` | `8945b8501695c86243449a5e7437f8aa` |
| CAL_N | `MS02P04_rev2_ED_N_w0p314.mat` | `9f5c142b3775d0cf235116c9920216a9` |

**Validation** (held out; Fx and Fy both 100 kN sines at the bail, station 1.50 m):

| File | MD5 |
|---|---|
| `MS02P04_rev2_FXY_XY_N_w0p314.mat` | `cfb29bbafadfacb7b67b063f98b18dc1` |
| `MS02P04_rev2_FXY_XY_N_w0p500.mat` | `849f5526dfe33c996211d16e08b5290c` |
| `MS02P04_rev2_FXY_XY_N_w0p700.mat` | `fd472a5dd6c7da552d6c3aed333a9b20` |
| `MS02P04_rev2_FXY_XY_N_w1p000.mat` | `67bc602fc671ba1eaf032dd5120a2ff6` |
| `MS02P04_rev2_FXY_XY_N_w1p360.mat` | `b3ff3297f5751d338bda9bc0f553ab17` |
| `MS02P04_rev2_FXY_XY_W_w0p314.mat` | `e0f09e22d36eff000a86098ca3e5f645` |
| `MS02P04_rev2_FXY_XY_W_w0p500.mat` | `4c7050517e089f2dde308a783a3e438a` |
| `MS02P04_rev2_FXY_XY_W_w0p700.mat` | `6399d2d5916c5dd2a6238dfe76dfbb9f` |
| `MS02P04_rev2_FXY_XY_W_w1p000.mat` | `77b4471685f8d5f8f93476d223909e98` |
| `MS02P04_rev2_FXY_XY_W_w1p360.mat` | `f499ebe060095b6cb51967f1284fb298` |

**Parameters:** `M1/scripts/shovel_params.m` only (M_d 54,300; I_zz 287,900; c −1.32; f_v3 3800;
f_v4 1473; g 9.80665; x_ref 1.50).

## Quantities: independent, dependent, controlled

- **Independent (varied on purpose):** Δc; channel choice (S, C, J); L_n (J only); calibration set.
- **Dependent (the result):** identified θ; bias and RMS of the F_y and F_x errors, per validation
  file and pooled; c and the other parameters from the control.
- **Controlled (held fixed):** plant model and equations (ED, M1 friction, no Coulomb term); true
  parameters (`shovel_params.m`); calibration and validation files, so also the trajectories and
  loads; calibration window (10 to 30 s) and validation window (5 to 30 s); load station x_ref; least squares without
  regularisation; noise-free signals.
- **Varies, but not as a test variable:** the validation files differ in trajectory frequency and
  crowd range. Per-file values are saved so that this is not hidden by pooling.
- **Baseline:** Δc = 0 (P1).

## Method

**Known-load calibration:** y3 = tau3_meas + Qq3_pred, y4 = f4_meas + Qd4_pred. c fixed at c0 + Δc,
r = d4 + c; θ = [M_d, I_zz, f_v3, f_v4] by ordinary least squares over the calibration
window below.

**Calibration window:** t from 10 to 30 s inclusive, 2001 samples: one whole trajectory period at
π/10 rad/s, the same window as MS02P06 rev2. **Validation window:** the stored trimmed window,
t from 5 to 30 s. Changed before the freeze, with reason: see "Superseded draft values".

- Saddle columns: [r² q̈3 + 2 r ḋ4 q̇3 + g r cos q3, q̈3, q̇3, 0].
- Crowd columns: [d̈4 − r q̇3² + g sin q3, 0, 0, ḋ4].
- No Coulomb column (the ED plant has none).

**Channel choices:**

- **S:** saddle only (θ = [M_d, I_zz, f_v3], f_v4 nominal).
- **C:** crowd only (θ = [M_d, f_v4]).
- **J:** joint, crowd rows × L_n with L_n = 1, 3, 10 m (P05 Map 3 design values; a design choice, not
  a noise ratio; no "best" L_n).

**Cases:** Δc = 0, ±0.05 m (P08B rev2), ±0.10 m (9 Nov P07). Calibration sets: CAL_W, CAL_N,
CAL_W+CAL_N.

**Load recovery** on each validation file with the identified θ and the same wrong c:
Q_q3 = tau3_model − tau3_meas, Q_d4 = f4_model − f4_meas;
F_y = (Q_q3/s) cos q3 + Q_d4 sin q3, F_x = −(Q_q3/s) sin q3 + Q_d4 cos q3, s = d4 + x_ref
(`recover_load.m:211`). Report the bias and RMS of the F_y and F_x error per file and pooled.

**Control:** θ_b = [M_d, M_d·c, I_zz + M_d c², f_v3, f_v4] on CAL_W+CAL_N, both channels,
L_n = 1 m; c = (M_d·c)/M_d.

## Gates

- **G0:** clean repository, commit recorded.
- **G1:** the 12 input MD5s above.
- **G2:** tau3_model and f4_model recomputed equal the stored values to a relative error ≤ 1e-12 in
  every file.
- **G3:** stored Qq3_pred and Qd4_pred equal the formula from the stored Fx and Fy to ≤ 1e-6.
- **G4:** the calibration window is one whole period: in CAL_W and CAL_N it runs from 10 to 30 s and
  q3 at its two ends differs by ≤ 1e-6 rad.

## Predictions

Pre-run, independent Python prototype with the one-period calibration window, 18 Dec 2026,
`prototype_p07_rev2_window1.py` (MD5 `0bba72cd551fc58918e04d14dd30e798`). Its output has MD5
`4448ccf3ff714a3982e93ba578f46c88`; the output is held in the Claude project files and is not in this
repository, because the laptop that made this commit has no Python to reproduce it.

**Tolerance:** 0.1 % relative or the last printed digit, whichever is larger.

| | Prediction |
|---|---|
| P1 | Δc = 0: every channel choice and calibration set returns the true θ; F_y, F_x errors ≤ 1e-6 kN |
| P2 | S, CAL_W, Δc +0.10: M_d −1.374 %, I_zz −127,392, f_v3 3,783.7 |
| P3 | S, CAL_W+CAL_N: Δc +0.10 → I_zz 45,732, f_v3 3,798.3; Δc −0.10 → I_zz 535,253, f_v3 3,801.6 (CAL_N alone, I_zz at +0.10 / −0.10: 198,755 / 378,090) |
| P4 | S, CAL_W+CAL_N, validation pooled: Δc +0.10 → F_y bias −3.604 / RMS 4.109 kN, F_x −3.421 / 3.875; Δc +0.05 → F_y −1.813 / 2.067, F_x −1.721 / 1.950 |
| P5 | C, CAL_W+CAL_N: M_d within ±0.005 %, f_v4 1473.0; F_y bias +2.627 kN at Δc +0.10 and −2.624 at −0.10; F_x bias −2.300 and +2.302 |
| P6 | J, CAL_W+CAL_N, Δc +0.10 (bias/RMS, kN): L_n 1 → F_y −3.519/4.049, F_x −3.413/3.885; 3 → −2.932/3.665, −3.357/3.968; 10 → −0.340/3.178, −3.108/4.538. f_v3 4,085.3 at L_n 10 m |
| P7 | Control: c = −1.320000000 m; M_d, I_zz, f_v3, f_v4 equal truth to ≥ 6 significant figures |

### Physical reason for each prediction

**Status of these reasons.** They were written on 18 December 2026 *after* the prototype and the
smoke run had given the numbers, so they are explanations, not blind hypotheses. They were tested
with `diagnose_p07_reasons_window1.m` (output `diagnose_p07_reasons_window1_output.txt`), which splits each parameter
shift exactly into gravity, inertia, Coriolis and centripetal parts. The numbers in the table above
also come from the same data and equations as the run, so agreement shows that the calculation is
correct and repeatable. It is not a blind test of the physics.

| | Why it is expected |
|---|---|
| P1 | The fitted equations are the ones that made the data, there is no noise, and the columns are independent. The exact θ therefore leaves zero residual and is the unique least-squares solution |
| P2 | A wrong c adds the torque M_d·g·Δc·cos q3. M_d falls to cancel its mean. The part left over follows the crowd travel, and in these trajectories d4 moves in phase with q3, so it has the same shape as q̈3 and is charged to I_zz. The r² q̈3 term also changes by about 2 r Δc q̈3, which lowers I_zz directly. On the wide trajectory the two together exceed the true I_zz, so it goes negative. f_v3: see the note on the window |
| P3 | Same mechanism. The narrow trajectory has little crowd travel, so its leftover gravity part is small and nearly cancelled by the effect of the lower M_d on the r² q̈3 term. Mainly the direct inertia part remains, so I_zz is less wrong. CAL_W+CAL_N lies between the two. Reversing Δc reverses the shifts; they are not exactly equal and opposite because c enters the fitted columns nonlinearly |
| P4 | The saddle fit hides the wrong c by lowering M_d, so the saddle torque is nearly right, but the crowd force then uses a mass that is too low. The missing M_d·g·sin q3 is read as a load and gives most of the negative F_y and F_x bias. At half the Δc the error is close to half |
| P5 | In the crowd equation c appears only in −M_d·c·q̇3², which is small beside g sin q3 at these speeds, so M_d stays nearly true. The crowd force is then right, and the uncorrected saddle torque M_d·g·Δc·cos q3 is read as a load: F_y has the sign of Δc and F_x the opposite sign |
| P6 | As L_n grows, the crowd rows hold M_d near its true value, so M_d can no longer absorb the saddle gravity error. The bias moves from the S pattern towards the C pattern. F_y has opposite signs in those two patterns, so it passes through zero at a larger L_n (it is −0.340 kN at 10 m and +1.646 kN at 100 m in the diagnostic). The small F_y bias at 10 m is therefore a cancellation and **not** better accuracy: the F_y RMS stays at 3.178 kN and the F_x bias at −3.108 kN. The gravity error that remains goes into I_zz. f_v3: see the note on the window |
| P7 | With M_d·c as its own parameter the model is linear in θ_b and contains the true solution. All five columns are independent on CAL_W+CAL_N, so the noise-free fit returns it |

**Note on the window (f_v3 in P2, P3 and P6).** Over a whole period q̇3 is orthogonal to the gravity,
inertia and Coriolis errors, because they depend on position and acceleration while q̇3 is 90° out of
phase. A wrong c should then leave f_v3 unchanged. The small shifts that remain (−16.3 in P2, −1.7
and +1.6 in P3, +285.3 N m s/rad at L_n = 10 m in P6) come from the repeated end sample: the window
includes both t = 10 s and t = 30 s, which are the same point of the cycle. The diagnostic drops the
sample at 30 s and the shift becomes 0.0 in the cases it tests (S on CAL_W, S on CAL_W+CAL_N, J at
L_n = 10 m). The end sample is kept so that the window is identical to MS02P06 rev2.

### Superseded draft values (25 s window, 1.25 periods), 18 December 2026

The first draft (commits `367a50a` to `bc7723f`, never frozen, never run in full mode) calibrated on
the stored trimmed window, 5 to 30 s. Suhail chose one whole period on 18 December 2026, 12:04 UTC,
before the freeze. Reason: the diagnostic `diagnose_p07_reasons.m` showed that the 1.25-period window
leaks part of the wrong-c error into f_v3. P1 and P7 are the same for both windows. Source of the
values: `prototype_p07_rev2.py`, output `prototype_p07_rev2_output.txt`
(MD5 `e0cdd36379cefd8512c2a35842e90aed`). They are kept as a record and are **not** predictions:

| | Superseded draft value |
|---|---|
| P2 | S, CAL_W, Δc +0.10: M_d −1.374 %, I_zz −121,254, f_v3 2,162.1 |
| P3 | S, CAL_W+CAL_N: Δc +0.10 → I_zz 53,246, f_v3 4,178.3; Δc −0.10 → I_zz 527,443, f_v3 3,379.5 (CAL_N alone: 199,419 / 377,410) |
| P4 | S, CAL_W+CAL_N, validation pooled: Δc +0.10 → F_y bias −3.600 / RMS 4.069 kN, F_x −3.413 / 3.829; Δc +0.05 → F_y −1.811 / 2.047, F_x −1.717 / 1.926 |
| P5 | C, CAL_W+CAL_N, Δc ±0.10: M_d within ±0.005 %, F_y bias ±2.62 kN (+2.625 at +0.10), F_x ∓2.30 kN |
| P6 | J, CAL_W+CAL_N, Δc +0.10: L_n 1 → F_y −3.495/4.189, F_x −3.397/4.051; 3 → −2.775/3.417, −3.284/3.867; 10 → +0.218/1.081, −2.814/3.160. f_v3 non-physical as L_n grows (68,025 at 10 m) |

The note that explained them, as written in the first draft:

> **Note on the window (f_v3 in P2, P3 and P6).** The calibration period is 20 s (π/10 rad/s) and the
> trimmed window is 25 s, which is 1.25 periods. Over whole periods q̇3 is orthogonal to the gravity,
> inertia and Coriolis errors, because they depend on position and acceleration while q̇3 is 90° out of
> phase. Over 1.25 periods it is not, and part of the error leaks into f_v3. The diagnostic repeats the
> fit on 5–25 s (one period) and the f_v3 shift disappears in S and in J at L_n = 10 m. So the wrong
> f_v3 values are a joint effect of the wrong c **and** the window, and must not be reported as an
> effect of c alone. The window is kept as stored; no case or prediction is changed.

## Scope and limits

Replaces the 9 Nov fingerprint with a real identifier, several trajectories, both channels, F_x ≠ 0.
Still model-matched (the same equations make and fit the data); P7 holds for noise-free
motion-prescribed data only (noise is M4). Local to these trajectories (45° ± 15°, wide and narrow,
0.314–1.36 rad/s), Machine A, one station. Magnitudes are trajectory-specific. The 9 Nov files and
claims rows are kept with their dated corrections.
