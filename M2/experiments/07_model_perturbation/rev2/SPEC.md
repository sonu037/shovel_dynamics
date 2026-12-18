# MS02P07 rev2: what a wrong COG lever arm c does to a real identifier, and to the load

**DRAFT, 18 December 2026. Not frozen.** After approval it is committed before any run and not
edited after the run; results and any failed prediction go in `RESULTS.md`. Run script:
`M2/scripts/run_MS02P07_rev2.m`.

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

## Method

**Known-load calibration:** y3 = tau3_meas + Qq3_pred, y4 = f4_meas + Qd4_pred. c fixed at c0 + Δc,
r = d4 + c; θ = [M_d, I_zz, f_v3, f_v4] by ordinary least squares over the trimmed window.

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

## Predictions

Pre-run, independent Python prototype, 18 Dec 2026, `prototype_p07_rev2.py`; output
`prototype_p07_rev2_output.txt`.

> **Draft note on provenance, to settle before freeze.** The numbers below came from a prototype run
> in a cloud session, not on this laptop. That script and its output are not in this repository. The
> `prototype_p07_rev2.py` and `prototype_p07lib.py` here were written again on the laptop from this
> spec and have **not been run** (no Python installed), so there is no
> `prototype_p07_rev2_output.txt` yet.

**Tolerance:** 0.1 % relative or the last printed digit, whichever is larger.

| | Prediction |
|---|---|
| P1 | Δc = 0: every channel choice and calibration set returns the true θ; F_y, F_x errors ≤ 1e-6 kN |
| P2 | S, CAL_W, Δc +0.10: M_d −1.374 %, I_zz −121,254, f_v3 2,162.1 |
| P3 | S, CAL_W+CAL_N: Δc +0.10 → I_zz 53,246, f_v3 4,178.3; Δc −0.10 → I_zz 527,443, f_v3 3,379.5 (CAL_N alone: 199,419 / 377,410) |
| P4 | S, CAL_W+CAL_N, validation pooled: Δc +0.10 → F_y bias −3.600 / RMS 4.069 kN, F_x −3.413 / 3.829; Δc +0.05 → F_y −1.811 / 2.047, F_x −1.717 / 1.926 |
| P5 | C, CAL_W+CAL_N, Δc ±0.10: M_d within ±0.005 %, F_y bias ±2.62 kN (+2.625 at +0.10), F_x ∓2.30 kN |
| P6 | J, CAL_W+CAL_N, Δc +0.10: L_n 1 → F_y −3.495/4.189, F_x −3.397/4.051; 3 → −2.775/3.417, −3.284/3.867; 10 → +0.218/1.081, −2.814/3.160. f_v3 non-physical as L_n grows (68,025 at 10 m) |
| P7 | Control: c = −1.320000000 m; M_d, I_zz, f_v3, f_v4 equal truth to ≥ 6 significant figures |

## Scope and limits

Replaces the 9 Nov fingerprint with a real identifier, several trajectories, both channels, F_x ≠ 0.
Still model-matched (the same equations make and fit the data); P7 holds for noise-free
motion-prescribed data only (noise is M4). Local to these trajectories (45° ± 15°, wide and narrow,
0.314–1.36 rad/s), Machine A, one station. Magnitudes are trajectory-specific. The 9 Nov files and
claims rows are kept with their dated corrections.
