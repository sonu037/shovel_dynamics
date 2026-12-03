# MS02P03 and MS02P04 figures: provenance

- **Script:** `M2/scripts/plot_MS02P03_P04.m`. It reads committed `.mat` files only and runs no
  simulation.
- **Drawn by:** runner job 130, 3 December 2026, 11:59, MATLAB R2025b Update 5. The data were at
  commit `4fc28a8`; the script is committed with these figures. Jobs 122–129 drew earlier versions
  of the same figures; only labels and layout changed between them, not data. Jobs 129–130 moved
  legends, limit labels and titles off the data and tick labels (overlap check, 3 December).
- **Every plotted key value** is printed in `plot_MS02P03_P04_log.txt` (this folder). Each value
  was checked against the run log or `RESULTS.md` named below.
- **Formats:** PNG (300 dpi) and vector PDF.

**Why these replace the old deck figures.** The five P03/P04 figures in the old CMPDI decks were
drawn with matplotlib by scripts that were never committed (audit
`M2/audit/MS02P03_P04_audit_2026-12-03/AUDIT.md`, section 3). The old images are kept in that
audit folder. These figures fix the wording problems the audit found and add the horizontal-force
results.

## Data files

| Short name | File | Made by |
|---|---|---|
| P03 archives | `M2/experiments/03_amplitude_sweep/M2_03_{10,50,100,200,500,1000}kN.mat` | 2 Sep 2026, original model |
| P03 rev2 summary | `M2/experiments/03_amplitude_sweep/rev2/MS02P03_rev2_summary.mat` (`S`) | job 121, commit 34eacb2 |
| P04 rev2 summary | `M2/experiments/04_frequency_sweep/rev2/MS02P04_rev2_summary.mat` (`S`) | job 118, commit ad90608 |
| P04 rev2 case files | `M2/experiments/04_frequency_sweep/rev2/MS02P04_rev2_ORIG_{W,N}_w*.mat` (`R`) | job 118 |

## Figures

