# Audit of MS02P03 (amplitude sweep) and MS02P04 (frequency sweep)

Date: 3 December 2026. Branch `claude/dynamic-modelling-milestones-772013`.
Method: the M1 method. Every file connected to the two experiments is listed and read (documents,
code, model, results, other AI tools' work, old decks). Every number is recomputed from the raw
saved signals by our own read-only scripts. Nothing in `M2/experiments/`, `claims.md` or
`M2_README.md` is changed by this audit. No simulation was run.

## Why P03 and P04 are audited together

- **Same model.** Both use `M2/model/M2_LoadInjection.slx`, the original motion-prescribed model.
- **Same script.** Both use `M2/scripts/recover_load.m` and its result format.
- **Same load.** Both apply the same 100 kN-class vertical force at the bail (Fx = 0).
- **Same reference case.** Both share one baseline: P03 at 100 kN, P04 wide at π/10 and the P02
  archive are the same run, bit for bit (section 4, D).
- **Same correction applies.** Both inherit the MS02P01 rev2 finding (saddle damping typed as
  66.322512 instead of 3800π/180), and it explains the error pattern in both.

P05 already has a rev2 run (18 Nov). P06, P07 and P08 share the 19 Nov audit findings F1–F4, so
they form the next group.

---

## 1. Every file connected to P03 and P04

### 1a. Results (data)

| File | What it holds | Written by | When / commit at run time |
|---|---|---|---|
| `03_amplitude_sweep/M2_03_{10,50,100,200,500,1000}kN.mat` | One `R` struct per amplitude: options, M1 parameters, signals (`q3 … e_tau3, e_f4, Fx, Fy, Qq3_pred, ref3 …`), metrics `R.q3`, `R.d4`, provenance | `recover_load.m`, one call per amplitude ('Amplitude', OutDir) | 2 Sep 2026 15:59:02–07; `074fac6` **DIRTY** |
| `04_frequency_sweep/M2_04_pilot_baseline.mat` | Same format; trajectory at π/10 after `omega_traj` was introduced | `recover_load.m` | 4 Sep 21:27:18; `cba3bcb` **DIRTY** |
| `04_frequency_sweep/M2_04_w{0.314…1.360}.mat` (5) | Wide family d4 = 8.75 ± 2 m | `recover_load.m`; `omega_traj` set by hand in the model workspace | 4 Sep 21:29:17–20; `cba3bcb` **DIRTY** |
| `04_frequency_sweep/M2_04n_w{0.314…1.360}.mat` (5) | Narrow family d4 = 9.77 ± 0.27 m | `recover_load.m`; `omega_traj` **and** the crowd Sine Wave1 amplitude and bias edited by hand | 4 Sep 21:40:24–27; `cba3bcb` **DIRTY** |
| `04_frequency_sweep/M2_04_sweep_wide.mat` (`D04`) | Summary of 5 frequencies: `omega, d4dot_max, d4ddot_ss, R_dyn, r_L_grav, r_L_inert, r_L_cor, r_L_full, slope, oneMinusR2` | **Code not in the repository** (not in any commit on any branch) | 4 Sep 21:40:13 |
| `04_frequency_sweep/M2_04_sweep_narrow.mat` (`D04n`) | Same for narrow | **Code not in the repository** | 4 Sep 21:54:43 |

Notes on these files:
- None of the per-case P04 files records `omega_traj`, `A_d4` or `B_d4`. `R.opt.Frequency` is
  ω_F (2π/9), not the trajectory frequency. Section 4, B recovers them from the signals.
- "DIRTY" here means the working tree had uncommitted changes, so the exact code and model are not
  in git. For P03 these were the `recover_load` fix (assign to the model workspace and read back),
  committed afterwards in `93ca6e3`. For P04 it was the model change (`omega_traj`), committed in
  `e296fec`. Mitigation: the 19 Nov audit re-simulated P03 at 10 kN and at 1000 kN with the
  committed model and script and got bit-identical archives.

### 1b. Code and model

| File | Role in P03/P04 | Key lines | Read |
|---|---|---|---|
| `M2/scripts/recover_load.m` | Runs one case:<br>• writes F0_y, F0_x, ω_F, A_d4, B_d4 into the model workspace and reads them back (the 2 Sep fix);<br>• simulates at RelTol 1e-10 / AbsTol 1e-12 for 30 s;<br>• forms τ_model from the frozen M1 equations;<br>• residual = τ_meas − τ_model;<br>• J'F at s = d4 + 1.5;<br>• trim t ≥ 5 s;<br>• metrics: slope and intercept by `polyfit`, 1−R² = ssRes/ssTot, max error, NRMSE, peak errors, implied lag;<br>• provenance (git hash, `--porcelain` dirty flag). | 100–129 (workspace write and read-back); 161–171 (M1 model); 184–190 (J'F); 448–475 (metrics) | yes, all 563 lines |
| `M2/scripts/sensitivity_diagnostic.m` | Defines the P04 sensitivity columns:<br>s_load = (d4+1.5) cos q3<br>s_grav = g r cos q3<br>s_in = r² q̈3<br>s_co = 2 r ḋ4 q̇3<br>r = d4 + c, c = −1.32 m<br>It also defines mean-removed Pearson r and RMS ratios. This file itself runs only the P02 wide and P06 Bi-band cases. | 40–72 | yes |
| (missing) P04 driver and summary builder | Built `D04` and `D04n`. Our recompute with the formulas of `sensitivity_diagnostic.m` on the trimmed window reproduces every stored array exactly (section 4, C), so the formulas are known; the file is not. | — | not in repo |
| (missing) P03 driver | Six calls to `recover_load('Amplitude',…)`. Each archive stores its own options, so nothing is lost. | — | not in repo |
| `M2/model/M2_LoadInjection.slx` | Motion-prescribed 2-DOF Simscape model:<br>• Sine Wave (q3) and Sine Wave1 (d4) feed the joints through Simulink-PS converters, 2nd order, τ = 0.05 s;<br>• Sine Wave2 supplies the force Fy at the bail.<br>History: `omega_traj` added for P04 (`e296fec`); A_d4/B_d4 parameterised later (`2422da4`, 7 Sep), so the P04 narrow stroke was a hand edit. | — | via logs, nomenclature and our signal check |
| `M1/scripts/shovel_params.m` | Frozen M1 parameters. Checked by `recover_load` (M_d 54 300 kg, I_zz 287 900 kg m², c −1.32 m, f_v3 3800 N m s/rad, f_v4 1473 N s/m, g 9.80665 m/s²). | — | via `R.params` in every archive |
| `M2/scripts/plot_m2.m` | Draws the four `M2/figures/M2_fig*` figures. **None is a P03 or P04 figure** (section 3). | — | yes |

