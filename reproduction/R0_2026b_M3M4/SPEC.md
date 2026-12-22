# R0-M3M4-26b: reproduce the M3 suite, MS03-IND1 and MS04-IND1 on MATLAB R2026b

**LOCKED SPECIFICATION** (22 Dec 2026). Approved by Suhail, 22 Dec 2026, 08:42 UTC (section 12). Nothing had been run when it was locked.
**Batch ID:** `R0-M3M4-26b`. **Run kind:** R0 (reproduce: nothing changes).
**Plan:** master plan "Full re-audit and rerun of all milestones", Phase 2; follows the audits
`M3/audit/MS03_audit_2026-12-22/AUDIT.md` and `M4/audit/MS04_audit_2026-12-22/AUDIT.md` (section 7 of each).
**Folder:** `reproduction/R0_2026b_M3M4/`. Written by Claude (cloud session); to be run by Claude through Claude in Chrome
on Suhail's MATLAB Online login.

---

## 1. Why this batch

The audit of 22 December proposes the status Audited for three experiments of M3 and M4. Their stored numbers were
recomputed independently, but two of the scripts have never been re-run to the end:

- **MS03-IND1** and **MS04-IND1** were tried again on the lab PC on 20 November (forensic runs D02 and E09). Both printed
  their gates and then stopped at the first `figure(...)` call, so neither wrote a file.
- **MS03-SUITE** was reproduced on R2025b (forensic runs D01A and D01B: all 153 numeric entries identical), never on R2026b.

All new M4 experiments will run on MATLAB Online R2026b and will use this observer and these data. This batch says
whether the archived R2025b numbers can be compared with them directly.

## 2. Question

Do the three committed scripts, run unchanged on MATLAB R2026b (MATLAB Online, Linux), write the same results as the
archived R2025b runs (lab PC, Windows)?

"The same" is fixed value by value in section 6. An experiment is **reproduced** when all five gates C0 to C4 pass. A
failed gate is a result and is reported as a failure.

## 3. The three experiments

| ID | What it is | Runs at commit | Archive committed in | Call | Files written |
|---|---|---|---|---|---|
| MS03-SUITE | 30 Hz observer and KF-GMO, 5 cases, data made by the same equations | `fc749e2` (16 Nov) | `fc749e2` | `build_M3_DiscreteObserver_30Hz()` | results `.mat`, its copy, one `.slx` |
| MS03-IND1 | the same observer on Simscape data (MS02P08B rev 2) | `6f6ed82` (18 Nov) | `0dd6fa9` | `run_MS03_IND1_on_P08B()` | `.mat`, `.png`, log |
| MS04-IND1 | sensor noise and encoder steps on the same data | `1afd1e3` (18 Nov) | `2fd00f4` | `run_MS04_IND1_noise_on_P08B()` | `.mat`, `.png`, log |

Every call uses the defaults, as the scripts' help texts say. Full hashes, input files with MD5s, output names and the
compared archive files are in `experiments.json`.

Checked in the cloud before this draft (22 Dec):
- all five commits are in this branch's history, and the results files are unchanged since they were committed;
- the MD5 of every input was taken from the run commit: the scripts, `m3_observer_30Hz.m`, `shovel_params.m`, the base
  model, the P08B data (`5eaa1131…`, the value both IND1 scripts demand), the M3 archive and, for MS04-IND1, the MS03-IND1 archive;
- both IND1 archives record the run commit in the table and a clean tree.

**One difference between the three.** The M3 suite's archive was committed together with its script, so its commit already
contains its outputs, and no log proves a clean run. The driver deletes these three files from the *temporary* checkout before
the script runs, so an old file cannot pass for a new one. The script does not read them. The archive itself is not touched.

## 4. What is not part of this batch

MS04P01 to P06, Test1 and Test9 are not re-run: the audits propose to supersede, withdraw or replace them. The KF process
noise found too small in P02, P05, P06 and Test9 is a different setting from the one used here. No setting is changed, and
no new experiment is started by this batch.

## 5. How it runs

**Driver:** `run_R0_M3M4.m`, derived from the driver of batch 1 (`reproduction/R0_2026b_M1M2/`, with its amendment 1). Per experiment:
1. a git worktree in `tempdir` at the run commit (about 12 MB), which must be clean and hold none of the outputs;
2. **R0-G1:** the MD5 of every input equals the value in `experiments.json`; if not, the script is not run;
3. the committed script runs, unchanged. Its own checks apply: both IND1 scripts refuse a tree with uncommitted changes;
4. each expected file must exist once and be newer than the start; it is copied to `out/<ID>/`, checked by MD5 and listed in
   `out/MANIFEST.csv`. The worktree is then removed, or kept if anything failed.

