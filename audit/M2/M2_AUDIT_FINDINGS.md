# M2 audit — findings and recompute check (MS02P01–MS02P08B)

Audit date: 2026-11-19. Audited at commit `202ce39` (branch `claude/m2-audit-findings-305062`).
Scope: every M2 sub-experiment (P01–P08, P08B rev2, the post-closure P06 weighting run and the
Test2 calibration), the M2 rows of `claims.md`, `M2_README.md`, the generator scripts and all 51
`.mat` archives under `M2/experiments/`.

This audit changes nothing in `M2/`, `claims.md` or `M2_README.md`. It adds only this folder.

| File | What it is |
|---|---|
| `m2_audit_recompute.m` | Read-only, independent recomputation from the raw saved signals. It has its own M1 inverse dynamics, its own J'F and its own regression (`[x 1]\y`, not `polyfit`). It also recomputes P06 from the Simscape archives and P07 by direct identification. |
| `m2_audit_recompute_log.txt` | Console output of the run above (MATLAB R2025b). |
| `m2_audit_recompute_results.mat` | Numbers from that run. |
| `m2_audit_rerun.m` / `m2_audit_rerun_log.txt` | Re-simulates 6 archived cases with the **current** committed `M2_LoadInjection.slx` and `recover_load.m` (`Save=false`; the model is not saved). |

## Summary

The core M2 result holds. In the motion-prescribed, noise-free Simscape model, the residual
recovers −J'F exactly (slope −1.000000 on both channels in every archive, at the round-off floor).
Re-simulating today reproduces the August/September archives **bit for bit**. Most numbers in
`claims.md` reproduce to the printed digit.

Three findings change what M2 claims:

1. **P07: the sign of the headline leakage is reversed (HIGH).** A +0.10 m error in c does not
   give "+144.5 % inertia". If Izz is identified with c fixed wrong, it comes out **negative**
   (−122,381 kg m², −142.5 %).
2. **P06 weighting run: L_n = 2.80 m is hard-coded and has no source (HIGH).** It is labelled
   "statistically optimal", but no noise was measured. The pass thresholds were not in the
   frozen spec. The run also contradicts the 22x headline that `claims.md` still carries.
3. **Test2 calibration: run from uncommitted code; first run FAILED (HIGH).** The PASS came
   3.5 min later after an unrecorded change. There was no frozen spec, and nothing is in `claims.md`.

Two numbers in `claims.md` are wrong. The P08 Part A maximum NRMSE is 9.71e-10 %, not
≤ 4.28e-10 %. The P04 narrow 1−r at 1.36 rad/s is 8.46e-05, not 8.53e-05. `M2_README.md` is
stale in three places.

---

## Findings

### F1 — HIGH — P07: the "+144.5 % inertia / +191.9 % viscous" leakage has the wrong sign and reading

*Where:* `claims.md` row "MS02P07 Full Geometric Leakage" (and the superseded row 98), the
`M2_README.md` P07 status, `M2_p07_perturbation_results.mat` (`COG_c__0p10m`). Generator:
`M3/m2_audit_archive/m2_p07_model_perturbation.m`.

*What the archive computes:* `est3 = Phi3 \ err3`, where `err3 = (wrong-c model − measured − load)`
and `Phi3` is built with the **nominal** c. This projects the wrong-c model **error** onto the
nominal parameter directions. It is a fingerprint, expressed in "model minus truth" sign. It is
not the result of identifying parameters when c is wrong.

*Recomputed (section 6 of the log):*

| | dMd | dIzz | dfv3 | fc3 |
|---|---|---|---|---|
| (a) archived projection (reproduced exactly) | +756.6 kg | +415,995 | +7,294.1 | −367.85 |
| (b) identify Md, Izz, fv3, fc3 with c fixed at −1.22 m | **−746 kg (−1.37 %)** | **Izz = −122,381 (−142.5 %)** | **fv3 = −3,394 (−189.3 %)** | +362.75 |

In (a), only 2.7 % of the error RMS is left unexplained, so the fingerprint is real. But the
number an identifier would actually return is (b). That number is about the **negation** of (a)
and is non-physical: negative inertia and negative viscous friction.

