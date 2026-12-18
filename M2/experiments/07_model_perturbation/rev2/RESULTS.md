# MS02P07 rev2: results

- **Run:** 18 December 2026, 17:53:17 (local time), MATLAB R2026b Update 3 (26.2.0.3476561), on the
  user's laptop.
- **Commits:** spec frozen in `132aeaa` after Suhail's approval (12:22 UTC); outputs committed in
  `92c39b1`. G0: the repository was clean at `132aeaa`. Run script `M2/scripts/run_MS02P07_rev2.m`,
  MD5 `f66eaf2e6f601107b4a0b9b2098ea24c`.
- **Outputs:** `MS02P07_rev2_results.mat` (MD5 `b7d865872ced89bce49331636f0b2883`) and
  `MS02P07_rev2_log.txt` (MD5 `ade12ec07d1f81a38767f5d4764d812e`). One full run; no rerun.
- **Smoke check:** 17:39:03 the same day, at `1d42803`, outputs to tempdir only. All log lines apart
  from the header, G0 and save-path lines are identical to this run.

## Verdict

G0 to G4 all **PASS**. P1 to P7 all **PASS**. No prediction failed.

This is a **provenance run, not a blind test**. The predictions came from a separate Python prototype,
but it used the same data and the same equations. Agreement shows that the calculation is correct and
repeatable; it does not test the physics.

## What the numbers say

1. **A wrong c damages I_zz most.** With c wrong by +0.10 m the saddle-only fit returns I_zz of
   −127,392 (wide), 198,755 (narrow) or 45,732 kg m² (both), against a true 287,900. A negative
   inertia is not physical. M_d moves by only −1.17 to −1.37 %, so M_d alone does not show the problem.
2. **The sign follows Δc and the size follows the trajectory.** I_zz falls for +Δc and rises for −Δc in
   every fit that identifies it. For S at +0.10 m the shift is −415,292 kg m² on the wide trajectory and
   −89,145 on the narrow one. No single "leakage percentage" describes c.
3. **The channel choice decides the load error.** At +0.10 m, pooled over the 10 held-out files, the F_y
   bias is −3.604 kN for S and +2.627 kN for C; the F_x bias is −3.421 and −2.300 kN. The applied
   loads are 100 kN sines.
4. **A small F_y bias is not better accuracy.** J at L_n = 10 m has an F_y bias of only −0.340 kN, but
   its F_y RMS is 3.178 kN and its F_x RMS, 4.538 kN, is the largest of the five choices.
5. **c can be identified on these data.** With M_d·c as its own parameter the control returns
   c = −1.320000000 m and the true M_d, I_zz, f_v3 and f_v4. This holds for noise-free data only.

## Gates

- **G0:** repository clean at `132aeaa`.
- **G1:** all 12 input MD5s as in the spec.
- **G2:** tau3_model and f4_model equal the stored values within 1e-12 relative in all 12 files.
- **G3:** stored load mapping equals the formula within 1e-6 in all 12 files.
- **G4:** calibration window [10, 30] s, 2001 samples; q3 at its two ends differs by 0 rad (CAL_W) and
  1.11e-16 rad (CAL_N).

## Predictions

| | Result | Note |
|---|---|---|
| P1 | PASS | 15 cases at Δc = 0: largest relative parameter error 1.08e-12, largest load error 1.68e-12 kN |
| P2 | PASS | M_d −1.374432 %, I_zz −127,392.0, f_v3 3,783.7 |
| P3 | PASS | I_zz 45,731.7 and 535,253.3; f_v3 3,798.3 and 3,801.6; CAL_N 198,755.4 and 378,089.9 |
| P4 | PASS | Table below, rows S |
| P5 | PASS | M_d +0.004865 / −0.004864 %; f_v4 1473.0; biases in the table below, rows C |
| P6 | PASS | Table below, rows J; f_v3 4,085.3 at L_n = 10 m |
| P7 | PASS | Relative errors: c 8.9e-16, M_d 1.1e-16, I_zz 3.8e-14, f_v3 4.4e-14, f_v4 8.4e-14 |

The 38 values compared for P2 to P6 agree with the predictions to the last digit printed in the spec.

## Identified I_zz [kg m²] (true value 287,900)

C does not identify I_zz, so it has no row.

