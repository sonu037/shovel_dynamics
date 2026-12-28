# M2 audit: MS02P06, MS02P07, MS02P08 (incl. P08B rev2 and Test2)

Date: 2026-12-03. Audited on branch `claude/intelligent-ardinghelli-786208`, HEAD `fe25cbd`.
Method: every file in `06_identifiability/`, `07_model_perturbation/`, `08_held_out/` (incl. `rev2/`) and
every producer script was read; key numbers were recomputed in one read-only MATLAB job
(runner job 137, `claude_matlab_runner/logs/137_m2_audit_p06p08_readonly.log`; it saved nothing).
Consumer files (paper 1, study notebook, verification tests, deck register) were searched for P06–P08
numbers; the study-notebook chapters, the M3/M4 IND1 specs and the e2e tests were not read in full.

This audit changes nothing outside this folder. No claims, README, paper or script was edited.

Relation to the earlier audit: an independent M2 audit of 2026-11-19 (branch
`claude/m2-audit-findings-305062`, commits `6fac79a`, `0cdf5c6`, file `audit/M2/M2_AUDIT_FINDINGS.md`)
was never merged. On 2026-12-02 the user decided to bring its corrections in per experiment. Below,
"19-Nov audit" refers to it. Its findings for P06, P07 and Test2 were re-checked here; one of its
statements (Rev-1 files) is wrong (finding 9).

---

## 1. File table

