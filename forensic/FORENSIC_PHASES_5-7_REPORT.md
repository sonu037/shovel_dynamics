# Forensic audit M2–M6: Phases 5–7 (milestone audit, Test2 incident, parameter evolution)

Date: 2026-11-19. Object under audit: `main` at `202ce39`. Read-only: no code from the project
was executed. Labels: **FACT**, **ESTABLISHED** (root cause shown), **ROOT CAUSE NOT
ESTABLISHED**, **UNKNOWN**, **HYPOTHESIS**. This report builds on the Phases 0–2 and 3–4
reports, whose finding IDs (H1–H9) are reused here.

---

## Phase 6: Test2 incident report (failure → pass)

**Status: UNRESOLVED — NOT ACCEPTED AS VALIDATED EVIDENCE.**

| Item | Run 1 (FAIL) | Runs 2, 3, 4 (PASS) |
|---|---|---|
| Log | `Test2_calibration_log_20261118_215547.txt` (sha256 `2b85b98b…`) | `…_215909`, `…_220632`, `…_234814` |
| Script | `run_Test2_simscape_calibration.m`. **The version that ran is not recoverable**: the log records `887fb8b [DIRTY]`, and the script was untracked until `202ce39`. | Same; also untracked at run time |
| Input | `MS02P08B_simscape_20261118_130959.mat`, MD5 `5eaa1131…` (gate G1 PASS) | Same MD5 |
| Time base | G2 PASS: N = 1951, 30 Hz, 0–65 s | Identical |
| Regressor conditioning (E0 / E1 / combined) | 16.93 / 61.29 / 15.95 | 16.98 / 61.37 / 15.96 |
| Fit residual RMS (E0 / E1 / combined) | 4,401 / 3,269 / 3,887 | 10.96 / 7.13 / 9.25 |
| E0 identified values | Md −0.14 %, c +0.72 %, **Izz −17.75 %, fv3 +199.8 %, fc3 −144.9 %**, fv4 +8.5 %, fc4 −12.8 % | All within 0.04 % |
| Output `.mat` | Overwritten; only the last run's file exists (created 23:48:16 per its HDF5 header) | — |
| Error message | None: the run completed with a FAIL verdict | — |

What the evidence establishes:
1. **FACT.** Runs 2, 3 and 4 are numerically identical in every printed digit; only the timestamps
   differ. The passing code was therefore stable from 21:59 to 23:48, and the data never changed.
2. **FACT.** Between run 1 and run 2 the **regressor matrix changed**: its condition number changed
   in all three cases. A change confined to the target vector (load compensation, sign of `outF`,
   torque channel) cannot change `cond(Y)`. The change was in what builds the regressor:
   velocities, accelerations, the tanh friction columns, or the sample window.
3. **FACT.** In run 1 the errors concentrate in the **dynamic and friction columns** (Izz, fv3,
   fc3). The gravity-dominated parameters (Md, c) are nearly right. Residual RMS of
   3.3–4.4 kN m against about 10 N m after the change.
4. **HYPOTHESIS, not tested.** The pattern fits an acceleration or phase error in the regressor
   (for example a different derivative stencil or a misaligned `qdd`), or a different tanh ε.
   The current script uses a 4th-order central difference on 30 Hz velocity (`local_diff4`) and
   `eps_c = 0.001`. A discriminating offline test on the preserved data is listed under Phase 8;
   it has not been run.
5. **ROOT CAUSE NOT ESTABLISHED.** The failing code was never saved, and the change was made in
   3 min 22 s without any record.
6. Other facts: no spec was frozen before the run; the gates exist only in the script; the
   regression uses the known applied force; the plant and the regressor share structure; the
   report's "2N = 7" prints the parameter count (earlier M2 audit F3).

A related test with no incident: Test1 (M3 payload) has three logs (22:00:40, 22:06:52, 23:48:31),
all identical and all PASS, likewise run from `887fb8b [DIRTY]`.

---

## Phase 5: milestone-by-milestone scientific audit

### M2: external-load recovery and identifiability

The earlier M2 audit (`audit/M2/M2_AUDIT_FINDINGS.md`, on branch `claude/m2-audit-findings-305062`)
recomputed every M2 headline from raw signals and re-simulated 6 cases bit-identically. Phases 3–4
add the following.