*Correct statement:* "A +0.10 m error in c, if c is held fixed during identification on this
trajectory, drives the identified Izz negative (−122,000 kg m²) and fv3 negative (−3,400
N m s/rad). Md moves by −1.4 %." The conclusion "calibrate geometry first" stands, and is
stronger. The sign and the "+144.5 %" wording must be corrected.

*Also:*
- The result comes from **one** trajectory (wide E0, q3 = 45 ± 15°, ω = 0.698 rad/s, saddle
  channel only). The magnitudes depend on the trajectory and should not be stated generically.
- The script header says "15 systematic perturbations"; the script has 10 cases.
- The header names `M2/scripts/m2_p07_model_perturbation.m`, but that file does not exist. The
  script is only in `M3/m2_audit_archive/`.
- The archive stores no git commit and no timestamp.

### F2 — HIGH — P06 noise-weighting run (added 2026-11-18 22:55, after M2 closure)

*Where:* `run_MS02P06_IdentifiabilityWeighting.m` / `.py`,
`M2_identifiability_weighting_results.mat`, `M2_identifiability_weighting_report.txt`. All were
committed in `202ce39`.

1. **L_n = 2.80 m is a hard-coded constant.** It is described as `sigma_tau3/sigma_f4`, but no
   σ is computed, measured or cited anywhere in the repository. The frozen design spec
   (`M2_Experiment_Design_Specification.md:277`) lists L_n = 1, 3, 10 m as a **design choice
   until noise is measured**. `claims.md` (P05 Part 1 row) and `research_log.md:1764` say the
   same. The labels "OPTIMAL_COVARIANCE" and "statistically optimal" are unsupported.
2. **2.80 m is not the conditioning optimum either.** On the Simscape narrow-band archive
   (ω = π/10), κ_joint is smallest at **L_n ≈ 9.55 m (κ = 22.44)**. At 2.80 m, κ = 41.47.
   The report's own sweep shows the same: 22.45 at 10 m against 41.42 at 2.8 m.
3. **The pass thresholds (> 10x improvement, θ_joint ≥ 2.5°) are not in the frozen spec.**
   The run passes them narrowly (11.97x, 2.77°). Without a pre-registration record, these are
   post-hoc criteria.
4. **The report's "Gauss-Markov scale invariance" line is false.** κ changes by 2x between
   L_n = 2.8 m and 10 m. `claims.md` row 97 already records that θ_joint is not scale-invariant.
5. **Wrong frequency.** The run uses analytic trajectories at ω = 0.314. The archives use
   π/10 = 0.3141593. That is why its κ_saddle is 495.87 and not the 497.71 that `claims.md`
   quotes. The archive values were recomputed and confirmed: 497.71, 22.45, 153.71, 3.77.
6. **The header comment contradicts the code.** The comment says `W = diag(1, Ln^-2)`. The code
   multiplies the crowd rows by L_n, which is inverse-σ weighting with L_n = σ_τ3/σ_f4.
7. **Not reconciled with the claims.** `claims.md` row 124 and `M2_README.md` still give
   "497.71 → 22.45, 22x at s̄ = 10 m". The new file says "12x at L_n = 2.8 m". Both cannot
   be the M2 headline.
8. **The narrow ω = 0.500 rad/s case is pathological** (κ_saddle = 2110; κ_joint = 69.5 at
   10 m; the optimum is at L_n = 100 m). Any statement of a P06 trend over frequency must show
   this case.

*Recommendation:* withdraw the "optimal L_n = 2.80 m / 12x" result, or relabel it as one
design point. Keep row 124 (s̄ = 10 m) as the provisional headline until drive noise is measured.

### F3 — HIGH — Test2 Simscape calibration: provenance and pre-registration

*Where:* `M2/scripts/run_Test2_simscape_calibration.m`,
`08_held_out/rev2/Test2_calibration_log_*.txt` (4 runs), `Test2_calibration_results.mat`.

- All four runs record commit `887fb8b` **[DIRTY]**. The script itself was first committed later,
  in `202ce39`, so no committed version of the code that produced the results exists.
- **Run 1 (21:55:47) FAILED:** Izz −17.75 %, fv3 +199.8 %, fc3 −144.9 %, residual RMS
  4,401 N m. **Run 2 (21:59:09), 3.5 min later, PASSED:** Izz −0.0008 %, residual RMS 11 N m.
  The change between the two runs is not recorded. Keeping the FAIL log was the right call; the
  cause still needs to be stated.