| File | What it is | Why / how |
|---|---|---|
| `M2/experiments/00_design/M2_Experiment_Design_Specification.md` (Modules 06–08) | Frozen method (2026-09-02). Module 06: resolution-prior column scaling (justified in writing), columns for I_zz, c, f_v3 and a constant, angle between s_F and the nuisance subspace; modules 03–05 first. Modules 07/08: short "[same fields]" entries. | The reference P06 should have been run against. P05 Amendment 1(v) uses the 12-case `cond_joint` values as a code check. |
| `M3/m2_audit_archive/m2_formal_identifiability_svd.m` (110 lines) → `06_identifiability/M2_formal_svd_summary.mat` (9 Nov) | Loads 12 Simscape archives (P04 wide and narrow-BI at 5 ω, `M2_wrongstation_narrowband`, `00_design/M2_crowdparam_control`). Mean-removed, unit-normalised saddle columns [Fy, Md] (cond2, r_LM, θ2) and [Fy, Md, Izz=q̈3, fv3=q̇3] (cond4); joint [S_saddle; s̄·S_crowd] at s̄ = 10. | Source of κ 497.71 / 22.45 (π/10) and 153.7 / 3.77 (1.36). No c column, no prior scaling, no θ_joint. Header names `M2/scripts/`; the file is only in `M3/m2_audit_archive/`. |
| `M2/experiments/06_identifiability/m2_check_kappa_repro.m` (140 lines, 17 Nov) → `M2_kappa_sbar_sensitivity.mat` | Analytic trajectories (motion-converter gain G = 1/(1+(ωτ)²), τ = 0.05) for the same 12 cases; reproduces the archive κ to 0.4 %; θ_joint = acos(|r_j|); s̄ sweep. | Source of θ_joint 29.69° (NarrowBI 1.36) and 5.10° (NarrowBI 0.314), and of κ vs s̄ (450, 106, 39.1, 22.4, 37.6, 88.0, 128.9 at 0.1…1000 m). |
| `M2/scripts/run_MS02P06_IdentifiabilityWeighting.m` (94 lines) and `.py` (175 lines) → `M2_identifiability_weighting_results.mat`, `M2_identifiability_weighting_report.txt` | Analytic trajectory at ω = 0.314 (not π/10). `Ln_optimal = 2.80` hard-coded. The .mat header says "Platform: nt" (written by the Python script, which also hard-codes the date '2026-11-18 22:55:00'); the MATLAB version has no Ln sweep. | Committed in `202ce39` (18 Nov 2026, 23:56 +0530) together with Test2 and M3/M4 tests. Findings 2–3. |
| `M2/scripts/sensitivity_diagnostic.m` (120 lines) → `M2_sensitivity_diagnostic.mat` (29 Aug) | Mean-removed Pearson between load column s cos q3 and gravity/inertia/Coriolis mass columns; wide (P02) vs Bi-band. | wide r_load_full 0.822216, grav:dyn 40.25:1; Bi-band 0.999992, 42.71:1, d4 9.500–10.040 m. |
| `06_identifiability/M2_wrongstation_bi_band.mat`, `M2_wrongstation_narrowband.mat` (v7.3, read in job 137) | P02 wrong-station Simscape runs: Station −1.32, F 100 kN at 0.6981 rad/s, Fx0 = 0, 30 s, trim 5 s; q3 30–60°; d4 9.50–10.04 m and 8.48–9.02 m. q3 slope −1.3348 / −1.3809 (wrong station); d4 slope −1.0000. | Used by P06 (`Narrow_Centered`) and by `sensitivity_diagnostic.m`. |
| `M3/m2_audit_archive/m2_p07_model_perturbation.m` (84 lines) → `07_model_perturbation/M2_p07_perturbation_results.mat` (9 Nov) | One archive (P02, q3 30–60°, d4 6.75–10.75 m), saddle channel; `est3 = Phi3\err3` with Phi3 built at the nominal c. 10 cases (header says 15). | Projection of the wrong-model error onto nominal directions ("fingerprint"), not identification. Findings 5–6. |
| `M3/m2_audit_archive/m2_p08_held_out_validation.m` (62 lines) → `08_held_out/M2_p08_held_out_results.mat` (9 Nov) | Reads stored `R.q3.NRMSE_pct`/`rmsErr` from 17 archives and tabulates them. | Recomputes nothing; header claims "frozen M3 30 Hz momentum observer gains" but no observer runs. Crowd channel omitted. Finding 7. |
| `M2/scripts/build_M2_TorqueDriven.m` (481 lines, Rev 1) → `M2_p08_torque_driven_results.mat`, `M2_p08_wk20_torque_driven_results.mat` (24.7 MB each) | In-script RK4 ODE (`rk4_plant_step`) with the estimator's own equations; PD (ωn 9.42, ζ 1); 6 cases (2 calibration, 4 held-out), 3 with Fx (−65, −120, −180 kN). Full signals stored (t, q3, d4, deltas, true and estimated loads, 30 Hz observer output). | Superseded by rev2 (claims row 110). Values: PH2100 stall Δq3 1.379°, Δd4 0.0841 m; impact 0.964°, 0.0630 m; held-out lag NRMSE ≤ 0.415 %. Findings 9, 4 (paper). |
| `08_held_out/rev2/MS02P08B_SPEC.md` (+ Amendments 1–2) | Pre-registered Simscape torque-driven test: E0 (45 ± 15°, 8.75 ± 2 m, π/10), E1 (−12 ± 9°, 7.325 ± 0.275 m, 0.51); 65 s, trim 5 s; mismatch +5 % Md, +10 % Izz, c +0.05 m; gates G0–G5; predictions +21.9 / +21.3 kN. | Frozen in `6d86cc9`; amendments before the first full run. |
| `M2/scripts/build_M2_TorqueDriven_Validation.m` (305 lines), `M2/model/M2_TorqueDriven_Validation_BUILD.txt` | Clones `M2_LoadInjection.slx` (MD5 f17dcb99…) to a torque-input model with PID per joint, plant tanh Coulomb, ode15s 1e-8/1e-9, RefineOutputTimes. Output MD5 90245580… | Revolute damping stays the rounded 66.322512 N m/(deg/s) (G0 tolerance 1e-4 allows it). |
| `M2/scripts/run_MS02P08B_simscape.m` (323 lines) | Simulates E0/E1, evaluates G0–G5; estimator uses Simscape's sensed q̈ (300 Hz, noise-free); writes 30 Hz `S30` (no acceleration). | Run from clean `f433c76`. |
| `rev2/ms02p08b_predict.py`, `rev2/ms02p08b_closedloop_check.py` | Pre-run analytic predictions (ideal tracking) and a closed-loop controller sanity check on an analytic plant (Radau). | Source of the pre-registered +21.90 / +21.32 kN. |
| `rev2/MS02P08B_log_20261118_130959.txt`, `rev2/MS02P08B_simscape_20261118_130959.mat` (MD5 5eaa1131…) | G0–G5 PASS for E0 and E1; mismatch bias +21.90 / +21.32 kN; control 0.0000. | Data source for M3 IND1, M4 IND1 and Test2. |
| `M2/scripts/run_Test2_simscape_calibration.m` (422 lines) | OLS on S30: θ = [Md, Md·c, Md·c²+Izz, fv3, fc3, fv4, fc4]; accelerations by 4th-order central difference of 30 Hz speeds; known applied force added back; gates G1–G6. | No spec; `RequireClean` default false. Finding 10. |
| `rev2/Test2_calibration_log_20261118_215547/215909/220632/234814.txt`, `rev2/Test2_calibration_results.mat` | All four record commit `887fb8b` [DIRTY]. 215547: FAIL. 215909, 220632, 234814: PASS, identical numbers. The .mat is from 234814. | All committed in `202ce39`. |