**R0-G0 pre-flight** (smoke and run; nothing runs if an item fails): release R2026b; Simulink, Simscape and Simscape
Multibody present and licensed; Java; git 2.27 or later; clean clone; all commits in the history; none of the five function names
already on the path; no model loaded; for the run, this spec says LOCKED.

**Smoke** (`run_R0_M3M4('smoke')`): R0-G0; then an invisible figure is made and exported with the calls the two IND1
scripts use, because that is where the November reruns stopped; the worktrees and R0-G1; the Simulink steps of the M3 script (copy,
load, add a block, save) on a scratch model; the input files open; the copy step on a dummy file. It runs none of the three scripts. **It
passes** when the last line reads `Overall: PASS`. If no file has to change, the run follows without asking again (decision D3). If a
file has to change, the change goes back to Suhail as a written amendment.

**Operator steps**
1. This branch must be on GitHub: the cloud session cannot push, so the laptop pushes it.
2. Fresh MATLAB Online session: fetch, check out the lock commit, `git status` clean.
3. `run_R0_M3M4('smoke')`; keep its log.
4. Fresh session, same commit: `run_R0_M3M4('run')`.
5. Download `out/`, check the MD5s on the laptop, commit and push.
6. In the cloud: `python3 -I reproduction/R0_2026b_M3M4/compare_R0_M3M4.py`; then the records (section 10).

Batch 1 took 48 minutes for six experiments with 139 MB checked out for each. This one is expected to be shorter.

## 6. How the results are compared (fixed now)

`compare_R0_M3M4.py` compares every field of the three results files (153, 65 and 101 fields).

| Gate | Passes when |
|---|---|
| C0 complete | each output exists once, was written by this run, and has the MD5 in `MANIFEST.csv` |
| C1 structure | same field names and sizes; same text, including the run commit and the data MD5. Only the time stamp and the MATLAB version may differ, and stored paths are compared without root folder and slash direction |
| C2 numbers | the 56 numbers printed in `claims.md` or the audits hold to their last printed digit (`quoted` in `experiments.json`) |
| C3 values | every stored number is within the bound below |
| C4 verdicts | every gate and prediction stored by the IND1 scripts is true and the tree was clean; for the M3 suite, which stores no verdict, its two copies of the results file are identical |

| Quantity | Bound on the change | Why |
|---|---|---|
| torques, forces, their RMSE, bias and sigma (N m, N) | 1e-6 | the November limit of MS04-IND1's own gate G3. The audit's separate Python version of this observer differs from the archive by at most 1.2e-8 N m (M3 suite) and 3.2e-10 N (IND1), so round-off has a margin of 80 or more. The smallest printed number is 0.07 N |
| the same in kN | 1e-9 | the same bound |
| coverage percentages | 1e-9, one exception below | each counts samples under a limit; no other count has a sample within 4e-7 N m of its limit |
| noisy case, saddle `CovFricPct` (60.72 %) | 2 of 751 samples (0.267 %) | one sample lies 1e-8 N m from the limit and a second within 1e-7, so round-off can move them |
| time vectors | 1e-12 s | specified times |
| filter constants; predicted values | 1e-14; 1e-12 | one exponential and simple arithmetic |
| settings, counts, true/false flags | exact | not computed |
| MS03-IND1 G1 and MS04-IND1 G1, G3 | the scripts' own limits: 1e-9 relative, 1e-6 N | these compare with an archived R2025b file, so they are no longer exactly 0 |

**Not gates, but reported:** how many numbers are bit-identical; log lines whose verdict words differ; the two figures, looked at
beside the archived ones. The `.slx` is kept and its MD5 recorded, but it is not compared: Simulink writes its release and date
into it, and no number comes from it (the audit found its observer block empty).

**Fixed tolerances that round-off could break** (lesson of batch 1, where one such check failed): the scripts' 1e-9 and 1e-6 N
limits, with margins above 1,000, and the `CovFricPct` count above. No other check in these scripts is of round-off size.

**Tests of the tools** (`code_tests/`): the archive compared with itself passes all gates; 6 allowed changes are accepted and 17
planted errors are caught by the gate meant for them; 6 cases of old, missing, doubled or altered files behave as intended. The driver was
exercised in GNU Octave with stub scripts, including a wrong input, a script error and a restart. The real commits' worktrees and input
MD5s were also checked that way. Octave cannot test Java, Simulink or the figure export; the smoke does.