### 1c. Documents and records

| Document | P03/P04 content | Status after this audit |
|---|---|---|
| `M2_Experiment_Design_Specification.md` 74–122 | P03 spec: question, hypothesis, setup, F0_y = 10–1000 kN only, acceptance (a)–(d). Frozen in `074fac6` **before** the run. | Correct process. The hypothesis wording "Module-01 numerical floor" is superseded by P01 rev2. |
| same file, 124–170 | P04 spec. Written **after** the run (2026-09-05) and marked retroactive. | Honest as marked. |
| `research_log.md` 909–1013 (2 Sep) | P03 run, the defect where `setVariable` was shadowed by the model workspace (six identical "10–1000 kN" runs), the fix, the results table, the acceptance criteria. | Numbers reproduce. Its "floating-point rounding" reading is superseded (section 2). |
| `research_log.md` 1014–1187 (4 Sep) | P04 run: model change, ω_traj vs ω_F, two tables, the refuted prediction, the in/co ratio, the conclusion, a process defect (no frozen spec). | Numbers reproduce, except 8.53e-05 (should be 8.46e-05). |
| `research_log.md` 1207–1295 (7 Sep) | Crowd parameterisation read-back and control. Motion-filter law A_real = A/(1+(ωτ)²). **Open item:** the R_dyn scaling 18.30x falls short of the filter-corrected 18.68x, "unexplained". | **Explained by this audit** (section 2, P04-3). |
| `research_log.md` 2673–2716 (2 Dec) | P01 rev2: the 2.0e-06 N m floor is the damping rounding. It already says this corrects the P03 wording. | Confirmed here directly on the P03 data. |
| `claims.md` rows 90, 91 | P03 linearity; absolute error "consistent with finite-precision round-off". | Row 91's reading needs correcting (P03-1). |
| `claims.md` row 92 | P01 rev2, which states the P03 correction. | Correct. |
| `claims.md` row 96 | Trim window: 0 s vs 5 s makes no difference to the recovery metrics. | Correct for recovery. It does **not** hold for P04 correlations (P04-3). |
| `claims.md` rows 97, 98 | P04 in/co ratio 18.1–19.0; wide 231x, narrow ~10x, 8.53e-05. | Needs correction (P04-1, P04-2, P04-4). |
| `claims.md` rows 75, 76, 120, 127, 130 | Bi 2020 crowd limits 0.76 m/s and 0.5 m/s² (verified from the PDF); 9.50–10.04 m is ρ₀, not a crowd band; WK-20 crowd speed 0.54 m/s (OEM spec). | Sources for the narrow width and for the admissibility figure. |
| `M2_nomenclature.md` 95–200 | Defines s_load, s_grav, s_in, s_co, s_dyn, s_full, ω_traj, ω_F, R_dyn, A_d4/B_d4, realised vs commanded amplitude. | Consistent with the code. |
| `M2_design_evolution.md` V11, V19 | A frequency sweep is local only; staged order. | Correct. |
| `M2_README.md` lines 9, 10, 65–73 | P03/P04 status and summary. P03 already annotated on 2 Dec. | P04 line needs the corrections. |
| 19 Nov audit (other AI tool), branch `claude/m2-audit-findings-305062`, `6fac79a`: `audit/M2/M2_AUDIT_FINDINGS.md`, `m2_audit_recompute.m`, `m2_audit_rerun.m` + logs | **F5:** the dirty flag counts untracked files; P03 at 10 kN and 1000 kN re-simulated bit-identically. **F7:** P04 narrow 1−r at 1.36 is 8.464e-05, and the trend is non-monotonic. | Both confirmed here. Not merged into this branch (decided 2 Dec: bring in per experiment). |
| Old CMPDI decks in `meetings/` (v3 Sept, v4 and v5 Nov, and the Nov copies) | Slides on P03 and P04 with five matplotlib figures. | Section 3. |