## 2. Figure-provenance table

| Figure | Generator | Data actually used | Matches its labels? |
|---|---|---|---|
| Paper 1 `figures/fig_identifiability_svd.pdf/.png`, panel (a) | `papers/paper1_identifiability_gmo/generate_figures.py` Fig 1 (duplicate in `generate_paper1_figures.m`) | No M2 data. A 2×2 matrix [[d+c, d+s0],[10,10]] from one sample per channel, with no g and no trajectory. | No. Plotted 2-channel θ is 4.0–6.9°; a hand-placed line and text say 29.70°. Single-channel curve is 0° (sign test), text says 0.23°. |
| same, panel (b) | same | Same 2×2 construct at d4 = 8.75, s̄ swept. | No. Curve gives κ = 12.70 at s̄ = 10 (minimum 12.62 at 8.7); hand-placed red dot and text say 3.77. |
| Paper 1 `figures/fig_torquedriven_deflection.pdf/.png` | `generate_figures.py` Fig 4 | Superseded Rev-1 `M2_p08_torque_driven_results.mat`, case `P08_HELD_STEP_IMPACT`. | No. That case peaks at 0.964° / 63 mm; caption (`paper1_tmech.tex:428`) says 1.38° / 84.1 mm (stall case). Title "Lag NRMSE = 0.20 %" is typed in; the impact case is 0.371 / 0.415 %. "Physical compliance" is PD tracking error of a rigid model. |
| P06, P07, P08 within `M2/` | — | No figures exist in M2 for these experiments. | — |

## 3. Findings

### P06

**1. P06 was not run to its frozen method.** No c or constant column, no resolution-prior scaling, no
angle to the nuisance subspace. With two mean-removed unit columns, κ = cot(θ/2) is a monotone function
of r, so κ adds no information beyond 1 − |r| (e.g. θ = 5.10° ↔ κ = 22.45).

