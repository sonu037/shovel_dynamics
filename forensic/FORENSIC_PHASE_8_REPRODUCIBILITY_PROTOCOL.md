# Forensic audit M2–M6: Phase 8 reproducibility protocol

Date: 2026-11-19. **Status: DESIGNED, NOT EXECUTED.** Nothing below runs until you approve it.
Approval can cover the whole protocol, a priority tier, or individual run IDs.

Files:
- `forensic/phase8/run_catalogue.csv`: 34 runs (A01–A10, B01–B06, C01–C02, D01–D04, E01–E09,
  F01–F03) with commit, command, settings source, reference,
  expected headline values, tolerance and seed policy.
- `forensic/phase8/input_hashes_main.csv`: SHA-256 and MD5 of the key inputs at `main`.
- `forensic/phase8/harness/`:
  - `setup_sandbox.ps1`: clone from the preserved bundle, outside MATLAB Drive, with no remote.
  - `check_original_unchanged.ps1`: the before/after guard on the original repository.
  - `repro_run.m`: one controlled run, writing the manifest, outputs, references and diffs.
  - `compare_to_reference.m`: leaf-by-leaf comparison that names the earliest diverging stage.
  - `test2_discriminator.m`: run C02.
  - `make_p06_variants.py`: run E08.

  The harness has not been run. Exception: `make_p06_variants.py` was dry-run into my scratch
  folder to check its substitutions. It only reads and writes text; no experiment ran. The output is
  exactly the intended edits (Machine B block and output path only), and the original repository
  stayed unchanged.

---

## 1. Safety findings that shape the protocol

1. **Hard-coded paths into the original repository.** The six M4 drivers
   (`M4/scripts/drivers/execute_MS04P0x.m`), `M1/scripts/verify_m1c_clean.m`,
   `forensic_audit_and_verify_all.m` and `forensic_audit_m5.m` contain
   `cd('c:/Users/IIT KGP/MATLAB Drive/shovel-dynamics')` or the equivalent `repo_root`. Run from any
   copy, they would read and **write the original**. **They are excluded.** The protocol calls the
   underlying `run_MS04P0x()` functions directly.
2. **Every other runnable script resolves its output folder from its own location**
   (`mfilename('fullpath')` or `Path(__file__)`), so inside the sandbox it writes into the sandbox.
   The `M3/m2_audit_archive` scripts fall back to `pwd`, so the working directory is always the
   sandbox root.
3. **Stale-code risks.** These are removed by `restoredefaultpath`, a fresh `git checkout --force`
   plus `git clean -fdx` before every run, and a private Simulink cache folder for each run.

## 2. Environment