| Set | Choice | Δc −0.10 | −0.05 | +0.05 | +0.10 |
|---|---|---|---|---|---|
| CAL_W | S | 713,829.8 | 499,507.2 | 78,951.9 | −127,392.0 |
| CAL_W | J, L_n 1 m | 714,479.7 | 499,857.2 | 78,554.9 | −128,229.7 |
| CAL_W | J, L_n 3 m | 718,873.0 | 502,228.5 | 75,854.4 | −133,941.1 |
| CAL_W | J, L_n 10 m | 735,656.4 | 511,370.6 | 65,253.3 | −156,561.4 |
| CAL_N | S | 378,089.9 | 332,861.9 | 243,199.3 | 198,755.4 |
| CAL_N | J, L_n 1 m | 383,654.9 | 335,615.6 | 240,502.0 | 193,415.7 |
| CAL_N | J, L_n 3 m | 422,932.3 | 355,078.1 | 221,385.3 | 155,521.3 |
| CAL_N | J, L_n 10 m | 605,521.7 | 446,189.0 | 130,651.4 | −25,560.4 |
| CAL_W+CAL_N | S | 535,253.3 | 410,916.2 | 166,179.9 | 45,731.7 |
| CAL_W+CAL_N | J, L_n 1 m | 538,889.8 | 412,724.9 | 164,390.4 | 42,171.9 |
| CAL_W+CAL_N | J, L_n 3 m | 564,117.9 | 425,294.2 | 151,913.1 | 17,311.9 |
| CAL_W+CAL_N | J, L_n 10 m | 672,153.5 | 479,543.8 | 97,224.1 | −92,482.1 |

## Load error on the held-out files [kN], bias / RMS

Calibrated on CAL_W+CAL_N, pooled over 10 files. Error is recovered minus applied.

| Δc | Choice | F_y | F_x |
|---|---|---|---|
| +0.05 | S | −1.8128 / 2.0670 | −1.7213 / 1.9496 |
| +0.05 | C | +1.3130 / 1.6566 | −1.1503 / 1.3104 |
| +0.10 | S | −3.6035 / 4.1086 | −3.4211 / 3.8748 |
| +0.10 | C | +2.6265 / 3.3156 | −2.3004 / 2.6220 |
| +0.10 | J, L_n 1 m | −3.5194 / 4.0486 | −3.4131 / 3.8850 |
| +0.10 | J, L_n 3 m | −2.9324 / 3.6655 | −3.3568 / 3.9679 |
| +0.10 | J, L_n 10 m | −0.3400 / 3.1776 | −3.1080 / 4.5384 |
| −0.10 | S | +3.6938 / 4.2124 | +3.5085 / 3.9742 |
| −0.10 | C | −2.6241 / 3.3061 | +2.3016 / 2.6173 |

**Pooling hides a frequency effect.** For S, C and J at L_n = 10 m, the file with the fastest trajectory
(1.36 rad/s) has the largest F_y and F_x RMS on both strokes. For J at L_n = 10 m on the wide stroke,
the F_y RMS is 0.484 kN at 0.5 rad/s and 7.044 kN at 1.36 rad/s. Per-file values for these three choices are
in `MS02P07_rev2_figures_log.txt`; all cases are in the `.mat`.

## Physical reasons

They are in `SPEC.md`, "Physical reason for each prediction". They were written after the numbers were
known, so they are explanations and not blind hypotheses. The small f_v3 shifts that remain come from
the repeated end sample of the window (same section, "Note on the window").

## What must not be quoted

- **The 25 s draft values** in `SPEC.md`, "Superseded draft values": for example f_v3 = 68,025 or the
  F_y RMS of 1.081 kN at L_n = 10 m. Their window was 1.25 periods.
- **The 9 November values** (+415,995 kg m², +144.5 %, and f_v3 +7,294, +191.9 %) as identified
  parameters. They are a projection of the model error and have the opposite sign
  (`M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md`, finding 5). The shift of −415,292 above has a
  similar size, but it comes from a different trajectory and method; it does not confirm them.

## Figures

Made after the run by `M2/scripts/plot_MS02P07_rev2.m`, which loads only the saved `.mat` and
recomputes nothing. Each is a `.png` and a `.pdf`.

- `MS02P07_rev2_F1_Izz_vs_dc`: identified I_zz against Δc, three calibration sets.
- `MS02P07_rev2_F2_bias_vs_dc`: pooled F_y and F_x bias against Δc, per channel choice.
- `MS02P07_rev2_F3_error_vs_Ln`: pooled F_y and F_x bias and RMS against L_n at Δc = +0.10 m.

## Limits

As stated in `SPEC.md`:

- model-matched: the same equations make and fit the data;
- noise-free and motion-prescribed, so P7 says nothing about identifying c with real sensors (M4);
- local to these trajectories (45° ± 15°, wide and narrow, 0.314 to 1.36 rad/s), Machine A, one station;
- L_n is a design choice, not a noise ratio, and no L_n is called best.