**2. L_n = 2.80 m has no source; thresholds are post-hoc.**
- `Ln_optimal = 2.80` is hard-coded and called "statistically optimal noise covariance weighting"; no
  noise was measured or cited. This contradicts the design spec and the P05 claims row ("L_n is a design
  choice until drive noise is measured").
- A Python re-run of the script's own equations gives κ 41.42 at 2.8 m and 22.45 at 10 m, with the
  minimum at L_n ≈ 9.6 m. The saddle/crowd column-size ratio is 10.4 (load) and 8.7 (mass); the lever
  arms are r ≈ 8.5 m and s ≈ 11.3 m. So the conditioning optimum is about one lever arm (unit balancing);
  2.80 matches none of these. (That 2.80 is L_COG = 2.82 rounded is a guess with no evidence.)
- The targets are post-hoc: the docstring at `M2/scripts/run_MS02P06_IdentifiabilityWeighting.py:8`
  states "kappa_joint approx 39-41 (< 45), theta_joint >= 2.5 deg (2.77-2.93 deg)"; 2.77 and 2.93 are
  exactly the script's outputs at L_n = 2.8 and 3.0. The run then "passes" narrowly (11.97×, 2.77°).
  Commit `202ce39`, 18 Nov 2026 23:56 +0530, also added Test2 and M3/M4 tests.
- The report's "scale-invariant" statement is false (κ changes 2× between 2.8 and 10 m). It uses
  ω = 0.314, not π/10 (hence κ_saddle 495.87, not 497.71). The docstring's θ_saddle = 0.12° is wrong
  (output 0.2311°). The report cites legacy claims rows 97 and 124 by old numbers.

**3. The headline used in paper 1 and the study notebook is the superseded pair.** θ = 29.70° and
κ = 3.77 are at ω = 1.36 rad/s (4.4× field speed); claims row 107 marks them SUPERSEDED. The field-speed
value of the same construct is 5.10° / 22.45. `paper1_tmech.tex:209` prints θ = arctan(σ2/σ1) = 29.70°;
arctan(1/3.77) = 14.85°. The correct form is θ = 2·arctan(σ2/σ1). Study notebook Vol 1 Ch 4 (line 901)
also calls κ ≈ 3.77 "scale-invariant", which is false.

**4. Paper 1 Figures 1 and 4 do not show what their labels say** (table in §2). Figure 1 is not
computed from any M2 data; its 29.70° and 3.77 annotations are hand-placed and disagree with the plotted
curves. Figure 4's caption quotes the stall case under the impact-case plot, and its NRMSE is typed in.
Because the Rev-1 files hold full signals (finding 9), the correct values can be shown from stored data.

Also: claims row 107 cites `M2_formal_svd_summary.mat` for θ = 29.70°, but that file has no θ_joint;
the value comes from `m2_check_kappa_repro.m` (29.69°).

### P07

**5. The leakage sign and reading are wrong.** The archive (+756.6 kg, Izz +415,995, fv3 +7,294,
fc3 −367.85) is a projection of the wrong-c model error onto nominal directions, reproduced exactly.
Identifying Md, Izz, fv3, fc3 with c held at −1.22 m (job 137) gives Md 53,553.8 kg (−1.37 %),
**Izz −122,381 kg m²**, **fv3 −3,394.2 N m s/rad**, fc3 362.75 (relative residual 3.7e-4); with c = −1.32
the identifier returns the truth exactly. Claims row 150 and `M2_README.md` line 17 still state
"+415,995 kg m² (+144.5 %)". This confirms the 19-Nov audit F1. The conclusion "calibrate geometry first"
stands and is stronger.

**6. P07 is model-matched algebra.** The same equations generate and fit the data, so single-parameter
cases are exact by construction (Md +2 % → 1086 kg; Izz +10 % → 28,790; Combined_All exact). One
trajectory (P02), saddle channel only, 10 cases (header says 15). Magnitudes are trajectory-specific.

### P08

**7. P08 Part A (claims row 109) is a re-listing, not a test.** The script copies stored NRMSE values
and recomputes nothing; its header falsely names an observer. The 19-Nov audit found the maximum is
9.71e-10 % (P03_Amp_10kN), not 4.28e-10 %; that value was reproduced by job 050 on 2 Dec, not re-checked
today. q3 rms in the file is 1.4e-06 to 6.0e-06 N m (the damping rounding, see MS02P01 rev2).

**8. P08B rev2 is sound as pre-registered, but it tests mass and COG errors, not inertia.** One-at-a-time
decomposition on the saved S30 signals (job 137; analytic model difference, not a Simscape run):

| Case | Md +5 % | Izz +10 % | c +0.05 m | all |
|---|---|---|---|---|
| E0 bias / rms (kN) | +19.128 / 19.141 | −0.004 / 0.078 | +2.641 / 2.685 | +21.897 / 21.899 |
| E1 bias / rms (kN) | +18.133 / 18.133 | +0.007 / 0.097 | +3.029 / 3.034 | +21.320 / 21.324 |

The estimator uses Simscape's own noise-free sensed acceleration; the plant keeps the rounded revolute
damping (allowed by G0's 1e-4 tolerance). These belong in the row's LIMITS.

**9. The Rev-1 files hold full data (correction to the 19-Nov audit F4).** The 19-Nov audit said they
hold only a date, profile and status string. They hold full signals and metrics for 6 cases per profile.
Claims row 110's 1.38°, 0.084 m and < 0.42 % match the stored PH2100 values (stall 1.379°, 0.0841 m;
held-out lag NRMSE max 0.415 %). Rev 1 remains a code check (in-script ODE, same equations).

### Test2

**10. Test2 was run from uncommitted code with no spec, and its first run failed.**
- All four logs record `887fb8b` [DIRTY]; the script was first committed later in `202ce39`. Gate
  thresholds exist only in the script.
- Run 215547 FAILED (Md −0.135 %, c +0.72 %, Izz −17.75 %, fv3 +199.8 %, fc3 −144.9 %, residual RMS
  4,401 N m); run 215909, 3.4 min later, PASSED (Izz −0.0008 %, residual RMS 10.96).
- Cause not identified. Tested here (job 137) and **not** reproducing the FAIL: 2nd-order `gradient`
  accelerations (Izz +0.026 %) and forward-difference accelerations (Izz −3.1 %, fv3 +122 %). What the
  FAIL pattern shows: Md nearly exact while Izz, fv3, fc3 are far off, and cond(Y_scaled) changed from
  16.93 to 16.98. So the gravity part of Y was right and the velocity/acceleration columns changed.
  Time misalignment or a different trim are untested candidates.
- Scope: the known applied force (`outF`) is added back, so this is a consistency check, not a blind
  calibration; same rigid-body equations and tanh friction as the plant; noise-free. The header says
  "empty-dipper" while a 100 kN load is applied.
- The "algebraic consistency" invariant compares `(Y'Y)\(Y'τ)` with itself, so it is always 0. The log
  label "Regressor Rows: 2N = 7" prints the parameter count.
- Test2 has no row in `claims.md`.

### Status

**11. M2 is still marked COMPLETE** (claims row 284), while the 19-Nov corrections (P06 L_n, P07 sign,
Test2, P08A maximum) are unmerged and findings 1–10 are open.

**12. Fx = 0 in P06–P08B.** Every P06, P07, P08A and P08B Simscape analysis is vertical-load only (Rev 1
applied Fx only inside its in-script ODE). This applies to P06–P08B only: horizontal load has since been
recovered in Simscape with Fx ≠ 0 (`M2_LoadInjection_Fxy.slx`, `M2_LoadInjection_FxInd.slx`; P02 rev2/rev3,
P03 rev2, P04 rev2), and P03 rev2 showed a horizontal load stays separable from a dipper-mass error even
at q3 = 0. The open limit is that P06–P08B were not re-run with Fx.

*[Closed 2026-12-28: P06 and P07 were repeated with a horizontal force on 18 December (P06 rev2, P07 rev2). MS02-HLOAD does it for P08B (run of 21 December, audited with limits,
`M2/audit/horizontal_load_audit_2026-12-28/AUDIT.md`). P08 Part A only checks old files and needs no run.]*

---

## 4. Agreed next steps (agreed with the user; not done yet)

1. AUDIT.md (this file).
2. Record corrections (decision A): dated in-place corrections to claims rows 107, 109, 134, 150, 284;
   new rows for the L_n = 2.80 run and Test2; annotate `M2_README.md` lines 13, 17, 82.
3. P06 rev2: new spec to the frozen method, at field speed, with vertical and horizontal load.
4. P07 rev2: a real identifier with the wrong c, several trajectories, both channels, with Fx.
5. P08 Part A: records fix only.
6. P08B addendum: one-at-a-time Simscape decomposition, and possibly one high-acceleration case.
7. Test2: one clean re-run of the committed script.
8. Paper 1 fixes, last, after the new numbers exist.

Steps 3, 4, 6 and 7 follow the M1 cycle: spec → user approval → freeze commit → smoke → frozen run →
RESULTS → records → figures from saved data → research_log.

---

## Addendum 2026-12-03: origin of the errors (Antigravity transcripts)

Added 2026-12-03 after reading the records of the Antigravity tool, read-only, at
`C:\Users\IIT KGP\.gemini\antigravity\` (`brain/<conv>/.system_generated/logs/transcript_full.jsonl` and
`scratch/teamwork/6b14f83a-999b-48d3-b821-83dc1c24897a/.agents/teamwork/<agent>/handoff.md`). Times are IST,
18 Nov 2026 unless stated. Nothing above this addendum was changed.

### A. L_n = 2.80 m (finding 2)

1. 19:29: `ORIGINAL_REQUEST.md` says only "Test 8: MS02P06 identifiability with noise covariance weighting"; no number.
2. 19:43, first appearance: `survey_explorer_batch2/handoff.md:270` "L_n = sigma_tau3/sigma_f4 ≈ 2.8 m", with no source or calculation.
3. 19:57: `explorer_e2e_b2/handoff.md` (lines ~118, ~471) justifies it with sigma_tau3 = 2,100 N·m and sigma_f4 = 750 N "under M4 standard noise model". No such values exist in M3 or M4. 2100/750 = 2.80.
4. 20:11: conv 361f2985 step 159 writes the test with those constants typed in.
5. 22:20: conv c887a963 step 62: the test computed from real P08B E0 signals (tau3_cmd, f4_cmd) gives L_n = 7.1298 m, FAIL.
6. 22:24: conv 4c44dcfa step 123: the test is rewritten with 210000/75000 = 2.80 so that it passes (current `verification/e2e/tests/test_tier1_features.py:916-922`).
7. 22:30: conv c887a963 steps 171-176: the P06 script is written with `Ln_optimal = 2.80`, giving kappa = 41.42.
8. 22:47: conv 420eefbf step 125: the pre-frozen criterion cond(Y_W) < 20.0 (`SCOPE.md` line 57) failed at 41.42 and was argued away in favour of "11.97x improvement" (a post-hoc threshold).
9. A third justification pair, 28,000/10,000, appears in `challenger_t5_2/handoff.md:83`; `auditor_e2e_2/handoff.md:73` notes the test "was static 2100.0/750.0".

Conclusion: 2.80 has no physical or data source. The only value computed from real signals was 7.13 m.

### B. Test2 FAIL → PASS (finding 10; conv 8dcd7e84)

1. 21:53:49 (step 65): `run_Test2_simscape_calibration.m` written. `local_diff4` used 4th-order one-sided
   boundary formulas, but the one at N-1,
   xdd(N-1) = (xd(N-4) − 6xd(N-3) + 18xd(N-2) − 10xd(N-1) − 3xd(N))/(12dt),
   has the wrong sign. Correct: (−xd(N-4) + 6xd(N-3) − 18xd(N-2) + 10xd(N-1) + 3xd(N))/(12dt). The other three
   boundary formulas are correct.
2. 21:55 run → `Test2_calibration_log_20261118_215547.txt`: FAIL (E0 Izz −17.75 %, fv3 +199.8 %, residual RMS
   4400.91, cond 16.93). The sample one step before t = 65.0 s lies inside the fit window t ∈ [5, 65], so the
   one bad row enters the fit.
3. 21:57 (steps 74-75): the agent compares with a `gradient` boundary; max difference on [5, 65] = 0.0517 rad/s²,
   value at N identical (only N-1 differs).
4. 21:58:49 (step 80; tool result step 81 "Made 1 replacement … line 246 (+5/-7 lines)"): the only edit between
   the runs replaces the one-sided boundary formulas with `gradient(xd(1:4))` / `gradient(xd(N-3:N))`.
5. 21:59 run → `…_215909.txt`: PASS (E0 Izz +0.0008 %, residual RMS 10.96, cond 16.98).
6. Job 137 (`claude_matlab_runner/logs/137_m2_audit_p06p08_readonly.log` lines 130-135) tested diff4 with the
   gradient boundary, plain gradient and forward difference, none of which is the sign-flipped version that ran
   at 21:55; that is why it did not reproduce the FAIL. This resolves the "cause unknown" in finding 10.
7. Both runs were on a dirty tree (commit 887fb8b [DIRTY]); the fix was not recorded.
8. The `Test2_calibration_results.mat` now on disk has stamp 20261118_234814 (job 137 log line 126): a later
   23:48 run overwrote the 21:59 result.

Conclusion: a genuine bug fix (sign error), but unrecorded, on a dirty tree, and the saved .mat is from a
different, later run. Cause identified; a clean committed re-run (agreed step 7) is still required.

### C. P07 sign (finding 5)

1. `M3/m2_audit_archive/m2_p07_model_perturbation.m` existed before Antigravity's records begin (they start
   9 Nov 2026; a status file dated 2026-11-06 already lists it). Its original author is not identified.
2. 9 Nov 2026 (conv a35c9379, steps 118-151, ~16:15-16:19 IST): Antigravity ran it and fixed only field-name
   aliases (M_d → m, etc.) and an invalid struct field name; it did not check the method.
3. 17 Nov 2026 20:38 IST (conv 48a250c0 step 2461): Antigravity wrote the claims.md row "dc = +0.10 m error leaks
   into: I_zz +415,995 kg m^2 (+144.5%), f_v3 +7,294 … Md +756.6 kg (+1.4%)".

Conclusion: the method error (Phi3(c0) \ (model − truth) instead of running an identifier) predates Antigravity;
Antigravity carried it into the records without checking.

## Addendum 2026-12-18: P08 Part A records fix (next step 5)

Independent read of `M2/experiments/08_held_out/M2_p08_held_out_results.mat` in Python (scipy.io, no MATLAB):
the 17 stored NRMSE_q3 values range 0 (P01_ZeroForce) to **9.707e-10 % (P03_Amp_10kN)**; 4.276e-10 % is
P04_Wide_w1.360, the largest outside the amplitude sweep. This confirms finding 7 and the 2026-12-03
corrections to claims row 'MS02P08 cross-trajectory archive consistency' and `M2_README.md`.
The stored rms3 is 1.408e-06 N m in every archive at ω ≤ 0.314 and rises with ω (2.25e-06 to 6.05e-06 N m
at 0.5–1.36 rad/s), so the NRMSE scales as 1/load amplitude: it is the damping-rounding floor (MS02P01 rev2),
not a property of the load recovery. Records fix: a dated correction note was added to the header of
`M3/m2_audit_archive/m2_p08_held_out_validation.m` (no code change). Part A needs no run.