- There is no spec frozen before the run. The gate thresholds (G4: Md, c < 0.1 %, Izz < 1 %;
  G5: friction < 5 %) appear only in the script.
- **Scope limits to state.** The regression is compensated with the **known applied force**
  (`outF`), so it is not a blind calibration. The plant has the same rigid-body structure and
  tanh friction as the regressor, and the data are noise-free. A PASS therefore confirms that
  the regressor and the plant are consistent. It does not show that calibration works in the field.
- Print bug: `Regressor Rows: 2N = 7` prints `size(Cov_theta,1)`, which is the parameter count,
  not the row count.
- Test2 appears in neither `claims.md` nor `M2_README.md`.

### F4 — MEDIUM — P08 Part A: wrong maximum, and the "cross-check" only copies stored values

- `claims.md` row 99 and `M2_README.md` say "max NRMSE_q3 ≤ 4.28e-10 %". The archive's own
  maximum is **9.707e-10 %** (`P03_Amp_10kN`), and the recompute from raw signals gives the
  same. The 4.28e-10 figure is the maximum over the frequency-sweep cases only. The magnitude
  does not matter physically, but the stated number is wrong.
- `m2_p08_held_out_validation.m` does not recompute anything. It reads `R.q3.NRMSE_pct` from
  each archive and tabulates it. Its header says "frozen M3 30 Hz momentum observer gains" are
  evaluated; no observer is used. This audit is the first recomputation from raw signals
  (section 7 of the log).
- The script header names `M2/scripts/`, but the file is only in `M3/m2_audit_archive/`.
- `M2_p08_torque_driven_results.mat` and `M2_p08_wk20_torque_driven_results.mat` (Rev 1) hold only
  a date, a profile and a status string. The superseded Rev-1 numbers (1.38°, 0.084 m, 0.42 %)
  are not in any archive.

### F5 — MEDIUM — The provenance flag cannot tell modified code from new output files

- 39 of 40 `recover_load`-format archives carry "DIRTY – uncommitted changes present", including
  every P01–P04 headline file and every P05 rev2 spot file.
- Cause: `recover_load.m` uses `git status --porcelain`, which also counts **untracked** files.
  This audit demonstrates it. The rerun was made from a clean tree whose only change was the new
  untracked `audit/` folder, and `recover_load` still reported DIRTY (`m2_audit_rerun_log.txt`).
  For the P05 rev2 spots this also explains why the summary file says `dirty = 0` while each spot
  file says DIRTY: the run's own log and maps were already on disk.
- *Mitigation found by this audit:* re-simulating P01 null, P02 bail, P02 wrong station, P03 10 kN,
  P03 1000 kN and the crowd-parameter control with the current committed model reproduces the
  archives exactly: max relative difference in τ3_meas = 0, |Δq3| = 0, 1−R² to 7 significant
  figures. There is no evidence that the flag hid a model change.
- *Fix:* use `git status --porcelain --untracked-files=no` (or `git diff --quiet HEAD`) in
  `recover_load.m` and in the Test2 script.

### F6 — MEDIUM — `M2_README.md` is internally inconsistent and stale

- The "Results summary" for MS02P05 still says "Pilot spot-checks … Full 2D … map (q3 in
  [−45, +25] deg) frozen", while the Status block says CLOSED with the rev2 run. The rev2 map
  actually covers q3 ∈ [−60, +70]°; [−45, +25]° is the E2 overlay.
- MS02P08 says "Part B … planned for Simscape re-run". P08B rev2 was run on 2026-11-18 and
  passed G0–G5.
- MS02P06 says "provisional until noise-based weighting via P05 Map 3". The weighting run (F2)
  exists, but it is neither referenced nor reconciled.
- MS02P07 carries the sign problem from F1.
- `claims.md` row 211 says "M2 COMPLETE … All acceptance criteria passed on P05 and P08B rev2".
  That is true for P05 and P08B, but P06 (F2), P07 (F1) and Test2 (F3) are open.

### F7 — LOW — P04 numbers and wording

- Narrow 1−r at ω = 1.36 rad/s is **8.464e-05**; `claims.md` says 8.53e-05. At 0.314 it is
  8.07e-06, which matches. The "~10x" still holds (10.5x).