| Item asked for | Result |
|---|---|
| P02 load-recovery reproduction | The archive changed once (08-25), from a reconstructed to a logged force (H8, ESTABLISHED). The current archive re-simulates bit-identically. **Reproduced.** |
| P04 frequency-sweep conclusions | Correlations recomputed exactly. Two corrections are needed: 1−r at 1.36 rad/s is 8.46e-05 (not 8.53e-05), and the narrow trend is non-monotonic. The two summary files have date-only provenance. |
| P05 pilot and q3 range | The pilots swept q3 over 30–60°, not a fixed 45°. Run on 11-09 with HEAD at `460d872` + DIRTY; the model differed from `main` only in its model workspace, and the trajectory was π/10 (verified, Phase 4). P05 rev2 has full provenance. |
| P06 22x at s̄ = 10 m | Recomputed from the Simscape archive (497.71 → 22.45). The archive `M2_formal_svd_summary.mat` has **no provenance** (tier 4). |
| L_n = 2.80 m provenance | A hard-coded constant with no source. Its result file was written by the Python port at 23:47:54 under a literal date of 22:55:00 (H3). |
| P07 (+0.10 m geometry error; negative Izz and fv3) | The archived values are a projection of the model error, not an identification. A direct identification gives Izz −122,381 and fv3 −3,394. The archive has **no provenance**, its generator is in `M3/m2_audit_archive/`, and it was run on one trajectory. *This is a deliberately perturbed model, not the baseline machine.* |
| P08A 9.71e-10 % | Recomputed from raw signals. The generator only copies stored values. No provenance. |
| P08B gravity-term bias | Recomputed: +21.897 / +21.320 kN; a gravity-term-only estimate gives +21.94 / +21.28. Full provenance. |
| Test2 | UNRESOLVED (Phase 6). |

**M2 status:**
- **Load recovery** (P01–P05, P08B) is verified and reproducible in simulation. It is noise-free
  and motion-prescribed, with one force station and Machine A parameters.
- **Identifiability** (P06) is a provisional analysis whose archive has no provenance.
- **P07** must be corrected.
- **Test2** is unresolved.

### M3: momentum observer

| Check | Result |
|---|---|
| Derivation | Independently re-derived: p = D·q̇, ṗ = τ + Q − G − F + Cᵀq̇, with (Cᵀq̇)₁ = 0 and (Cᵀq̇)₂ = Md·r·q̇₃². `m3_observer_30Hz.m` implements exactly this (`CT_k = [0; Md r q3d²]`). **Matches.** |
| Branch B discretisation | z' = −kO·z + u with u = h + kO·p, exact first-order hold. I derived β1 = (1 − (1−φ)/(kO·Ts))/kO and β0 = (1−φ)/kO − β1, matching the code. Before `fc749e2` the M4 copies used an inconsistent ZOH-type form, so the `fc749e2` change (H6) moved them **toward** the correct form. |
| What Branch B estimates | `h_B` excludes Coulomb friction, so `tau_hat_B` estimates Q − F_c: friction is lumped into the "load". The KF uses `h_A` (Coulomb removed) and estimates Q. Both the reports and the claims must say which one a number refers to. |
| KF-GMO | 3-state [p, τ, τ̇] random-jerk model, measurement p, trapezoidal input. R = (D·0.003)² corresponds to 3 mrad/s speed noise. Tuning is hard-coded. |
| **Implementation consistency (new)** | There is no single observer implementation. It exists in `m3_observer_30Hz.m`, `build_M3_DiscreteObserver_30Hz.m`, five M4 MATLAB scripts, the Python ports, and M5's `electromechanical_gmo.m`. **The tuning differs:** τ̇ process noise is (1.5e6·Ts)² in M3, P01 and P01-py, but **(5e4·Ts)², 30× smaller, in M4 P02 and P05**. Coulomb ε is 3e-4 in M3 and 1e-4 in all M4 scripts. M4 P02 and P05 conclusions about "KF-GMO" (e.g. "a causal Butterworth beats KF-GMO") therefore refer to a differently tuned filter from M3's. |
| Validation against known loads | MS03-IND1 runs `m3_observer_30Hz.m` on independently integrated Simscape data (P08B), with full provenance; the earlier session recomputed it. The older M3 archive `M3_discrete_30Hz_verification.mat` was overwritten in `fc749e2`, has **no provenance**, and was synthesised from the observer's own equations (a code check). |

**M3 status:** derivation and the `m3_observer_30Hz.m` implementation are **correct**. Validated on
Simscape-integrated, noise-free data (MS03-IND1). Not validated on noise, quantisation or field data.