| Item | Value |
|---|---|
| Machine | The same host as the archives (`DESKTOP-SO0ECD5` is recorded in the M2 archives; the manifest records `COMPUTERNAME`) |
| MATLAB | R2025b Update 5 (25.2.0.3177638): the version in every MATLAB archive |
| Toolboxes | Simulink, Simscape, Simscape Multibody 25.2 (full list in the evidence `software_versions.txt`) |
| Python | 3.14.6, numpy 2.5.1, scipy 1.18.0 (current). **The environment of the 23:47 Python batch is UNKNOWN.** If a Python run differs, an environment difference cannot be excluded, and the report must say so. |
| Sandbox | `C:\Users\IIT KGP\shovel-dynamics-repro\sandbox`, cloned from `repo_all_refs.bundle` (SHA-256 checked first) |
| Results | `C:\Users\IIT KGP\shovel-dynamics-repro\results\reproducibility\<yyyymmdd_HHMMSS>_<run_id>\`, never reused |

## 3. Procedure for every run (implemented in `repro_run.m`)

1. **Guard before:** `check_original_unchanged.ps1` compares the original's HEAD, index and
   tracked/untracked status with the baseline recorded at setup. The run aborts if anything changed.
2. **Reset the sandbox:** `git checkout --force <commit>`, then `git clean -fdx`, then confirm the
   status is empty.
3. **Record:** commit, worktree status, software versions, SHA-256 of the inputs and both parameter
   files, and the solver settings of each listed model (`get_param`, model not saved). Seed policy
   comes from the catalogue.
4. **Execute:** `restoredefaultpath`, add only the listed sandbox folders, `cd` to the sandbox root,
   set a private Simulink cache folder, start the diary, then run the MATLAB statement or
   `python -I <script>`.
5. **Collect:** every file the run created or modified in the sandbox (`git status`) is copied into
   `raw/` and hashed.
6. **Compare:** each reference is extracted **from the Git object** (`git show <commit>:<path>`) into
   `ref/`. `compare_to_reference.m` gives one of three verdicts:
   - **IDENTICAL**: all numeric leaves bit-equal.
   - **WITHIN_TOL**
   - **DIFFERENT**

   It also gives the **earliest diverging stage**, in chain order: 1 parameters → 2 options →
   3 input motion → 4 simulator output → 5 model output → 6 residuals and estimates →
   7 force mapping → 8 metrics. Provenance leaves (dates, stamps, commit, dirty, host, paths) are
   excluded and listed.
7. **Reset the sandbox and guard after.** A run is **INVALID** if the original changed or the entry
   raised an error.
8. **Write `run_manifest.json`:** run ID, stamp, commit, statuses, software, inputs, parameter-file
   hashes, solver settings, seeds, command, elapsed time, outputs with hashes, comparisons, guard
   results and validity.

## 4. Tolerance policy

| Class | Tolerance | Reason |
|---|---|---|
| Same code, same MATLAB, deterministic or seeded (all A, B, C01, D, E01–E06, E09, F runs) | **0: bit-identical** | Six M2 cases already reproduced bit-for-bit. Any difference is a finding, not noise. |
| Python runs (B06, D04, E07, F03) | 0, with `meta.date` excluded | Seeded PCG64. A difference means a different code or library version. |
| Cross-language MATLAB ↔ Python (P01) | Reported, not gated | Observed 1.6e-13 relative |
| C02 discriminator | Exact at the printed precision of the logs | Only the printed values exist |
| E08 attribution | No gate | It measures how much each factor contributes |

**Do not relax a tolerance to make a result pass.** A DIFFERENT verdict is recorded together with
its earliest diverging stage.

## 5. A/B rule (code changed after the archive)

Where the producing script was committed again **after** its archive (B01–B05, D01, E01, E03, E06,
F01, F02; see the catalogue), two runs are made:
- **A** checks out the commit that added the archive, giving the closest code to what produced it.
- **B** checks out `main`, giving what current code produces.

Reading the outcome:
- **A = reference, B = A:** the later change did not affect the result.
- **A = reference, B ≠ A:** the result belongs to old code. Report it as such.
- **A ≠ reference:** **not reproduced** from any committed state. ROOT CAUSE NOT ESTABLISHED
  unless the earliest diverging stage identifies it.

Where the archive records a commit and a clean tree (tier 1), that recorded commit is the checkout.

## 6. Settings that were never recorded

The P04 sweep and the narrow-band wrong-station archives do not store `omega_traj` or the crowd
stroke. Those were set by uncommitted model edits in early September. They were **inferred** from
the stored signals: peak handle rate over half-range, and d4 mid-point and half-range divided by the
second-order converter gain. All came out as clean values: ω = π/10, 0.5, 0.7, 1.0, 1.36; crowd stroke
d4 = 8.75 ± 2, 9.77 ± 0.27 or 8.75 ± 0.27 m.

The corresponding runs (A05, A07) are labelled **INFERRED**. Agreement confirms the inference. A
disagreement first appearing at stage 3 (input motion) means the inference is wrong, not the physics.

## 7. Execution order (priority 1 first, about 1–2 hours of compute in total)

| Tier | Runs | Answers |
|---|---|---|
| 1 | A10, E07, E06 (A), E08, C01, C02, E01–E03, E05, B04, B06, D01 | Did the committed Python produce the 23:47 files (H3)? Do the claimed M4 P06 numbers reproduce from `2053bd1` code (H1)? What caused 0.994 → 0.753? Can the Test2 failure be reproduced from a stated variant? Do the tier-4 M2/M3 archives reproduce? |
| 2 | A01–A04, A09, B02, D02, D04, E04, E09 | Full manifests for the verified M2/M3/M4 results |
| 3 | A05–A08, B01, B03, B05, D03, F01–F03 | Remaining archives, including the inferred-settings runs |

## 8. After execution

Each run's manifest and verdict feed Phase 9:

| Verdict | Phase 9 class |
|---|---|
| IDENTICAL with full provenance | A — verified and reproducible |
| IDENTICAL from the A-commit only | A, stating which code |
| DIFFERENT | D — unresolved — or C — requires correction — when the earliest stage explains it |
| NOT PRODUCED or INVALID | D |

No `claims.md`, README or research-log edit is made during or after execution without your separate
instruction.

## 9. Approval checklist

- [ ] Create the sandbox outside MATLAB Drive from the preserved bundle (`setup_sandbox.ps1`).
- [ ] Run tier 1, tier 2, tier 3, or named run IDs only.
- [ ] Python runs use the current Python 3.14.6 / numpy 2.5.1 / scipy 1.18.0. No packages are
      installed.
- [ ] Generated variant copies (E08) and the offline discriminator (C02) may be created inside run
      folders.