---

## 2. Findings

Each finding states the record, what was measured, and the evidence.

**P03-1. The constant ~2.0e-06 N m error and the constant intercept are the damping rounding,
not round-off.**
- The record says (claims row 91, log 961–978, spec hypothesis): absolute error "at the Module-01
  numerical floor … finite-precision round-off"; intercept −2.464e-07 N m "a fixed arithmetic
  artefact of the trim window and the regression".
- Measured (job 111, A): at all six amplitudes the q3 error correlates with Δb·q̇3 at
  0.99999966–0.99999992, where Δb = 66.322512 − 3800π/180 = 4.24e-07 N m/(deg/s).
- After subtracting Δb·q̇3, what is left is 2.2e-09 N m at 10 kN and rises to 5.0e-09 N m at
  1000 kN. That remainder is the true round-off; it is the same size as the exact-damping floor of
  P01 rev2 (1.86e-09) and P02 rev2 (1.98e-09).
- The intercept equals the mean of Δb·q̇3 over the 25 s window: −2.4664e-07 against −2.4637e-07
  N m.
- Meaning: the 0.1 % drift across 10–1000 kN is round-off that grows with the operands, sitting on
  a load-independent model error.
- Conclusion unchanged: linearity holds, slope −1.000000 on both channels, and every acceptance
  criterion (a)–(d) still passes.

**P04-1. The narrow end value is 8.46e-05, not 8.53e-05, and the narrow trend is not monotonic.**
- Stored `D04n` and our recompute agree: 1−r = 8.074e-06, 4.492e-07, 9.619e-06, 4.434e-05,
  8.464e-05.
- The dip at 0.5 rad/s is real. Over whole periods it is still 4.51e-07 (job 113).
- "~10x improvement" compares the end points only (10.5x). This confirms 19 Nov F7.

**P04-2. The in/co ratio 18.1–19.0 is the narrow family only. In the wide family it is
2.46–2.62.**
- The invariance holds in both families: over whole periods 18.10–18.19 (narrow) and 2.457–2.467
  (wide).
- The spread 18.1–19.0 in the record comes from the window (P04-3).
- So the conclusion (a common frequency cannot re-weight inertia against Coriolis) is stronger than
  stated. The value of the ratio, though, depends on the stroke, so claims row 97 should name the
  family.

**P04-3. The 25 s analysis window holds a non-integer number of trajectory periods. This
explains the open 2026-09-07 item and moves some P04 numbers.**
- At π/10 the window holds 1.25 periods.
- Over the last whole periods, R_dyn(1.36)/R_dyn(π/10) is 18.633 (wide) and 18.662 (narrow),
  against 18.659 predicted from ω² × the filter gain. On the 25 s window it is 18.267 and 18.334
  (job 112).
