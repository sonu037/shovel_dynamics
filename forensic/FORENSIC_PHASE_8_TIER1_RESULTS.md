# Phase 8 tier 1: results (executed 2026-11-19, 15:35–16:24)

- **Sandbox:** `C:\Users\IIT KGP\shovel-dynamics-repro\sandbox`, cloned from the preserved bundle,
  with no remote.
- **Run folders:** `C:\Users\IIT KGP\shovel-dynamics-repro\results\reproducibility\<stamp>_<id>\`,
  each with `run_manifest.json`, `raw/`, `ref/`, `diff_*.csv` and `execution_log.txt`.
- **Logs:** `...\shovel-dynamics-repro\logs\`.
- **Guard:** the original repository passed the before and after check on every run, and again
  after the batch.

## Harness record

- The first B04 attempt (`20261119_153529_*`) reported NOT PRODUCED. That was a parser bug in my
  harness: trimming the `git status` output dropped the leading-space column. It was fixed, and the
  run was repeated (`20261119_153603_*`). The failed folder is kept.
- `compare_to_reference` prints a "max rel" of about 4.5e307 when a reference value is 0
  (division by `realmin`). That number is an artefact; the leaf lists in `diff_*.csv` are the evidence.

## Results

| Run | What | Verdict | Meaning |
|---|---|---|---|
| B04 | P07 at `cdb6b2e` | **IDENTICAL** (50/50 leaves) | P07 archive reproducible |
| B04B | P07 at `main` | **IDENTICAL** | Script move did not change results |
| A10 (first attempt, 15:37) | P08B at `f433c76` | NOT PRODUCED: hung | The Simscape E0 simulation did not finish within the 2400 s timeout; MATLAB was killed (the crash dump is the kill). See "A10 diagnosis" below. |
| A10 (repeat, 19:40, `20261119_194032_*`) | P08B at `f433c76`, same harness and command | **196/197 leaves identical**; the only difference is `R.meta.model` (model file path, sandbox vs original) | **P08B reproduces exactly**: all signals, gates, and the mismatch bias +21.90 / +21.32 kN |
| E01A | M4 P01 MATLAB at `fc749e2` | **IDENTICAL** | |
| E02A | M4 P02 at `fc749e2` | All results identical; only the stored Coulomb flags differ | Confirms the archive was written before `shovel_params` flags changed; flags unused |
| E03A | M4 P03 MATLAB at `ff450a4` | **IDENTICAL** | The 10 % EIV experiment cited by the claims is reproducible from committed code |
| E03B | M4 P03 MATLAB at `main` | Results identical to `ff450a4`; flags only | Today's MATLAB P03 still gives the claimed numbers. The current archive (Python) is a different experiment. |
| E05A | M4 P05 at `fc749e2` | Results identical; flags only | |
| E06A | M4 P06 MATLAB at `2053bd1` | **IDENTICAL** | Claimed Machine B adaptive R² 0.9941 / NRMSE 2.68 % is reproducible |
| E06B | M4 P06 MATLAB at `main` | Results identical to `2053bd1`; only parameter-struct fields added | Same |
| D01A / D01B | M3 30 Hz verification at `fc749e2` / `main` | All 153 numeric leaves identical; one path string differs | Reproducible; the later script change did not affect results |
| C01 | Test2 at `202ce39` | **IDENTICAL** | Final (passing) Test2 code reproduces |
| C02 | Test2 discriminator, 120 variants | Control matched: exactly one variant (the committed code) reproduces the PASS fingerprint. **0 of 120 reproduce the FAIL fingerprint.** Closest: forward-difference acceleration (cond 16.97 / 61.34 / 15.96, Izz −3.1 %), which is not a match. 24 variants were not applicable (no logged acceleration in S30). | **ROOT CAUSE NOT ESTABLISHED.** The failure was not a single change of derivative stencil (4 tested), ε (4), window (3) or load sign. Test2 stays UNRESOLVED. |
| B06 | P06 L_n weighting (Python) | **IDENTICAL** | Committed Python produced the 23:47:54 archive |
| E07 (P01, P03, P04, P05L, P06) | M4 Python batch | **IDENTICAL**, all 5 | The committed Python **did** produce the 23:47 files. The run times written into them are still literals (H3 stands), but code provenance is now established. |
| E08 | P06 Python cause separation | B-py ε 1e-4: identical to E07. Machine B adaptive R²: 0.7534 (py set, ε 1e-4 or 3e-4), 0.7525 (file set, ε 1e-4 or 3e-4) | **Machine B parameters and ε do NOT explain 0.994 → 0.753** (≤ 0.1 % effect). The drop comes from the Python re-implementation / redesigned "strictly matched" scenario. MATLAB (E06) gives 0.994 and Python gives 0.753 on their respective scenarios. Which element of the redesign causes it is not yet isolated. |

## A10 diagnosis (2026-11-19, 19:30–19:41)

Each step ran in the sandbox at `f433c76`, with the original-repository guard before and after
(all passed).

| Step | Conditions | Outcome |
|---|---|---|
| Original run, 2026-11-18 13:09 | Interactive MATLAB, original repository | Each 65 s case simulated in 5.4 s / 4.2 s wall time |
| Hung attempt, 15:37 | Harness, `-batch` | Case E0 never returned within 2400 s |
| D1 | No harness, `-batch`, built-in smoke test (2 s) | PASS; 10.8 s for the first compile, 0.7 s for the second case |
| D2 | No harness, `-batch`, full run | PASS in 35 s (13.6 s / 4.0 s per case); output identical to the archive except the model path |
| D3 | No harness + the harness's redirected Simulink cache folder (smoke) | PASS |
| D4 | **Exactly the hung configuration** (harness, `tier1_runs('A10')`) | PASS in 39 s; output identical except the model path |

**Conclusion:**
- The hang is **not reproducible**: the identical configuration completed normally four hours later.
- `-batch` mode, the harness cache folder, and the Mechanics Explorer setting (on in this model, as
  in the other M2 models) are each excluded as a deterministic cause.
- **Cause of the single hang: NOT ESTABLISHED.** The kill-time log shows MATLAB's embedded browser
  and GPU processes restarting, but that was observed at the moment of the kill and does not
  establish a cause.
- Practical consequence: Simscape runs need a timeout and a repeat-once rule, which this harness
  already provides (each run is a separate process with its own timeout).

## Consequences for Phase 9 (provisional)

| Results | Provisional class |
|---|---|
| P07 archive; M4 P01, P02, P03 (MATLAB), P05, P06 (MATLAB); M3 verification archive; Test2 final; all `202ce39` Python archives | **A: reproducible from committed code** (on this machine, R2025b U5, Python 3.14.6). Interpretation issues found earlier still apply (P07 sign, model-matched tests). |
| claims M4 P06 and P03 rows | The numbers are reproducible, but **only from the MATLAB scripts**, while the current archives hold the Python experiment. The record must say which. |
| P08B (A10) | **A: reproducible** from `f433c76`, twice (no harness and harness). It is the input to MS03-IND1, MS04-IND1 and Test2. |
| Test2 failure | D: unresolved |

## Tier 2: results (executed 2026-11-19 19:43 to 2026-11-20 02:20)

### Harness revision 2

**Why.** Two tier-2 runs (A02, A03) hung in the first pass, which ran in the same process as the
harness. Attempts to stop them exposed weaknesses in my process handling. I disclosed these at the
time:
- `TaskStop` did not end the bash loop.
- A pattern-based kill hit one of my own runs.
- A PowerShell self-match ended its own shell.

The hung runs were finally ended by exact PID. The user's desktop MATLAB (PIDs 35796 and 47220) was
never touched.

**What changed.** `repro_run.m` rev 2 runs each project command in a **separate plain process**:
- The command is `MATLAB.exe -batch`, or `python -I` for Python runs.
- It is launched from a `.bat` file through Git's `timeout.exe -k 30 <timeout_s>`.
- Each run has its own timeout and up to 3 attempts.
- A full sandbox reset (`checkout --force` + `clean -fdx`) runs between attempts.
- The manifest records each attempt (`exit_code`, `wall_s`, log path), plus `execution_mode` and
  `timeout_s`.

**Disclosed definition error.** E09's first rev-2 run (`20261120_001223_*`) failed with exit code 1.
My path list lacked `M4/scripts`; I fixed it and repeated the run.

### Verdicts

| Run | What | Verdict | Meaning |
|---|---|---|---|
| A01 | P01 null case at `01c2a44` | DIFFERENT, **only `R.opt.OutDir`** (the harness output-folder option) | Reproduced; only the provenance option differs |
| A02 | P02 bail-out case at `01c2a44` | DIFFERENT, only `R.opt.OutDir` | Reproduced (first pass hung; the rev-2 repeat completed) |
| A03 | P02 wrong-station case at `01c2a44` | DIFFERENT, only `R.opt.OutDir` | Reproduced |
| B02 | Formal SVD summary at `cdb6b2e` | **IDENTICAL** | |
| D04 | Test9 Coulomb smoothing (Python) at `202ce39` | **IDENTICAL** | |
| E04 | M4 P04 MATLAB at `fc749e2` | DIFFERENT, only the 2 stored Coulomb-flag rows of the parameter struct; no result row differs | Same pattern as E02, E03B and E05 |
| E09 | MS04-IND1 at `1afd1e3` (`20261120_001938_*`) | **NOT PRODUCED**: timed out on all 3 attempts (600 s each) | All numbers and predictions are computed and printed, ending with "VALIDITY (G1, G2, G3): PASS". The process then stops at the next statement, `figure('Visible','off',…)` (line 187), before `exportgraphics` and `save`. |
| D02 | MS03-IND1 at `6f6ed82` (`20261120_004953_*`) | **NOT PRODUCED**: timed out on all 3 attempts (300 s each) | G1 and G2 PASS are printed. The process stops at the next statement, `figure('Visible','off',…)` (line 109). |
| A09 | MS02P05 rev 2 at `15d918e` (`20261120_013523_*`) | **NOT PRODUCED**: timed out on all 3 attempts (900 s each) | Code check (d) prints "all 12 within 1 % → PASS", then nothing. The next work is the first `recover_load` simulation or `local_figures` (`figure` + `exportgraphics`). Which one was not determined. |
| A04 | P03 amplitude sweep at `93ca6e3` (`20261120_010508_*`) | **NOT PRODUCED**: timed out on all 3 attempts (600 s each); also hung for 7,820 s in the first pass | The child printed nothing before the kill, so it never reached `recover_load`'s first print, which follows `sim()`. The crash report is the kill: an MCOS assertion during `ExitProcess`, timestamped exactly 600 s after start. |

### What the four timeouts establish

1. **The stalls are deterministic, not intermittent.** In each of E09, D02 and A09, the three
   attempt logs have the same length (2,332 / 613 / 1,957 bytes). By `diff`, they differ only in the
   run stamp on line 1, so each one ends at exactly the same line. This **contradicts my earlier description of these as intermittent.** That
   description held only for A10, where the identical configuration later completed.
2. **E09 and D02 stop at the first `figure(...)` call.** Their computation is complete at that point.
3. **Not every graphics call stops.** The earlier minimal probe (`graphics_probe1.log`: `figure`
   with no export) completed in about 6 s. However, that probe was not launched through the same
   `.bat` → `timeout.exe` chain as the rev-2 children, so it does not exclude that chain.
4. **Not every simulation stops.** A01–A03 ran `recover_load` (Simscape `sim`) to completion under
   the same rev-2 child process.

   A04's commit differs from A01–A03's in both the model and the script:
   - `M2_LoadInjection.slx` is a different blob (`d6d8b03` → `08526f2`).
   - `recover_load` now writes `F0_y`, `F0_x` and `omega_F` into the model workspace and reads them
     back. Before, it used `SimulationInput.setVariable`.

   Mechanics Explorer is `on` in both versions of the model, so that setting alone does not separate
   them.
5. **Cause: NOT ESTABLISHED.** Candidates, none tested:
   - graphics initialisation under the `timeout.exe` / `.bat` / batch chain
     (the crash header reports "Graphics Driver: Uninitialized hardware");
   - model-workspace access or the changed `.slx` in A04;
   - a dialog or modal wait inside a headless session.

**Consequence.** For E09, D02, A04 and A09 the archives are **neither reproduced nor refuted.**
- In E09 and D02 the numbers printed before the stall can be compared by eye with the archive. That
  is a log comparison, not an archive comparison. It is not done here and does not count as
  reproduction.
- Phase 9 class for these four, for now: **D (not reproduced; harness or environment stall).**

### Diagnosis would need (not run; requires approval)

1. A graphics probe launched through the **identical** `.bat` → `timeout.exe` → `MATLAB.exe -batch`
   chain: `figure` only, then `figure` + `exportgraphics`.
2. E09 and D02 launched by plain `matlab -batch` from the shell, without `timeout.exe`, under a
   watchdog. This is the configuration in which A10 completed.
3. A04 single case (10 kN) split into steps with a print after each: `load_system`, the
   model-workspace write, then `sim`. This locates the stop without changing any model or solver
   setting.

## Not done

- Tier 2 diagnosis of E09, D02, A04 and A09 (above).
- Tier 3.
- Phases 9–10.