| Figure | Panels and axes | Exact field plotted | Check | Replaces / fixes |
|---|---|---|---|---|
| **F1** `F1_P03_error_vs_amplitude` | **(a)** max \|error\| on q3 [N m] against amplitude per component [kN], log-log. Four lines: original model vertical, exact damping vertical, horizontal Fx, Fx = Fy.<br>**(b)** relative error (max \|error\| / peak reference), with a dotted 1/F line through the 10 kN original point. | (a) `S.ORIG/ED/FXY_X/FXY_XY.maxErr_q3` (P03 rev2 summary).<br>(b) `S.*.relErr_q3`. x: `S.amplitude_N`/1e3. | Equal to the `RESULTS.md` table and the job 121 P3/P4 lines (for example ORIG 1.999448e-06 at 10 kN; FXY_XY 7.916e-09 at 1000 kN). The original model reproduces the 2 Sep archives (P1), so its line is also the 2 Sep data. | Old `P03_from_receipts.png`. The original-model level is labelled as the **damping rounding**, not "numerical floor". Adds the exact-damping and horizontal lines. |
| **F2** `F2_P03_collapse` | **(a)** −e_τ3/F0 [N m per N] against t, six amplitudes; all six overlap.<br>**(b)** \|normalised curve − 100 kN curve\| against t, log scale, five amplitudes; dotted line: Δb·q̇3·\|1/10 kN − 1/100 kN\|. | `R.sig.e_tau3(R.trimIdx)` / amplitude, from each 2 Sep archive; q̇3 = `R.sig.q3d` of the 100 kN archive; Δb = 66.322512 − 3800π/180. | Max difference: 1.8e-10 (10 kN), 2.0e-11 (50), 1.0e-11 (200), 1.6e-11 (500), 1.8e-11 (1000). Predicted at 10 kN: 1.799e-10, on top of the measured curve. | Old `M2g_P03_collapse.png`, which said "deviation ≤ 1e-11". The real largest value is 1.8e-10, and it is the damping rounding scaled by 1/F, as the dotted line shows. |
| **F3** `F3_P04_vertical_separability` | 1 − r(s_load, s_full) against ω_traj, log scale. (a) wide stroke, (b) narrow stroke. Two lines each: whole periods, and the 25 s window of 4 Sep. | `S.ORIG_W/N.periods(:).one_minus_r_full` and `.legacy(:).one_minus_r_full` (P04 rev2 summary). | Equal to the job 118 log and P04 `RESULTS.md`: wide 0.2100 → 7.746e-04 (whole) and 0.1778 → 7.685e-04 (25 s); narrow 7.837e-06, 4.505e-07, 9.871e-06, 4.462e-05, 8.938e-05. The 25 s values equal the stored 4 Sep `D04`/`D04n` (P2). | Old `P04_from_receipts.png` (a, b). Shows the window effect, and that the narrow trend is **not monotonic** (the dip at 0.5 rad/s). The narrow end value is 8.46e-05 (25 s) or 8.94e-05 (whole periods), not 8.53e-05. |
| **F4** `F4_P04_horizontal_vs_vertical` | 1 − \|r\| of the load column with the dipper-mass column, saddle channel, whole periods, against ω_traj. Lines: horizontal Fx, Fx = Fy, vertical Fy. (a) wide, (b) narrow. | `S.ORIG_W/N.periods(:).one_minus_abs_rx_full`, `.one_minus_abs_rxy_full`, `.one_minus_r_full`. | Equal to job 118 P10: smallest horizontal/vertical ratio 3.0 (wide), 81.1 (narrow). | New: the horizontal-force result. |
| **F5** `F5_P04_crowd_trajectories` | d4 [m] against t for the five ω_traj values. (a) wide, (b) narrow. Dashed: trim at 5 s. Dotted, per colour: start of the whole periods used. | `R.t`, `R.sig.d4`, `R.sens_periods.tStart` from each P04 rev2 ORIG case file. | Window start 10.00, 17.44, 12.05, 11.16 and 6.91 s, for 1, 1, 2, 3 and 5 periods (log). d4 ranges 6.75–10.75 m (wide) and 9.50–10.04 m (narrow). | Old `M2g_P04_trajectories.png`. Now shows which part of each run the whole-period statistics use. |
| **F6** `F6_P04_admissibility` | (a) max crowd speed against ω_traj, with the WK-55 limit of 0.76 m/s (Bi 2020) and the WK-20 limit of 0.54 m/s (OEM). (b) max crowd acceleration, with the 0.5 m/s² line (Bi 2020). | `S.ORIG_W/N.legacy(:).d4dot_max` and `.d4ddot_max` (t ≥ 5 s, as on 4 Sep). Limits: claims rows 75 and 127. | Wide speed 0.628, 0.999, 1.40, 2.00, 2.71 m/s; narrow 0.085–0.366 m/s. Wide acceleration exceeds 0.5 from 0.7 rad/s (0.98); narrow reaches 0.497. | Old `M2g_P04_admissibility.png`, which said the wide family exceeds the limits only "at ω ≥ 0.5". It exceeds the WK-20 limit at **every** ω (0.628 > 0.54 at π/10). |
| **F7** `F7_P04_error_vs_omega` | max \|error\| on q3 [N m] at 100 kN against ω_traj, log scale. Lines: original vertical, exact damping vertical, horizontal Fx, Fx = Fy. (a) wide, (b) narrow. | `S.ORIG_W/N.maxErr_q3`, `S.ED_*.maxErr_q3`, `S.FXY_X_*.maxErr_q3`, `S.FXY_XY_*.maxErr_q3`. | Original 2.0e-06 → 8.6e-06 (growth 4.31×); the others 1.6–2.8e-09, flat. Equal to job 118 P7–P9. | New. Shows that the error growth with ω in the 4 Sep runs is the damping rounding (∝ q̇3 ∝ ω), absent with exact damping and with the horizontal load. |
| **F8** `F8_P03_crowd_and_two_channel` | **(a)** 1 − \|r\| with the mass column, saddle and crowd channels, for vertical, horizontal and Fx = Fy, log scale (P03 trajectory, last whole period).<br>**(b)** quasi-static two-channel \|det\| for a vertical load over q3 −60…70°, d4 4…11 m.<br>**(c)** the same for a horizontal load, same colour scale.<br>**(d)** both at d4 = 7.3 m against q3; shaded: E1 lifting range −21 to −3°. | (a) `S.sep_periods.sad_V/H/XY`, `.crd_V/H/XY` (P03 rev2 summary).<br>(b–d) `S.grid.det_V`, `S.grid.det_H`, `S.grid.q3_deg`, `S.grid.d4`. | (a) equal to job 121 P6/P7: saddle 0.21002 / 0.627486 / 0.555624; crowd 2.92629e-05 / 7.6392e-03 / 0.941889. (b–d) \|det_V\| on q3 = 0 is 0; min \|det_H\| 26.2818 (P9). At d4 = 7.3 m: vertical 0 at q3 = 0 and 9.25 at −21°; horizontal 58.6 at 0° and 62.2 at −21°. | New: the MS02P05 q3 = 0 blind spot applies to a vertical load only. |

## Notes for the defence

- All numbers are noise-free and motion-prescribed. F8 (b–d) uses static terms only, as MS02P05
  Part 1 did. Correlation and determinant are not identification with noise (that is P06).
- In F1, F7 and F8 the horizontal cases use the Fxy model copy (exact damping). The original model
  cannot apply Fx.
- F6 uses the 4 September 25 s window (t ≥ 5 s) for maxima, so its values match the old figure.
  The whole-period maxima are stored in `S.ORIG_*.periods(:).d4dot_max` but are not plotted.