- So "R_dyn follows ω² scaling" is now explained without the caveat, once whole periods are used.
- The wide 1−r at π/10 is 0.1778 on the 25 s window and 0.2100 over one whole period. The wide
  "231x" becomes 271x.
- Every P04 correlation is therefore a property of the trajectory **and** of the window. The
  qualitative findings (wide worse, narrow slightly better; r(s_load, s_grav) as the discriminator;
  the refuted 0.96 prediction) hold in both windows.

**P04-4. The P04 recovery error growth (2.0e-06 → 8.6e-06 N m) is also the damping rounding.**
- It correlates with Δb·q̇3 at ≥ 0.9999999.
- The remainder is 1.8–2.8e-09 N m at every frequency.
- The log's "1−R² rose … tracking signal growth at the arithmetic floor" should read: "tracking the
  damping-rounding error, which grows with q̇3 ∝ ω_traj".

**P04-5. Provenance of the P04 summaries.**
- The code that wrote `D04` and `D04n` is in no commit on any branch.
- Our independent recompute reproduces all ten stored arrays exactly. The largest difference is
  1.1e-16 (section 4, C). So the numbers are sound, but their generator is missing.
- `d4dot_max` and `d4ddot_ss` are maxima over the trimmed window (t ≥ 5 s); the name "ss" (steady
  state) means that.
- The per-case files do not store ω_traj, A_d4 or B_d4. From the signals: the realised frequency
  is 0.314154 = π/10 (labelled "0.314"), 0.5, 0.7, 1.0 and 1.36 rad/s. The commanded amplitudes
  are 15.000° for q3, and 2.000 m (wide) and 0.270 m (narrow) for d4. The biases are 8.750 and
  9.770 m. Each amplitude is divided by the measured 2nd-order filter gain 1/(1+(0.05ω)²).

**P04-6. The wide P04 file at π/10 is the P02 baseline.**
- Its τ3 is bit-identical to `02_known_load/M2_100kN_0p1111Hz_sp1p50.mat` and to the P04 pilot
  (difference 0).
- So adding `omega_traj` did not change the model at π/10.

**P04-7. Admissibility (old deck slide 27, claims rows 75 and 127).**
- Wide family:
  - At π/10 the peak crowd speed is 0.628 m/s. That is inside the WK-55 limit of 0.76 m/s but
    above the WK-20 limit of 0.54 m/s.
  - The whole wide family therefore exceeds the WK-20 crowd-speed limit at every frequency.
  - Peak crowd acceleration exceeds 0.5 m/s² from 0.7 rad/s on (0.98 m/s²).
- Narrow family: inside both speed limits at all frequencies. At 1.36 rad/s its acceleration of
  0.497 m/s² sits just under 0.5.
- Saddle rate and acceleration limits were never checked for P04.

**Not findings:**
- Recovery holds in all 19 archives: slope −1.000000 on both channels; d4 error 2.3–7.0e-10 N.
- In P03, applied Fy equals the request at every level and max |Fx| = 0 (job 110).

---

## 3. Every figure for P03 and P04: what it shows and how it was made

No P03 or P04 figure exists in `M2/figures/` or anywhere else as a committed image. The only
figures of these experiments are five PNGs inside the old CMPDI decks (v3 Sept 2026 slides 22–24;
v4/v5 Nov 2026 slides 23–27). Copies are in `old_deck_figures/` here. Each slide notes "Regenerated
with matplotlib from saved receipts". **The matplotlib scripts are not in the repository.** Below,
each plotted value is traced to the archive field it must come from, and checked against our
recompute.