- The narrow trend over frequency is **not monotonic**. At ω = 0.5 rad/s, 1−r = 4.49e-07, which
  is 18x *more* collinear than at 0.314. "Narrow improves ~10x with frequency" should say that it
  compares the end points only.
- Verified: wide 1−r 0.1778 → 7.685e-04 (231x); r(load, grav) 0.47–0.54 wide against 0.99997
  narrow; rms(s_in)/rms(s_co) 18.08–18.99 narrow (claim 18.1–19.0).

### F8 — LOW — claims row 94 (P05 pilot) describes the trajectory wrongly

It says the pilots ran "at fixed q3 = 45 deg". The archives show q3 swept over 30–60° (45 ± 15°)
and d4 = bias ± 0.5 m.

### F9 — NOTE — What P08B rev2 actually exercises

The recomputed P08B mismatch bias (+21.897 / +21.320 kN) matches the stored values. A
**gravity-term-only** estimate, ΔMd·g·Δr/s, gives +21.94 / +21.28 kN, which is essentially all of
it. At these handle rates, the +10 % Izz part of the mismatch contributes almost nothing to the
Fy bias. P08B therefore tests static mass and COG errors, not inertia errors. This is not an
error, but it should be added to the row's LIMITS.

---

## Values verified (recomputed independently; match `claims.md` / README)

| Part | Claim | Recomputed |
|---|---|---|
| P01 | floor 2.00e-06 N m / 2.91e-10 N; rel 7.04e-13 / 6.46e-16 | 1.999550e-06 / 2.910383e-10; 7.037e-13 / 6.461e-16 |
| P02 | slope −1.000000, 1−R² 7.67e-24, max err/peak 2.7e-12 | −1.000000, 7.6735e-24, 2.7235e-12 |
| P03 | applied Fy = requested at 10–1000 kN, Fx = 0; abs err 1.9993–2.0014e-06; rel 2.723e-11 → 2.726e-13 | all match to the printed digit |
| Station | wide slope 1.378454, 1−R² 2.691764e-03; Bi band 1.334832, 2.998519e-05; ratio 89.77x | identical |
| Crowd filter | half-range 1.999507 m (A = 2), 0.999753 m (A = 1) | identical |
| P04 | correlations in `M2_04_sweep_*.mat`, 231x wide | identical (except F7) |
| P05 Part 2 | slope −1 on both channels at all 10 centres; crowd load 3.49 kN at q3 = 0, 66.0 kN at −40° | −1.000000000 both channels, all 10; 3.49 / 66.02 kN |
| P05 Part 1 | 2.82·g/2 = 13.83; 0.67 / 0.34 / 0.10 of the 45° value at −21 / −10 / −3° | 13.8274; 0.669 / 0.342 / 0.105 |
| P06 (archive) | κ 497.71 → 22.45 (π/10, s̄ = 10); 153.71 → 3.77 (1.36) | 497.71 → 22.45; 153.71 → 3.77 from the Simscape signals |
| P07 (archive) | +756.6 kg, +415,995, +7,294, −368 | reproduced exactly (reading and sign wrong, F1) |
| P08B rev2 | Fy bias +21.90 / +21.32 kN; control 0.0000 | +21.897 / +21.320; −0.000 |
| Re-simulation | archives reproducible | 6/6 cases bit-identical with the current model |

## Recommended record changes (not made by this audit)

1. `claims.md` P07 row and `M2_README.md` P07: replace "+144.5 % / +191.9 %" with the
   direct-identification result (Izz → −122,000 kg m², fv3 → −3,400; single trajectory).
2. `claims.md`: add a row for the P06 weighting run with status *Unsourced design point*, or
   withdraw it. Keep row 124 as the provisional headline.
3. `claims.md`: add a Test2 row with status *Consistency check, run from uncommitted code, not
   pre-registered*, citing the first FAIL run and the cause of the change once it is known.
4. Correct row 99 (9.71e-10 %), the P04 row (8.46e-05, non-monotonic) and row 94 (pilot
   trajectory).
5. Rewrite the `M2_README.md` results summary for P05, P06 and P08 to match the status block.
6. Move the P07/P08 generator scripts to `M2/scripts/` (or fix their headers), and make the
   dirty check ignore untracked files.
7. Change the M2 roadmap status (row 211) from COMPLETE to *closed with open items F1–F3* until
   items 1–3 are recorded.