## 7. Predictions (written before the run)

| | Prediction | Reason |
|---|---|---|
| P1 | All three run to the end, figures included | the P05 rev3 run exported invisible figures on MATLAB Online on 21 Dec |
| P2 | C0, C1 and C2 pass for all three | same code and inputs |
| P3 | C3 passes. Largest signal change below 1.2e-8 N m in the M3 suite and below 1e-9 N in MS03-IND1 and in N0, N3 and N4 of MS04-IND1 | a different platform should change less than a different program did |
| P4 | Every coverage percentage is unchanged; the noisy saddle `CovFricPct` may move by one sample | section 6 |
| P5 | N1, N2 and N5 of MS04-IND1 agree as closely as N0: the seeded noise is the same | MathWorks says a fixed generator and seed repeat across releases. It does not mention platforms, and the audit could not recreate MATLAB's normal numbers. **Least certain** |
| P6 | C4 passes. G1 is below 1e-13 and G3 below 1e-9 N, but not all are exactly 0 | round-off |

## 8. What each outcome means

- **All pass:** M3 and M4 numbers from R2025b and R2026b can be compared directly, and finding M3A-11 (never reproduced) is closed.
- **Only N1, N2 and N5 fail C3:** the random numbers differ between platforms, not the observer. MS04-IND1 is still **not
  reproduced**. The new noise errors are then reported beside the 95 % ranges of 1,000 records in
  `M4/audit/MS04_audit_2026-12-22/output_M4_IND1.txt`. A version with stored noise would be a new R1 experiment with its own spec.
- **Anything else fails:** investigated and reported before any new experiment uses this observer.

A pass does **not** validate the observer on a real shovel. MS03-SUITE stays a code check (VER-MM); the two IND1 experiments stay
checks on independently integrated simulation data (VER-IND). It does not change the audits' findings on wording.

## 9. If something fails or stops

- A **failed gate or script error** is a result. It is recorded as a failure and not re-run with any change. A corrected run is a new
  R1 experiment with its own approval. No bound is changed after a result is seen.
- A **technical stop** (session lost, memory, disk, or a script that prints nothing for 15 minutes): partial outputs are kept under
  `<ID>_STOPPED_<stamp>` where the driver could still do so, otherwise moved there by hand; the batch restarts **once** at that
  experiment with `run_R0_M3M4('run', '<ID>')`, same commit. The stop is recorded. A second stop goes back to Suhail.

## 10. Records after the run

`out/`, `RUN_RECORD.md`, `comparison/` and `RESULTS.md` here; registry rows `R0-M3M4-26b` and its smoke and run; dated notes on the three
experiments; a research log entry. The status Audited is a separate decision on the audits; this batch does not set it.

## 11. Files of this draft (git blob hashes)

| File | Blob |
|---|---|
| `experiments.json` | `7f14dbf3ff922458f9dc62f3eae294ad15c618db` |
| `run_R0_M3M4.m` | `fcc1da64b334b403f1e19e8f829dc9be4ca22304` |
| `compare_R0_M3M4.py` | `0ec52b00f9559a5a28bd58c016df5534fc247d9e` |
| `code_tests/test_driver_octave.sh` | `73e515b287db88beb26ecbb81d762b14274bcef2` |
| `code_tests/test_driver_octave_output.txt` | `d3a91c2ab6dbfb04ddc127dcc4cbf9a0a7695d06` |
| `code_tests/test_compare.py` | `f91156f3af8153b0701b7251c8a6a223aaa96c57` |
| `code_tests/test_compare_output.txt` | `b8ec9cbd269c9fa4904b6dfbd41fe3644e3ebfd9` |

The lock commit changes only the status line and section 12 of this spec.

## 12. Approval

- Draft sent to Suhail: 22 Dec 2026.
- Approval: Suhail, typed in the project chat on 22 Dec 2026, 08:42:33 UTC: "yes ...", in reply to the post that asked "Do you
  approve it?" about this rerun. It covers sending the branch to the laptop through Google Drive and pushing it, this lock, the smoke, the run and the
  records, if the smoke needs no file change.
- The audit statuses mentioned in section 1 as proposed were accepted separately at 08:22 UTC the same day. They do not change this batch.
- The two new experiments of the plan (MS04-NOISE, MS04-EIV) are not covered by this approval.