| Figure (old deck) | Panels and axes | Data source (archive field) | Check against archives | Problems found |
|---|---|---|---|---|
| `P03_from_receipts.png` (v5 slide 23) | **(a)** Max absolute error against amplitude, log-log. Saddle in N m on the left axis; crowd in N on the right axis.<br>**(b)** Max relative error against amplitude, with a 1/F guide line. | **(a)** `R.q3.maxAbsErr`, `R.d4.maxAbsErr`.<br>**(b)** `R.q3.relMaxErr`, `R.d4.relMaxErr`, one point per `M2_03_*kN.mat`. | All 12 points match (job 110): q3 1.9993–2.0014e-06, d4 3.2–7.0e-10; relative 2.72e-11 → 2.73e-13. | The title "flat at numerical floor" is wrong: the q3 level is the damping rounding (P03-1). The rising crowd curve is round-off on larger operands and is not explained in the figure. |
| `M2g_P03_collapse.png` (v5 slide 24) | **(a)** −e_τ3/F_amp against t for the 6 amplitudes (N m per N).<br>**(b)** \|normalised curve − 100 kN curve\| against t, log scale. | `R.sig.e_tau3(trim)` / amplitude, from each `M2_03_*kN.mat`. | Shape correct. The deviation in (b) equals Δb·q̇3·(1/F − 1/100 kN). Its zeros at t ≈ 5.1, 15.1 and 25.1 s are the turning points of q3 (period 20 s), which proves the damping-rounding cause. | The slide text says "deviation stays at 10⁻¹¹ and below", but the 10 kN curve reaches about 1.8e-10. The 100 kN curve is identically zero and is drawn at an artificial floor near 1e-22. |
| `P04_from_receipts.png` (v5 slide 25) | **(a)** r(s_load, s_full) against ω, both families.<br>**(b)** 1−r, log scale.<br>**(c)** R_dyn against ω, wide family only. | `D04.r_L_full`, `D04n.r_L_full`, `D04.R_dyn`. | Values match the stored summaries exactly (job 111, C). The slide note already gives 8.46e-05. | The title says "narrow improves ≈10×" but the curve dips at 0.5 rad/s (P04-1). Panel (c) "∝ ω²" uses the 25 s window (P04-3). The x-axis label "0.314" is π/10. |
| `M2g_P04_trajectories.png` (v5 slide 26) | d4(t) for the five ω values. Wide on the left, narrow on the right. | `R.sig.d4(trim)` from `M2_04_w*.mat` and `M2_04n_w*.mat`. | Amplitudes and biases recovered (P04-5). | It visibly shows only about 1.25 periods at the lowest ω, which is the window effect. The slide text "narrow … station hard to separate from mass" mixes P06 (station) with P04 (mass). The narrow band ρ₀ is the width only (claims row 76). |
| `M2g_P04_admissibility.png` (v5 slide 27) | Max crowd speed against ω, with lines for WK-55 0.76 m/s and WK-20 0.54 m/s. | `D04.d4dot_max`, `D04n.d4dot_max`. Limits from claims rows 75 and 127. | Values match. | The slide says the wide family exceeds the limits only "at ω ≥ 0.5", but it exceeds the WK-20 0.54 m/s limit already at π/10. The 0.5 m/s² acceleration limit is in the text but not plotted. |

Figures that are **not** P03/P04, listed so they are not confused with them:
- `M2/figures/M2_fig2_recovery_error` and `M2_fig3_verification` are from the P02 archive.
- `M2_fig1_station_confounding` and `M2_fig4_rho_…` are from the wrong-station runs (P06).
- All four were drawn by `plot_m2.m`.
- `M2/figures/working/*` are the pre-filter-fix P02 figures, marked "do not cite".
- `meetings/figures_generated/fig_P03_EIV…` and `fig_P04_inverter…` belong to M4 parts P03 and P04,
  not M2.

---

## 4. Our recompute (read-only), in `recompute/`

| Job | What it does | Output |
|---|---|---|
| 110 | Lists every variable, option, provenance field and metric in all 19 P03/P04 files. | `110_…log` |
| 111 | **A.** Damping-rounding test on P03.<br>**B.** Per-case damping test on P04 (its frequency fit is wrong at π/10, superseded by 112).<br>**C.** `D04`/`D04n` against a recompute from raw signals.<br>**D.** P04 wide π/10 against the P02 archive. | `111_…log` |
| 112 | Grid-search fit of ω_traj and the amplitudes. R_dyn on 25 s against whole periods. | `112_…log` |
| 113 | All P04 correlations and the in/co ratio on 25 s against whole periods. | `113_…log` |

All four jobs ran through the MATLAB job runner (R2025b) on 3 December 2026. They only `load` the
archives and print; nothing was saved or simulated.

## 5. What this audit does not change

- The P03 conclusion stands: linear recovery over 10–1000 kN, exact in this model.
- The P04 conclusions stand:
  - a common trajectory frequency does not re-weight inertia against Coriolis;
  - the effect of frequency depends on the stroke;
  - r(s_load, s_grav) is the discriminator;
  - the prediction of 0.96 was refuted.
- Both are noise-free, motion-prescribed, vertical-force-only (Fx = 0) results on Machine A
  parameters.
- P04 measures correlations between sensitivity columns; it is not an identification or a
  conditioning result (that is P06).