### M4: noise robustness

| Check | Result |
|---|---|
| Seeds | MATLAB: P02 `rng(20261110)`, P03 `rng(42)`, P04 `rng(104)`, P05 `rng(2026)`, all `twister`. Python ports: `np.random.default_rng(42)` (PCG64), a different generator, so a Python port cannot reproduce a MATLAB random sequence. P01 has no randomness, and its Python port reproduces MATLAB to 1.6e-13. |
| Repeated trials | P03: 100 Monte Carlo runs. P02, P05, P06 and MS04-IND1: **one realisation per condition**. Robustness conclusions from those are single-sample statements. |
| Noise levels | P02, P03 (MATLAB) and P05 scale noise as a percentage of each signal's spread, on velocity, torque and (P03) position. As `claims.md` already notes for P03, the scale is far above realistic encoder noise. MS04-IND1 uses physical models (3 mrad/s, 1 % torque, 12-bit), but those levels are assumed, not measured. |
| Which code produced the archives | P02, P05 and MS04-IND1: MATLAB. P01, P03, P04, P05-lead and P06: Python at 23:47 with literal dates (H3, H4). |
| Comparable experiments | P03 and P06 now archive **different experiments** from the ones the claims describe (H1, H2). P02 and P05 used a KF tuned 30× differently from M3 (above). |

**M4 status:**
- **MS04-IND1** is traceable and recomputed; it is single-realisation, with assumed noise levels.
- **P01–P06** are model-matched code checks with mixed and partly broken provenance. **P03 and P06
  do not currently support the claims** (H1, H2).

### M5: two different implementations, kept separate

