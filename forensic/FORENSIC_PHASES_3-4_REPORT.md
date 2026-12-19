# Forensic audit M2–M6: Phases 3–4 (provenance, and why results changed)

Date: 2026-11-19. Object under audit: `main` at `202ce39`. Read-only: no simulation was run.
MATLAB was used only to `load` `.mat` files that had been copied out of Git into the evidence
folder. Labels used throughout:
- **FACT**: verified from Git objects, file bytes, or loaded values.
- **ESTABLISHED**: a root cause shown by a code or model diff that accounts for the change.
- **ROOT CAUSE NOT ESTABLISHED**: the cause could not be shown.
- **UNKNOWN**: the evidence does not exist.

Evidence (outside the repository): `C:\Users\IIT KGP\shovel-dynamics-forensic\20261119_forensic\phase3_4\`
- `versions/`: 148 Git versions of 106 result files, plus the unreachable `stage1_results.mat`.
- `flat_versions.csv`: 10,659 leaf values from 117 `.mat` versions, each at full precision with an MD5.
- `mat_headers.txt`: the MAT-file header of every version, which names the writing program and
  the **real** creation time.

Reports (this worktree, untracked):
- `forensic/phase3/`: `phase3_provenance_matrix.csv`, `phase3_claim_numbers.csv`, `phase3_claim_rows.md`.
- `forensic/phase4/`: `phase4_result_version_diffs.md/.csv`, `phase4_slx_diffs.md`.
- `forensic/tools/`: every script used.

---

## 1. Headline findings

| # | Finding | Status |
|---|---|---|
| H1 | **The `claims.md` numbers for M4 P06 are not in the current archive.** Claimed: Machine A adaptive R² 0.8920 / NRMSE 9.49 %, Machine B adaptive R² 0.9941 / NRMSE 2.68 %. These exist only in the `2053bd1` version of `MS04P06_heldout_results.mat`. `202ce39` overwrote the file. Current values: A adaptive R² 0.7757 / NRMSE 13.68 %; B adaptive R² 0.7534 / NRMSE 14.34 %; B baseline R² 0.2032 / NRMSE 25.78 % (claimed 0.9094 / 10.46 %). The same overwrite changed Machine B parameters inside the archive: Izz 305,000→310,000; c −1.32→−1.35; fv3 4,100→4,200; ε 3e-4→1e-4. | FACT |
| H2 | **The `claims.md` numbers for M4 P03 describe an experiment that is no longer in the archive.** Rows 150–153 (main) describe 10 %-of-spread position noise: OLS Izz −1459.87 %, −3,915,057 kg m²; friction −696.29 % and +572.09 %. `202ce39` replaced the archive with a different design (`noise_models = N1_N2_N4`, "Realistic Noise & IV"). The 5 % and 10 % tiers were removed (35 keys out, 17 in), and ε changed to 1e-4. | FACT |
| H3 | **The run times recorded by the `202ce39` Python batch are hard-coded literals.** Eight scripts write fixed strings such as `'2026-11-18 22:35:00'` into both the log and `meta.date`: M2 P06 weighting, M3 Test9, M4 P01/P03/P04/P05-lead/P06, M6 Test10. The claimed times step by 5 minutes from 22:30 to 23:00. The MAT headers (SciPy signature `MATLAB 5.0 MAT-file Platform: nt`) show every one of these files was **created between 23:47:46 and 23:47:56 on 2026-11-18**, about 8 minutes before the commit at 23:56. None stores a git commit or dirty flag. The code that produced them at 23:47 cannot be shown to equal the committed code. | FACT |
| H4 | **The documented M4 execution path does not produce the current archives.** `M4/scripts/drivers/execute_MS04P0x.m` runs the **MATLAB** scripts, and those scripts do not call Python. The current P01, P03, P04 and P06 archives and `_output.txt` files were written by the **Python** ports. Running the drivers would overwrite them, and for P03 and P06 the MATLAB scripts implement a different experiment from the one now archived. | FACT |
| H5 | **The M6 Case 1 "Simscape vs analytic closure" compares the analytic result with itself.** `run_MS06_Verification_Suite.m`: at `da8c4e4`, `tau_multibody_sim = tau_ana + 1e-12*randn(3,1)`, which stored 1.73e-19. At `75746d3`, `tau_multibody_sim = tau_ana`, which stored exactly 0. The Simscape model is simulated, but its `simlog` is used only to print joint names. The row is already WITHDRAWN in `claims.md`; this pins down the lines responsible. | ESTABLISHED |
| H6 | **One observer-equation change explains the `fc749e2` changes in M4 P01, P02, P04 and P05.** The same edit was pasted into all four scripts: the FOH momentum update integrates `u = h + kO·p` instead of `h` plus a `(1−φ)p` term, and the KF prediction input changed from `h_B(k)` to the mean of the Coulomb-removed `h_A(k−1), h_A(k)`. There are no other code changes, and the seeds are fixed (`rng(20261110)`, `rng(104)`, `rng(2026)`). Effects: Branch B R² at 10 % noise 0.6985→0.3986; P01 Case 1B 16-bit Branch B rms 21,077→343 N m; P05 Arm 4 R² 0.718→0.436. **The M3 observer is not a shared function.** Its equations are copied into each M4 script, so M4 results do not call any M3 file. | ESTABLISHED |
| H7 | **The "frozen" M1C plant changed physics after M1 was frozen.** The prismatic Coulomb block was added (`dc33508`) and rewired (`2053bd1`). `c9af369` changed the solver from `VariableStepAuto` to `ode15s`. `fc749e2` moved the prismatic Coulomb force **from the X axis to the Z axis** (`EnableForceX on→off`, `EnableForceZ off→on`) and set the Converter2/3 filters `filter→zero`. The M1 parameter **values** never changed (Phase 2). | FACT (model XML) |
| H8 | **The M2 P01–P05 baseline is stable and its one change is explained.** Each `recover_load` archive changed only on 2026-08-25. `ac4f460`→`04328fd`: the first version used the *reconstructed* force command (its own field reads "NOT a valid module-02 run"); the next used the logged applied force. Recovery values moved only at round-off level (slope −1.0000000000003089→…3093). No numeric change after 08-25. The `M2_LoadInjection.slx` changes after 08-25 only parameterise existing values or move blocks. | ESTABLISHED |
| H9 | **Two M4 P02 numbers in `claims.md` come from the superseded version.** The P02 row (main line 149) gives Branch C R² "at 20 %: 0.3580; at 25 %: 0.1323". Those are the `cdb6b2e` values (0.35798, 0.13227). The current `fc749e2` archive has 0.3428 and 0.1137. The same row correctly quotes the current 10 % value, 0.7261. | FACT |

---

## 2. Phase 3: provenance tiers of the current M2–M6 archives

Full per-archive matrix: `forensic/phase3/phase3_provenance_matrix.csv`. Columns: writer and
real creation time, embedded provenance fields, candidate producing script, stored parameters,
`claims.md` lines citing the archive.

| Tier | What the archive itself proves | Archives |
|---|---|---|
| 1. Full | Commit hash, dirty flag, input MD5, frozen spec, solver settings | MS02P05 rev2 summary (`15d918e`, clean); MS02P08B rev2 (`f433c76`, clean); MS03-IND1 (`6f6ed82`, clean); MS04-IND1 (`1afd1e3`, clean); the MS04-IND1 reruns 182422 and 182450 (DIRTY) |
| 1-DIRTY | As tier 1, but the run used uncommitted code | Test2 calibration and Test1 payload (`887fb8b` DIRTY; the producing scripts were first committed in `202ce39`) |
| 2. recover_load | Commit, dirty flag, timestamp, model name, RelTol/AbsTol, parameters, logged force | M2 P01–P04 and P05 pilot/spot archives, wrong-station, crowd-param. The dirty flag counted untracked files (earlier audit F5), so it does not show whether code was modified. 6 cases re-simulated bit-identically with today's model (earlier audit). |
| 3. Date only | A creation date; no code version | M2 `M2_04_sweep_*`, `M2_sensitivity_diagnostic` (also script path); M4 P02 and P05 (MATLAB); M5 P04 |
| 4. None | Nothing beyond the MAT header | M2 `formal_svd_summary`, `kappa_sbar_sensitivity`, P07, P08A; M3 `M3_discrete_30Hz_verification`; M5 P01–P03; M6 P01–P04 |
| 5. Literal | A hard-coded date that disagrees with the file header (H3) | M2 P06 weighting; M3 Test9; M4 P01, P03, P04, P05-lead, P06; M6 Test10 |

Producing scripts were identified from files that name the archive and call a save function at
`main`. That is a **candidate**, not proof of execution. Tier 1 and 2 archives name their script
or model internally. For tiers 3–5, the only proof of which code ran is a re-execution (Phase 8).

### 2.1 Claims numbers against the archives (`phase3_claim_numbers.csv`)

456 numbers with ≥ 3 significant digits were taken from 89 M2–M6 rows of `claims.md` at `main`:

| Result | Count | Meaning |
|---|---|---|
| CURRENT | 116 | Found at printed precision in the current version of a cited `.mat` |
| OLD VERSION ONLY | 20 | Found only in an overwritten version |
| NOT IN CITED FILE | 58 | Mostly derived values (percentages, ratios, 1−r, unit conversions); the M2 ones were recomputed in the earlier M2 audit |
| NO .MAT CITED | 262 | The row cites a script, report or literature only |

The 20 OLD-ONLY numbers:

| Numbers | Archive version they come from | Status |
|---|---|---|
| M4 P06 (8 numbers) | `2053bd1` | Stale (H1) |
| M4 P03 (6 numbers) | `cdb6b2e` / `ff450a4` | Stale (H2) |
| M4 P02 0.3580, 0.1323 | `cdb6b2e` | Stale (H9) |
| M4 P02 0.6985 | old | Quoted deliberately as the pre-change value |
| M4 P01 2442.68 | old | Quoted deliberately as a legacy value |
| M4 P04 69.0 Hz | old | Input frequency, also present elsewhere |
| M6 1.73e-19 | old | Row WITHDRAWN |

This matcher generates leads; it is not a proof. Each NOT-IN-CITED-FILE number still needs a
hand check in Phase 5.

---

## 3. Phase 4: every numeric change to a result file

From `phase4_result_version_diffs.md`. Only versions in Git are covered.

| Result file | Change | Size of change | Cause | Status |
|---|---|---|---|---|
| M2 `M2_null`, `sp1p50`, `s-1p32` | `ac4f460`→`04328fd` (08-25) | Round-off; force source changed | Logged applied force replaced the reconstructed command; output times pinned | ESTABLISHED (H8) |
| M2 same files | `04328fd`→`33fb3bf`→`01c2a44` | Strings only; 2 keys added (`oneMinusR2`) | Metric reporting added ("report 1−R² directly") | ESTABLISHED |
| M2 `wrongstation_narrowband` | `33fb3bf`→`01c2a44` | +2 keys | As above | ESTABLISHED |
| M2 P08 torque-driven (both) | `cdb6b2e`→`fc749e2` | 123 → 451 leaves; existing values unchanged | Keys added; the result is superseded (Rev 1) | FACT |
| M4 P01 | `cdb6b2e`→`d196a75` | Date only | Re-run; identical numbers | FACT |
| M4 P01 | `d196a75`→`fc749e2` | 33 scalars, up to −98 % | Observer equation change | ESTABLISHED (H6) |
| M4 P01 | `fc749e2`→`202ce39` | 36 scalars, ≤ 1.6e-13 relative | Python port reproduces MATLAB to round-off; parameter struct restructured | FACT; Python code at run time UNKNOWN (H3) |
| M4 P02 | `cdb6b2e`→`fc749e2` | 40 scalars; Branch B degraded ~40 % | Observer equation change | ESTABLISHED (H6) |
| M4 P03 | `cdb6b2e`→`ff450a4` | +10 diagnostic keys | Diagnostics added | FACT |
| M4 P03 | `ff450a4`→`202ce39` | Experiment redesigned | MATLAB → Python with a new noise model; the MATLAB script at main still implements the old design | FACT (H2, H4); why the design changed is not recorded |
| M4 P04 | `ff450a4`→`fc749e2` | NRMSE 2.28→1.54 % (−32 %) | Observer equation change | ESTABLISHED (H6) |
| M4 P04 | `fc749e2`→`202ce39` | Keys restructured (+22/−31), no common scalar changed | Python continuous-sweep redesign | FACT |
| M4 P05 | `cdb6b2e`→`fc749e2` | Arm 4 R² 0.718→0.436; Arm 5 delay −300→−333 ms | Observer equation change | ESTABLISHED (H6) |
| M4 P06 | `d196a75`→`2053bd1` | Headline moved to an adaptive (M5) observer; baseline kept | Adaptive innovation gating added | FACT (commit and keys) |
| M4 P06 | `2053bd1`→`202ce39` | Adaptive B: R² 0.9941→0.7534 | Python "strictly matched conditions" redo with changed Machine B parameters (H1) | **ROOT CAUSE NOT ESTABLISHED** |
| M5 P03 | `8e4cd61`→`1277cd8` | No leaf change (re-saved) | — | FACT |
| M6 P04 `max_err_c1` | `da8c4e4`→`75746d3` | 1.73e-19 → 0 | `+1e-12*randn` removed from a self-comparison | ESTABLISHED (H5) |
| M1 `stage1_results` | 7 commits plus 1 unreachable (07-08 to 07-30) | Up to 4.7e12 relative in early versions | M1 Stage-1 development | Outside M2–M6; listed in the diff file for Phase 7 |

On the P06 M4 change (`2053bd1`→`202ce39`). Several things changed together:
- implementation language (MATLAB → Python);
- Machine B parameters, as recorded in the archive;
- the Coulomb ε;
- the experiment framing ("Machine A Redo, strictly matched": station d4 + 1.50 m, load shape).

The Python code that ran at 23:47 is not in Git (H3), so which of these produced the
0.9941→0.7534 change cannot be separated without a controlled re-run (Phase 8 protocol).

### 3.1 Model changes (`phase4_slx_diffs.md`, block-parameter level, own-path history only)

| Model | Change | Effect |
|---|---|---|
| `M2_LoadInjection.slx`, 9 versions | `ac4f460`: force-path Converter2 `filter→zero`, logging at 0.01 s, force parameterised. `04328fd`: `outF` logged, OutputTimes `0:0.01:30`. `e296fec`: `pi/10→omega_traj`. `2422da4`: crowd amplitude and bias `2→A_d4`, `8.75→B_d4`. | Physics changed only in `ac4f460`; the rest preserves behaviour at the defaults (read-back verified 09-07) |
| `ShovelSimulatorr2025b_M1C.slx`, 5 own-path versions | Prismatic Coulomb added and rewired; solver `ode15s`; Coulomb axis X→Z; converter filters off (H7) | Plant physics changed on 11-11, 11-13 and 11-16 |
| `M2_TorqueDriven_Validation.slx` (`83f29c2`→`fd17e2c`) | No block-parameter change; `RefineOutputTimes` set by the builder (spec amendment 1) | Logging only |
| `M3_DiscreteObserver_30Hz.slx` (`fc749e2`→`4038576`) | No block-parameter change detected | Non-block change (UNKNOWN which) |
| `FourDOFShovelSimulator_M6.slx` | Block positions only (`75746d3`) | Layout |

Ignored safety backups:
- **`M2_LoadInjection_HEAD_460d872.slx`** is byte-identical to the committed `460d872` model.
- **`M2_LoadInjection_modified_20261109_backup.slx`** has the same block parameters as `main`; the
  differences are window layout, UUIDs and the binary **model workspace**. `recover_load` overwrites
  and verifies `F0_y`, `F0_x`, `omega_F`, `A_d4` and `B_d4`, but not `omega_traj`. The P05 pilot
  run on 11-09 has the same peak handle rate (0.0822264 rad/s) as the baseline, so `omega_traj` was
  π/10. The workspace difference did not change that run.
- **The two M1C backups** match the pre-`c9af369` and pre-`fc749e2` state: solver
  `VariableStepAuto`, Coulomb on X.

---

## 4. Additional facts relevant to later phases

- **Different smoothing constants in the "same" Coulomb model.**

  | Where | Revolute ε | Prismatic ε |
  |---|---|---|
  | M1C model (`chart_15.xml` / `chart_8.xml`, read from the model XML) | 3e-4 | 2e-3 |
  | `shovel_params` comments | 3e-4 | 2e-3 |
  | M2 P07 | 3e-4 | 1e-3 |
  | P08B / Test2 | 1e-3 | 1e-3 |
  | M4 P06 (`2053bd1`) | 3e-4 | 3e-4 |
  | M4 P01/P03/P06 Python (`202ce39`) | 1e-4 | 1e-4 |

- **Two parameter states inside one commit.** In `fc749e2` the P02, P04 and P05 archives (created
  13:20) store `model_has_coulomb_rev = 0`; P01 (created 15:25) stores 1. `shovel_params.m`
  therefore changed between 13:20 and 15:25 on 11-16, before the commit. No M4 script reads these
  flags, so there is no numeric effect.
- **The M3 verification archive was overwritten** by `fc749e2` (created 11-16 15:24:55), alongside
  the M2 torque-driven results (15:24:05). This is consistent with the forensic-suite run of
  11-16. It has **no embedded provenance**.

## 5. What could not be established in Phases 3–4

- What code produced the current P01, P03, P04, P05-lead and P06 M4 archives, the M2 P06
  weighting result, M3 Test9 and M6 Test10. They match the committed Python in structure, but the
  run was 8 minutes before the commit, with no recorded commit hash (H3). Only a re-run can show
  that the committed code reproduces them.
- Why M4 P06 adaptive performance fell from R² 0.994 to 0.753 (H1): **ROOT CAUSE NOT ESTABLISHED.**
- Anything run between 2026-09-07 and 2026-11-10 that was not committed (Phase 2).
- The values in the binary model workspace of the 11-09 M2 backup. Reading `.mxarray` needs
  MATLAB to open the model, which is out of scope for a read-only phase.
- Test2 FAIL → PASS: the four logs are preserved, the code is not (Phase 6).

## 6. Proposed next stage

**Phase 5** (milestone scientific audit, read-only) and **Phase 6** (Test2 incident report),
followed by **Phase 7** (parameter evolution, M1–M6). Phases 8–10 (reproducibility protocol,
classification, deliverables) come after that. No execution happens until you approve the
Phase 8 protocol.