| | M5-A: adaptive innovation-gated observer | M5-B: electromechanical model |
|---|---|---|
| First appears | `2053bd1`, 2026-11-13 ("feat(M1C/M5): … resolve MS04P06 boulder impact phase lag") | `d5d4c7a` … `1277cd8`, 2026-11-16 (the `M5/` folder) |
| Files | **No M5 file.** The code lives in `M4/scripts/run_MS04P06_HeldOutValidation.m`, `local_run_kfgmo(…, use_adaptive, gamma_adapt = 50, chi2_th = 3.0)`, and its Python port | `motor_foc_wk20.m`, `drivetrain_transmission.m`, `electromechanical_gmo.m`, `run_MS05_Verification_Suite.m`, `generate_paper2_figures.m`, `MS05_SPECIFICATION.md` |
| Question addressed | Can an innovation-based adaptive Q in the KF-GMO remove step lag on impact loads? | Can motor currents be mapped through FOC, gearing and efficiency to joint torque, and can an extended (Spong) momentum observer use it? |
| Gating active? | **Yes**: Q is scaled by the innovation statistic | **No**: `nis_val` is computed and logged only (the file's own 2026-11-18 audit comment says the same) |
| Relationship | — | M5-B *re-describes* gating as its "Layer 4" but does not implement it and does not call M5-A. It **supplements, not replaces** M5-A. They are two separate pieces of work under one milestone name. |
| Current headline numbers | Only in the M4 P06 archive, which is now Python and stale versus the claims (H1) | MS05P01–P04 archives have no provenance (tier 4) |

M5-B scientific checks:
- **Electrical-to-mechanical mapping.** It is not validated against any motor data: the comment in
  `electromechanical_gmo.m` itself says no motor data enters and the test is model-matched. The
  previous audit (`7f3e81a`, claims row 176) recorded that the motor model draws about 1,010 A per
  motor at rated torque against a 628 A nameplate. I did not re-derive that figure.
- **Observer sign.** M5-B reports `K_O·(z − p)` while M3 reports `kO·(p − z)`. The test torque is
  synthesised as `tau_joint = tau_unloaded + tau_L`, so the sign is consistent inside M5-B, but the
  load convention is the opposite of M2/M3 (where τ_act = τ_model − Q). Comparing M5-B numbers
  with M3 numbers needs a sign flip.
- **Case 3 "boulder impact ≤ 33.3 ms".** This is a consequence of the gain, not of gating. With
  kO = 20 s⁻¹ at 30 Hz, a step reaches 1 − e^(−2/3) = 48.7 % in one frame, and the test passes at
  45 % in one frame. Gating is inactive.
- **Gear ratios.** Inconsistent with M4 (Phase 7).

**M5 status:**
- **M5-A** is an M4-internal experiment whose current numbers do not match the claims.
- **M5-B** is a model draft, already frozen by decision (`7f3e81a`, option A). It is not validated,
  and its gating feature is absent.

### M6: four-degree-of-freedom extension

| Check | Result |
|---|---|
| Forward simulation | **None.** No script integrates the 4-DOF equations; there is no `ode*` call on them. The only `sim()` is a 1-second Simscape run in Case 1, whose `simlog` is used only to print joint names. |
| Case 1 (Simscape closure) | The analytic torque compared with itself (H5, ESTABLISHED). |
| Case 4 (36 t payload, "< 1.5 % error") | **Guaranteed by construction.** "Measured" = true × (1 + 0.005·randn) and true × (1 + 0.008·randn); the estimate divides by the same formula, so the error equals the injected noise. The loaded COG offset (−0.78 m) is hard-coded. |
| Cases 2–3 | Analytic evaluations of the model's own formulas (Coriolis decoupling; rope bounce with a synthetic sine). The previous audit (`7f3e81a`) recorded the rope-force mapping error and the stiffness inconsistency (`claims.md` lines 199–200 on `main`, "M6 rope generalized forces" and "M6 rope stiffness and bounce mode"). Not re-derived here. |
| Archives | MS06P01–P04 have no provenance (tier 4). Test10 is Python with a literal date (H3). |

**M6 status:** **a developed model, not a validated extension.** Already frozen as a model draft
(`7f3e81a`). No result in M6 compares the model with data it did not generate.

---

## Phase 7: parameter evolution M1–M6

Full extraction: `forensic/phase7/phase7_code_literals.csv` (every literal assignment of a physical
parameter in M1–M6 code at `main`). Archive-stored values per version are in
`phase3_4/flat_versions.csv`.

### 7.1 Machine A (P&H 2100BL, the M1 baseline)

| Parameter | Unit | M1 `shovel_params.m` | M2 archives (`R.params`, P08B `truth`) | M3 | M4 (MATLAB and Python) | Category | Changed? |
|---|---|---|---|---|---|---|---|
| Md | kg | 54,300 | 54,300 | 54,300 | 54,300 | Identified (M1) | **Never** (since `67680e6`) |
| Izz | kg m² | 287,900 | 287,900 | 287,900 | 287,900 | Identified | Never |
| c = x_ref − L_COG | m | −1.32 | −1.32 | −1.32 | −1.32 | Identified / geometry | Never |
| fv3 | N m s/rad | 3,800 | 3,800 | 3,800 | 3,800 | Identified | Never |
| fc3 | N m | 340 | 340 (P08B plant) | 340 | 340 | Literature / assumed | Value never changed; **wired into the M1C plant only on 11-16** |
| fv4 | N s/m | 1,473 | 1,473 | 1,473 | 1,473 | Identified | Never |
| fc4 | N | 480 | 480 (P08B plant) | 480 | 480 | Literature / assumed | Value never changed; wired 11-11 to 11-13 |
| g | m/s² | 9.80665 | 9.80665 | 9.80665 | 9.80665 | Constant | Never |
| Coulomb ε (rev / pris) | rad/s, m/s | Not in the file. The M1C model uses 3e-4 / 2e-3 | P07: 3e-4 / 1e-3; P08B and Test2: 1e-3 / 1e-3 | 3e-4 / 3e-4 (`PM3`), 3e-4 / 1e-3 (`m3_observer_suite`) | **1e-4 / 1e-4** | **Numerical choice, inconsistent** | Varies by script; never one value |

**Conclusion (FACT):** the Machine A physical parameter **values** were not altered anywhere in
M2–M6. What changed is:
- the **plant model**: M1C Coulomb wiring, the Coulomb axis X→Z, the solver, and the converter
  filters (H7);
- the **Coulomb regularisation ε**, which is not one parameter but at least four different values
  across scripts.

**Deliberately perturbed sets (kept apart from the baseline):**
- **P07:** +2/5/10 % Md, +10/56 % Izz, c + 0.10 m, +50 % viscous, Coulomb on, and a combined case.
- **P08B mismatch:** Md 57,015 (+5 %), Izz 316,690 (+10 %), c −1.27 (+0.05 m).
- **MS03-IND1 / MS04-IND1 "wrong parameters":** the same set as P08B.

### 7.2 Machine B (TZ WK-20)

| Parameter | Unit | `shovel_params_wk20.m` (all 4 versions) | M4 P06 MATLAB (`PB`) | **M4 P06 Python (`PB`, current archive)** | M6 | Category |
|---|---|---|---|---|---|---|
| Md | kg | 56,500 | 56,500 | 56,500 | 56,500 empty; 92,500 loaded | ESTIMATE (scaled from Machine A) |
| Izz | kg m² | 305,000 | 305,000 | **310,000** | — | ESTIMATE |
| c | m | −1.32 (x_ref 1.50 − L_COG 2.82) | −1.32 | **−1.35** | −1.32 empty; −0.78 loaded, hard-coded | ESTIMATE (Machine A geometry assumed) |
| fv3 | N m s/rad | 4,100 | 4,100 | **4,200** | — | ESTIMATE |
| fc3 / fv4 / fc4 | | 380 / 1,600 / 520 | same | same | — | ESTIMATE |
| ε | | 3e-4 / 3e-4 | 1e-4 / 1e-4 | 1e-4 / 1e-4 | — | Numerical |

`shovel_params_wk20.m` changed in 4 commits. **No dynamic value changed:**
- `cdb6b2e`: created.
- `eeb29b0`: motor nameplates, gearing and drivetrain added.
- `2dd61f7`, `4a2ecca`: comments and source tags only.

The values **Izz 310,000, c −1.35 and fv3 4,200 appear only in the Python P06 port** (added in
`202ce39`). They have no source in the repository, and they differ from both the parameter file
and the MATLAB P06 script. Results affected: the current M4 P06 Machine B numbers (H1).

### 7.3 Drive and transmission (Machine B)

| Quantity | M4 (P01, P02, P05; MATLAB and Python) | M5 / `shovel_params_wk20.m` (`eeb29b0`) | Consistent? |
|---|---|---|---|
| Saddle motor-to-joint ratio | `N_gear_3_motor = 240` rad/rad, no source | Hoist: G_hoist 32.4, R_drum 0.985 m, 2 falls (bail-rope path, not a direct saddle ratio) | Not comparable without the hoist geometry. 240 is unsourced (claims row 158 already says so). |
| Crowd motor-to-joint ratio | `N_gear_4_motor = 109.27` rad/m, no source | G_crowd / R_pinion = 48.6 / 0.340 = **142.9 rad/m** ("Table II prior") | **No: 31 % apart** |
| Efficiency | — | η_mot 0.93, η_gen 0.90 (Verstraten 2016) | Literature |
| Motor rated current | — | 628 A (nameplate, `eeb29b0`) | The model draws about 1,010 A (claims row 176, previous audit) |

### 7.4 Category key

| Category | Parameters |
|---|---|
| Physical baseline | Machine A values above |
| Identified | Md, Izz, c, fv3, fv4 (M1 Stage 1) |
| Literature / assumed | fc3, fc4, η, Machine B geometry |
| Deliberately perturbed | P07 cases; P08B / IND1 mismatch set |
| Estimated (scaled) | all Machine B dynamic values |
| Numerical | ε (Coulomb smoothing), KF Q and R, kO = 20 s⁻¹ |
| Test-specific | 100 kN at 1/9 Hz, trajectory amplitudes, noise levels |
| Unsourced | Machine B Izz 310,000, c −1.35, fv3 4,200 (Python P06); gear ratios 240 and 109.27 |

---

## Proposed next stage

**Phase 8** is the reproducibility protocol. It is design only; nothing executes until you
approve it. It will specify, per result:
- the commit;
- the inputs and their hashes;
- the parameter snapshot;
- the solver, seed, command, expected values and tolerances;
- a separate output folder per run (`results/reproducibility/<stamp>_<id>/`) in a **separate copy**
  of the repository.

Priority runs:
1. **The Python batch (H3).** Run each committed `.py` and compare with the current archives
   byte for byte. That establishes whether the committed code produced them.
2. **The M4 drivers (H4).** Run the MATLAB P01–P06 scripts from `main` into the copy and compare
   with each Git version of the archives.
3. **M4 P06 (H1).** Run MATLAB P06 with the parameter-file Machine B set and Python P06 with each
   parameter set swapped in one at a time, to separate the causes of 0.994 → 0.753.
4. **Test2 discriminating test (offline, preserved data).** Rebuild the regressor with alternative
   derivative stencils and ε values and see which reproduces run 1's cond = 16.93 and Izz −17.75 %.
   This could identify the pre-change code, but only as a hypothesis test.

**Phase 9** (A–E classification of every result) and **Phase 10** (the 10 deliverables) follow.
