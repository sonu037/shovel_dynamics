# R0-M1M2-26b: reproduce the M1 closure and MS02P01 to P04 on MATLAB R2026b

**FROZEN SPECIFICATION** (20 Dec 2026, after Suhail's typed approval; see section 14). Draft `6ae972c`; nothing run before the freeze.
**Amendment 1** (20 Dec 2026, section 15): two driver defects found after the first run's technical stop; driver fixed, smoke repeated, the run starts again from the first experiment.
**Amendment 2** (21 Dec 2026, section 16): records that section 8 and `experiments.json` disagree on MS02P04-rev2 P1; written after the run and before any comparison result was committed or seen by its writer; no bound, script or result changes.
**Amendment 3** (21 Dec 2026, section 17): `compare_R0.py` stopped with an error on an empty text field before writing any comparison; fixed without changing any gate, bound or rule. Records which request Suhail's "yes" of 08:00:49 UTC followed, and corrects two statements of section 16.
**Date:** 2026-12-19. **Batch ID:** `R0-M1M2-26b`. **Run kind:** R0 (reproduce: nothing changes).
**Plan:** master plan "Full re-audit and rerun of all milestones", Phase 1, step 1 (approved 19 Dec, D1 to D7).
**Folder:** `reproduction/R0_2026b_M1M2/` (this spec, `experiments.json`, `run_R0_batch.m`, `compare_R0.py`,
`compare_R0_tests.md`). Written by Claude (cloud session); to be run by Claude through Claude in Chrome on
Suhail's MATLAB Online login, after his typed yes.

---

## 1. Why this batch comes first

Every audited M1 and M2 result was made with MATLAB R2025b Update 5 on the lab PC (`DESKTOP-SO0ECD5`,
Windows). Every run from now on is made with MATLAB R2026b on MATLAB Online (Linux), by decision D4.
Before any new experiment builds on the archived numbers, we need to know whether the same committed code
gives the same numbers on the new platform. If it does, archived (R2025b) and new (R2026b) results can be
compared directly in Phases 1 to 3 and in the papers. If it does not, we learn by how much, and which
quantities are platform-sensitive, before anything depends on them.

The only earlier evidence is one quantity: in the P08B addendum (19 Dec, `M2/experiments/08_held_out/rev2/
P08B_addendum/RESULTS.md`, P4) a different model (`M2_TorqueDriven_Validation.slx`) gave the same F_y
signals on R2026b Update 2 as on R2025b Update 5, to 1.310e-11 kN on a 100 kN peak (1.3e-13 of peak).
This batch tests the six audited M1/M2 experiments that the papers quote.

## 2. Question

Do the six committed run scripts, run unchanged at the commits their archived runs were made from, on MATLAB
R2026b (MATLAB Online, Linux), write the same results as the archived R2025b runs?

"The same" is defined value by value in section 6, before the run. An experiment is **reproduced** when all
five comparison gates C0 to C4 pass. A failed gate is a result and is reported as a failure.

## 3. The six experiments

| ID | What it is | Run commit (archived run) | Results commit | Call, as in its job | Outputs | Lab-PC run time |
|---|---|---|---|---|---|---|
| M1-CLOSE | M1 closure, cases A to D | `7e26eba` (2 Dec) | `1c6699f` | `run_M1_closure` (script) | 6 | about 10 s |
| MS02P01-rev2 | zero-force floor | `523a944` | `e5ff8b1` | `run_MS02P01_rev2` (script) | 4 | about 10 s |
| MS02P02-rev2 | known load, cases A to D | `f3353b4` | `0a9414e` | `run_MS02P02_rev2` (script) | 7 | about 20 s |
| MS02P02-rev3 | known load with independent F_x | `7c99be7` | `134a3ef` | `run_MS02P02_rev3('run')` | 11 | about 17 s |
| MS02P03-rev2 | amplitude sweep with horizontal force | `34eacb2` | `4fc28a8` | `run_MS02P03_rev2('run')` | 26 | about 44 s |
| MS02P04-rev2 | frequency sweep, whole periods (job 118) | `ad90608` | `2f3882c` | `run_MS02P04_rev2('run')` | 42 | about 107 s |

Full commit hashes, the output file names, the model files and their MD5s are in `experiments.json`. Each
experiment's own frozen spec is `SPEC.md` in its output folder at the run commit. Registry rows: the six
`Audited` rows of `registry/EXPERIMENTS.csv`; registry checks R001 to R018 of `registry/RESULTS.json`.

Checked in the cloud before this draft (19 Dec):
- every model MD5 at each run commit equals the MD5 printed in that archived log;
- at each run commit none of the outputs exists yet (the output folder holds only the spec, and for M1 the two
  G0-failure logs of attempts 1 and 2);
- the commit printed by each archived log (G0 line, `S.commit`, `R.run.commit`) equals the run commit;
- the output files have not changed between each results commit and today (only `RESULTS.md` of P03 and P04
  was annotated later);
- all 12 commits are in the history of this branch;
- the scripts read files only under `M1/` and `M2/` (checked with `git grep` at all six commits).

## 4. Why each script runs at its own run commit, not at today's HEAD

Inputs changed after the archived runs. `M2/scripts/recover_load.m` gained 43 lines and lost 3 in `43b8592`
(the rev3 freeze: lag frequency for F_x alone), after P01 to P04 rev2 had run; today's `M1/` and `M2/` differ
from the run commits in 5 to 23 files. Running at HEAD would therefore not be an R0 run. The driver makes one
git worktree per experiment at that experiment's run commit, so every input is exactly what the archived run
read: the commit hash pins the content, and the driver also checks the model MD5s.

## 5. How the batch runs

**Driver:** `run_R0_batch.m` (in this folder). For each experiment in order:
1. `git worktree add --no-checkout --detach` in `tempdir`, at the run commit; sparse checkout of `/M1/` and
   `/M2/` only (about 139 MB); then checkout. Asserts: HEAD equals the run commit, the worktree is clean, none
   of the outputs is present.
2. **R0-G1:** MD5 of every model in the worktree equals the archived log's MD5. If not, the script is not run.
3. Same starting state for every experiment (as each had in its own job): the session's starting path, no model
   or figure open, the script names cleared from memory, Simulink's default cache folders.
4. The committed script, unchanged: its folder is added to the path, then the script name (or the function
   with `'run'`) is called, exactly as its job file did. The script's own gates run as committed (its G0 refuses
   a dirty worktree). Any error is caught, logged in full and the experiment is marked STOPPED.
5. Every expected output, and any other file git lists as new or changed in the worktree, is copied to
   `out/<ID>/` (other files to `out/<ID>/unexpected/`); each copy is checked by MD5 and listed in
   `out/MANIFEST.csv` with a flag saying whether this run wrote it. In the run, every expected output must be
   written by this run.
6. The worktree is removed if all of this passed; otherwise it is kept for inspection.

The archive files in the clone are never opened for writing. Side effect outside tracked files: the sparse
worktree makes git set `extensions.worktreeConfig = true` in the clone's local `.git/config` (rehearsed in the
cloud with git 2.43 at `34eacb2`: worktree clean, 115 MB checked out). The console of each experiment is kept as
`out/<ID>/<ID>_console.txt`; the batch log is `out/R0_batch_run_log.txt`.

**R0-G0 pre-flight** (both modes; nothing runs if any item fails): release R2026b; Simulink, Simscape and
Simscape Multibody installed and licensed; Java; git 2.27 or later; the clone is clean except `out/` of this
folder; all 12 commits are in HEAD's history; none of 10 script and function names resolves on the path (no
shadowing); none of the 6 models is loaded; at least 2 GB free in `tempdir`; in the run, this spec says FROZEN.

**Smoke** (`run_R0_batch('smoke')`, before the run, after the freeze commit): R0-G0, then for each experiment the
worktree, R0-G1, loading every model from the worktree (the M1 models opened with the Mechanics Explorer
setting the closure script uses, then a diagram update), one compile without simulation, the solver settings
read back and logged (solver, compiled solver, RelTol, StopTime, output option), the worktree still clean, and
a dummy file through the copy step. It simulates nothing and writes only to `tempdir`. **The smoke passes**
when every line passes. If the smoke passes and no file had to change, the run follows without asking again
(D3). If a file has to change, the change comes back to Suhail as an amendment before the run. If an item fails
for an environment reason that needs no file change (a path left over from another session, a model left
loaded, disk space), the fix is made, written in `RUN_RECORD.md`, and the smoke is repeated.

**Operator steps** (Claude, through Claude in Chrome, on MATLAB Online R2026b):
1. Fresh MATLAB Online session. In `/MATLAB Drive/shovel_dynamics`: `git fetch` the branch, `git checkout
   --detach <freeze commit>`, `git status` clean.
2. `cd` to this folder; `run_R0_batch('smoke')`. Save the smoke log (`tempdir/R0_smoke_<stamp>/`).
3. Restart MATLAB Online (fresh session), same commit; `cd` to this folder; `run_R0_batch('run')`.
4. Zip `out/`, download it with Chrome; on the laptop, unzip into the same path, check every file's MD5
   against `MANIFEST.csv`, commit and push (the cloud cannot push; D4 token route not yet set up).
5. In the cloud: `python3 -I reproduction/R0_2026b_M1M2/compare_R0.py --commit <freeze commit>`, which writes
   `comparison/summary.md` and `comparison/fields.csv`. Then the records (section 11).

## 6. How the comparison is made (fixed now, before any result is seen)

`compare_R0.py` reads the archived files from git at the freeze commit and the new files from `out/<ID>/`, and
compares every field of every `.mat` file (13,339 fields in all). Per experiment:

| Gate | Passes when | Why this bound |
|---|---|---|
| C0 complete | every expected output was written by this run and its copy verified (`MANIFEST.csv`) | an old file must never be mistaken for a new one |
| C1 structure | same field paths, shapes and classes; every string equal, except volatile strings that record when, where and by what (date, MATLAB version, host, script path, `OutDir`, `gitCommit`/`gitDirty` from `recover_load.m`, and the M1 MD5 strings, which the closure script makes with Windows `certutil`, absent on Linux). The recorded run **commit is not volatile** and must be equal | proves the script ran at the archived run's commit and wrote the same kind of result |
| C2 registry | each of R001 to R018 passes on the new file, with the R0 rules of section 7 | the numbers the papers and claims quote |
| C3 signals | every `R.sig` channel: max \|new − archived\| ≤ 1e-9 × archived peak of that channel (exact if the peak is 0). Residual channels `e_tau3`, `e_f4`: ≤ 1e-14 × archived peak of the measured channel (`tau3_meas`, `f4_meas`). `R.t`: ≤ 1e-12 s. M1 solver time grid `S.t_grid`: ≤ 1e-9 s | see below |
| C4 script verdicts | every gate and prediction flag the script stores (`S.G1`, `S.G2`, `S.pass.*`) is true, except class X flags (section 8) | the script's own pre-registered tests |

Also reported, not a gate: whether each file is bit-identical, and whether every line of each new log has the
same PASS/FAIL words as the archived log.

Why these bounds:
- **1e-9 of peak** for physics signals: the only cross-platform measurement (P08B addendum P4) was 1.3e-13 of
  peak, so the bound leaves a factor of about 10,000. It is still a thousand times smaller than the tightest
  registry tolerance on a physics value (rtol 1e-6), so a pass cannot hide a change in a quoted number.
- **1e-14 of peak** for residual channels: a residual is the small difference of two large signals. Its round-off
  floor in the archive is 3.9e-16 of peak (`S.floorB`, P01 exact damping, peak 4.79e6 N m) to 1.4e-15 of peak
  (`S.FXY_XY.maxErr_q3`, P03, F_x = F_y, 1000 kN, peak 5.58e6 N m); the deterministic part (original-model damping
  rounding) is 4.2e-13 to 7.5e-13 of peak and must not change at all. 1e-14 lets the round-off part change by 7 to
  25 times its own size, and catches any change in the deterministic part larger than 1.3 to 2.4 % of it.
- **1e-12 s** for M2 output times: they are specified times (0:0.01:30), so they should be identical.
- **1e-9 s** for the M1 grid: the M1 model uses a variable-step solver with no output times, so its 374-point
  grid is chosen by the solver (steps 0.0315 to 0.152 s). Round-off can only move a step if a step-size decision
  flips; the bound accepts round-off and catches a different grid.

The tool was tested on 19 Dec (`compare_R0_tests.md`): the archive against itself (all six reproduced and
bit-identical), a pair known to be identical (P02 rev3 E0 against rev2 D: every signal exact), and planted errors
(a 2e-9-of-peak change in `tau3_meas`, a 1e-7 N m change in `e_tau3`, a changed case name and a changed commit
string are all caught; a change inside its bound is accepted and marked not exact).

## 7. Registry numbers that contain round-off

Four registry entries quote a value made partly or wholly of floating-point round-off, to more digits than a
new platform can repeat. Their registered tolerances would fail on any platform that rounds differently, which
would say nothing about the physics. For R0 they are checked as follows (fixed now); the registered check is
still evaluated and reported next to it:

| Entry | Quantity | Archived | R0 rule |
|---|---|---|---|
| R003 | P01 q3 zero-force floor, original damping (`S.floorA[1]`) | 1.99955e-6 N m | damping rounding plus round-off: \|new − archived\| ≤ 1e-14 × peak \|tau3_meas\| of `MS02P01_rev2_A.mat` (4.79e-8 N m) |
| R004 | P01 q3 zero-force floor, exact damping (`S.floorB[1]`) | 1.86e-9 N m | round-off only: new value ≤ 1e-8 N m (the bound P01's spec set, B1) |
| R011 | P03 max \|error\| q3, original model, 10 kN (`S.ORIG.maxErr_q3[1]`) | 1.99945e-6 N m | as R003, peak from `MS02P03_rev2_ORIG_10kN.mat` (4.79e-8 N m) |
| R012 | P03 max \|error\| q3, F_x = F_y, 1000 kN (`S.FXY_XY.maxErr_q3[6]`) | 7.92e-9 N m | round-off only: new value ≤ 1e-8 N m (P03's spec, P3) |

All other entries (R001, R002, R005 to R010, R013 to R018) use their registered check unchanged. R010 (the
run commit recorded by P02 rev3) is expected to pass because the script runs at that commit.

Whatever the outcome, this is a finding for the claims: round-off floors should be quoted as "below 1e-8 N m"
and the damping-rounding floor as "2.00e-6 N m", not to seven digits.

## 8. Class X: script checks that compare with an older file made on the lab PC

Some scripts check their own results against an older archived file made on the lab PC. On R2026b those checks
compare across platforms, which is what C3 already does with explicit bounds. They are reported, but they do
not decide "reproduced":

| Experiment | Flag | What it requires |
|---|---|---|
| MS02P01-rev2 | A1 | max residuals exactly equal (`==`) to the original P01 file `M2/experiments/01_zero_force/M2_null.mat` |
| MS02P02-rev2 | A1 | slope, intercept, 1 − R², max error and NRMSE exactly equal (`==`) to the original P02 file `M2_100kN_0p1111Hz_sp1p50.mat` |
| MS02P02-rev3 | P1 | every signal of E0 `isequal` to `rev2/MS02P02_rev2_D.mat` (the R2025b file) |
| MS02P03-rev2 | P1 | signals and q3 statistics identical (`isequal`, `==`) to the six `M2_03_<amplitude>kN.mat` files of 2 Sep |
| MS02P03-rev2 | P6 | saddle within 1e-12 of P04 rev2 ORIG_W (the R2025b file) |
| MS02P04-rev2 | P2 | legacy-window summaries within 1e-12 of the stored D04 / D04n |

## 9. Predictions (written before the run)

| | Prediction | Reason |
|---|---|---|
| P1 | All six experiments run to the end on R2026b; no STOPPED, no R0-G1 failure | same committed code and models; a model built from `M2_LoadInjection.slx` already ran on MATLAB Online R2026b for the P08B addendum |
| P2 | C0 and C1 pass for all six, including equal run-commit strings | the run is at the archived run's commit; the scripts write the same fields |
| P3 | C3 passes for all six; most `.mat` files are **not** bit-identical; the largest physics-signal difference is near 1e-13 of peak | P08B addendum P4 (1.3e-13 of peak) on the same pair of platforms |
| P4 | C2 passes for all six with the R0 rules; for R003, R004, R011 and R012 the registered check itself may fail, R004 and R012 the most likely | their archived values are partly or wholly round-off (section 7) |
| P5 | C4 passes for all six. The script tests with the least margin pass, and their new margins are reported: P03 P3 (exact-damping max error ≤ 1e-8 N m; archived worst 7.916e-9 N m at F_x = F_y, 1000 kN, which is also R012) and P03 P4 (exact-damping error between 0.5 and 2 times the remainder; archived ratios 0.89 to 1.16) | both test round-off-sized quantities. 7.916e-9 N m is about 8.5 units in the last place of a 5.58e6 N m torque, and the bound is about 10.7, so a platform that rounds differently could cross it. A FAIL there would be a finding about where the bound was set, recorded as a FAIL |
| P6 | M1: same 374-point solver grid within 1e-9 s, N = 365, case A to D PASS | same solver settings; **least certain prediction**: if R2026b's automatic solver choice or step control differs, the grid moves, N changes and case A fails. That would be a finding about how M1 depends on its solver grid (M1-12, below), not a change in physics |
| P7 | Class X: the exact-equality flags (P01 A1, P02 rev2 A1, P02 rev3 P1, P03 P1) are FALSE; the 1e-12 ones (P03 P6, P04 P2) are uncertain | not bit-identical (P3) means exact equality fails; 1e-12 absolute is close to round-off for these quantities |

The overall answer is "reproduced" if all six experiments pass C0 to C4. Each prediction is reported as PASS or
FAIL in `RESULTS.md`, with the numbers it rests on and the file each number comes from.

## 10. If something fails

- A **failed gate** (C0 to C4, R0-G1, a script gate, or a script error) is a result. It is reported as a failure,
  investigated in the order of the Experiment Defensibility Protocol section 20 (input, model, signal, numerical
  method, design, physics), and **not rerun with any change** (section 24). Any corrected run is a new R1
  experiment with its own spec and Suhail's approval.
- A **technical stop** (the MATLAB Online session ends or disconnects, out of memory, disk full: the
  environment stopped, not the science) leaves that experiment's partial outputs renamed `<ID>_STOPPED_<stamp>`
  and its worktree kept. The batch is restarted **once** at that experiment with `run_R0_batch('run', '<ID>')`,
  same commit, no file changed, and the stop is recorded in `RUN_RECORD.md` and `registry/RUNS.csv`. A second
  technical stop comes back to Suhail.
- A difference found by `compare_R0.py` is never "fixed" by changing a bound after the result is seen. A bound
  that turns out wrong is reported as a wrong prediction.

## 11. Records after the run

In this folder: `out/` (all outputs, consoles, logs, `MANIFEST.csv`), `RUN_RECORD.md` (who, when, where,
platform and version string, freeze commit, smoke result, run log summary, times, any stop),
`comparison/summary.md` and `comparison/fields.csv`, and `RESULTS.md` (the answer, each prediction, what may and
may not be claimed). In the registry: an `EXPERIMENTS.csv` row `R0-M1M2-26b` (kind R0, evidence class VER-MM, the
six experiments it reproduces), `RUNS.csv` rows for the smoke and the run, and a dated note on each of the six
experiments' rows. Dated notes in the claims where section 7 changes how a number is quoted. An entry in the
research log.

## 12. Scope: what a pass establishes and what it does not

A pass establishes that the archived M1 and M2 results do not depend on the R2025b/Windows platform, to the
stated bounds, so R2026b results can be compared with them directly. It does **not** validate any model against
reality (all six are VER-MM: the measurements come from the same model equations), and it does not address the
19 Nov M1 findings (M1-01: the saddle is passive in the model but rope-driven on the real shovel; that is Phase
1's findings step and Phase 3's G1 experiment).

**Observation for the M1 findings (M1-12, new):** the M1 model runs with `VariableStepAuto`, RelTol 1e-3,
`Refine` 1 and no output times, so its 374 sample times are chosen by the solver (median step 0.077 s), and N =
365 and cases B and D depend on that grid. This is recorded as an observation, not as the cause of the
−56.3 % I_zz of case B: a truncation estimate of (ω dt)²/6 ≈ 1e-4 is far too small to explain it, so that cause
stays open (registry `M1-SPIKES`). P6 tests whether the grid itself is platform-independent.

## 13. Files of this batch (git blob hashes at the draft commit)

| File | What it is | Blob |
|---|---|---|
| `experiments.json` | experiment table read by the driver and the comparison tool | `b0ff60175de892c66ca4e35c58d2c51761691867` |
| `run_R0_batch.m` | MATLAB driver (smoke and run) | `bf20c0574c7af05e5271611682a74a8dc2b8d053` |
| `compare_R0.py` | comparison tool (cloud, Python) | `f99128031e85b441ac17a2762b3fb54a171f0ad4` |
| `compare_R0_tests.md` | tests of the comparison tool, 19 Dec | `1cebe65acbcde41d00ae57c1c304e3f40383be23` |

The freeze commit changes only the status line of this spec and adds the approval record below; the four other
files must keep these blob hashes.

## 14. Approval

- Draft sent to Suhail: 2026-12-19, commit `6ae972c` (this file as drafted, and the four files of section 13).
- Approval (D3): Suhail typed "continue" in the project chat on 2026-12-20 at 16:00:53 UTC (21:30 IST), in reply
  to the request for a typed yes on this draft; it reached this thread through the coordinator with his message
  copied verbatim. Taken as the D3 approval: it covers the freeze, the smoke and the run, provided the smoke
  passes with no file changed. Any change comes back to him.
- Frozen by the commit that changes this section and the status line, and nothing else (parent `6ae972c`).

## 15. Amendment 1 (20 Dec 2026): two driver defects found after the first run's technical stop

**What happened (attempt 1).** The run started at 22:42:49 IST (stamp `20261220_224249`) in a fresh MATLAB
Online session at `811cc66`. R0-G0 passed. M1-CLOSE ran to its end: the closure script's own summary reads
"G2 PASS | A FAIL | B PASS | C PASS | D PASS" (case A: prismatic RMSE 8.2262e-11 N against the archived
8.1639e-11 N, criterion ±5e-15 N; `run_M1_closure.m` lines 58 to 62 at `7e26eba`). That is a result and is
reported as a failure in `RESULTS.md` (section 10). While MS02P01-rev2 was building its worktree, the laptop's
wired USB network adapter dropped (Windows network log: 22:56:26 for 2 s, 22:57:14 for 30 s, 23:01:18 for 2 s)
and MATLAB Online ended the session ("Session Disconnected"). No MS02P01 script had started. This is a technical
stop (section 10). Checking `out/` before the restart showed two defects in `run_R0_batch.m`.

**Defect 1: the "written by this run" flag compares two clocks.** The driver took `t0 = datenum(datetime('now'))`
and compared it with `dir(...).datenum` of each output. MATLAB Online gives `datetime('now')` in the browser's
time zone (IST, UTC+5:30) and `dir` dates in the server's (UTC). Test in a fresh session, 20 Dec 23:08:45 IST: a
file written just after `t0` has a `dir` date 5.5000 h before `t0`. So every output reads "not written by this
run", every experiment ends "all copies verified: FAIL", every worktree is kept, and gate C0 (section 6) cannot
pass for any experiment, whatever the science. Attempt 1 shows exactly this for M1-CLOSE. The first smoke showed
it too (its `MANIFEST.csv` has `written_this_run` = 0 for the six dummy files, which were written after `t0`),
but no smoke rule checked that column, and it was missed.

**Defect 2: the batch log and `MANIFEST.csv` were lost when the session ended.** Both were written through file
handles opened at the start and closed at the end. On MATLAB Drive, a file still open when the session ended
kept the content it had when opened: after the stop, `out/R0_batch_run_log.txt` and `out/MANIFEST.csv` are 0
bytes, dated at their opening (22:42:50 and 22:49:22 IST), and so is the open console of MS02P01-rev2, while the
closed files (the six M1-CLOSE outputs and its console, 7,600 bytes) are whole. The M1-CLOSE MD5 rows are lost.

**The change (`run_R0_batch.m` only; the diff is in the amendment commit).**
1. `t0` is read from the file-system clock: a small file is written in the driver's working folder in `tempdir`
   just before each script runs, its `dir` date is `t0`, and it is deleted (`r0_fsnow`). One clock then dates
   `t0` and the outputs. The pre-flight log gains one line with the three clocks (`datetime('now')`, UTC and the
   file-system clock). Test before the change, 23:11:57 IST, in `tempdir`: a file written 1.5 s after the marker
   reads written (+2.000 s), a file written 3 s before it reads not written (−3.000 s); with the old `t0` both
   read not written. `dir` dates are whole seconds; the 2 s margin of the frozen driver is unchanged.
2. The batch log and `MANIFEST.csv` are opened, appended and closed for every line (`r0_append`), so every line
   written is on MATLAB Drive even if the session ends. The per-experiment console (`diary`) stays as it was: the
   console of an experiment that is running when a session ends can still be lost, and its log lines are not.

Nothing else changes: `experiments.json`, `compare_R0.py`, the six committed scripts and their run commits, the
models and their MD5s, the gates, the bounds of sections 6 and 7, and the predictions of section 9 are as frozen.
Section 13's blobs stay for those four files; `run_R0_batch.m` gets the blob recorded in the amendment commit.

**Attempt 1 is a record, not part of the comparison.** Its `out/` folder is moved, unchanged, to
`/MATLAB Drive/r0_logs/R0_run_attempt1_STOPPED_20261220_224249/` before the new smoke, and is committed with the
results as `attempt1_stopped/` in this folder. Its M1-CLOSE outputs are compared with the new M1-CLOSE outputs
as an observation of repeatability (same platform, same commit), reported only.

**After this amendment.**
1. Smoke again, as in section 5. In addition to section 5's rule, it passes only if its `MANIFEST.csv` shows
   `written_this_run` = 1 for the six dummy files (the direct test of change 1) and its log and manifest are
   complete on MATLAB Drive.
2. Before the run: the laptop's network adapter reseated (or Wi-Fi used) and memory freed.
3. The run starts again from the first experiment (M1-CLOSE) in a fresh session: `run_R0_batch('run')`.
   Section 10 applies to this run as written: one restart after a technical stop, and a second technical stop
   comes back to Suhail.

**Approval.** Asked in the Phase 1 thread on 20 Dec 2026 at 17:41 UTC for a typed choice between this amendment
(A: fix both defects as a written amendment, smoke again, run all six again from the start; no experiment,
model, script or bound changes) and a restart at MS02P01-rev2 with no file changed (B). Suhail typed "a" in that
thread at 17:45:23 UTC (23:15 IST). Taken as approval of this amendment: it covers the amendment commit, the
move of attempt 1's `out/`, the repeated smoke and the run. Any further change comes back to him.

## 16. Amendment 2 (21 Dec 2026): section 8 and `experiments.json` disagree on MS02P04-rev2 P1

**When this was written.** After run attempt 2 (stamp `20261221_121937`, outputs committed in `4733979`). No
`compare_R0.py` result on those outputs had been committed, and the writer of this note had run none and seen
none. The run's own logs had been read: P04 P1 was already known to be FAIL (all ten lines,
`out/MS02P04-rev2/MS02P04_rev2_log.txt`; PASS in the archived log at `2f3882c`). This note therefore does not
count as a prediction.

**The disagreement.** Two frozen files give different class X lists for MS02P04-rev2:

| Source | Class X flags for MS02P04-rev2 |
|---|---|
| `experiments.json` (`x_gates`) | P1, P2 |
| Section 8 of this spec | P2 only |

For the other five experiments the two lists agree. The `experiments.json` list was not changed after a result was
seen: its blob is `b0ff60175de892c66ca4e35c58d2c51761691867` at the draft (`6ae972c`, 19 Dec), at the freeze
(`811cc66`), at amendment 1 (`b1ce09f`) and at `4733979`, and it is the blob printed in section 13. Section 9 has
the same gap: its prediction P7 does not name P04 P1.

**What P04 P1 requires.** Its own spec (`M2/experiments/04_frequency_sweep/rev2/SPEC.md`, prediction P1) asks for
signals and q3 metrics identical (difference 0) to the ten 4 September files `M2_04_w<omega>.mat` and
`M2_04n_w<omega>.mat`. That is the kind of check section 8 describes, an exact comparison with an older archived
file, and it is the same kind as P03 P1, which section 8 lists. The likely cause is a row left out of the
section 8 table when the draft was written.

**How it is handled.**
1. `compare_R0.py` and `experiments.json` stay as frozen. The tool reads `x_gates`, so it will report P04 P1 as
   class X and will not count it in gate C4.
2. `RESULTS.md` reports P04 P1 as FAIL, cites this section, and gives the C4 result for MS02P04-rev2 under both
   readings: with P1 as class X (`experiments.json`) and with P1 counted (section 8 as written).
3. P04 P1 is not scored under prediction P7, because no prediction was written for it.

Nothing else changes: sections 6 to 10 stay as frozen, with their bounds, and so do the scripts, the models and
the outputs of the run. This note covers P04 P1 only. In particular, the FAIL of M1-CLOSE case A is not class X in
either file, and it stays a failure under section 10.

**Approval.** Asked in the Phase 1 thread on 21 Dec 2026, in the report on commit `4733979`, whether the mismatch
may be recorded as a dated note (amendment 2) before the comparison runs, with no bound, script or result changed.
Suhail typed "yes" in that thread at 08:00:49 UTC (13:30 IST). It covers this note and its commit. Any further
change comes back to him.

## 17. Amendment 3 (21 Dec 2026): the comparison tool stopped on an empty text field

**Order of events (21 Dec 2026, UTC).**
- 07:49: outputs of run attempt 2 committed and pushed from the laptop (`4733979`).
- About 07:50: Claude (cloud session) ran `compare_R0.py --commit 811cc66`, as frozen, on those outputs. It
  stopped with a Python error (`ValueError: The truth value of an empty array is ambiguous`, in `compare_flat`)
  on the first M2 file it read, `MS02P01_rev2_A.mat`. The tool prints its table only at its end, so what was
  seen was the error message alone; no comparison was written. The empty report folder it had made was deleted.
- 07:50 to 07:53: a read-only check of field kinds only (which fields are text in one file and not in the
  other, archive against new); the change below; its tests; and one run of the changed tool on the attempt 2
  outputs into a scratch folder, only to check that it finishes. What was seen of that run: the number of
  Python errors (0) and that a summary file existed. The folder was deleted unread.
- 07:53:26: request posted in the Phase 1 thread (quoted below).
- 08:00:49: Suhail typed "yes" in the thread.
- 08:02:12: Claude (laptop session), which had proposed in its report on `4733979` that the P04 P1 mismatch be
  recorded as "amendment 2", took the "yes" as the answer to that proposal and pushed section 16 (`bb1802f`).
  The cloud session's own commit of the tool change (`e292542`, not pushed; it also carried a P04 P1 note) was
  then no longer a fast-forward. Its tool change is carried here instead, unchanged except for the section
  number in a comment.

**The request the "yes" followed** (thread message of 07:53:26 UTC, word for word):

> **Please type "yes" to approve amendment 2, so I can run the comparison.**
>
> The run finished at 13:07 with all six experiments. Its outputs are on GitHub, and every file was checked on
> your laptop.
>
> The comparison script stopped before it compared anything. It choked on the computer-name field, which is
> empty on MATLAB Online. The spec already says that field is allowed to differ. The fix touches only that
> script and changes no rule or bound. I tested it without looking at any results.
>
> One result is already known: M1 closure case A failed again. The difference is 6e-13 N, against a 5e-15 N
> limit.

**How the approval is read.** Two proposals were put to Suhail as "amendment 2" before his "yes": the request
above, in the thread, and the P04 P1 note, in the laptop session's report. The "yes" is recorded as approving
both: section 16 (the note) and this section (the tool change the thread request describes). If Suhail meant
otherwise, a dated note here will say so and the comparison is withdrawn.

**Corrections to section 16** (its text is kept as committed). (1) "How it is handled", item 1, says
`compare_R0.py` stays as frozen: it changes as described below. The rest of item 1 holds: `experiments.json` is
unchanged, the tool reads `x_gates`, and P04 P1 is reported as class X and not counted in gate C4. (2) Its
"Approval" says the question was asked in the Phase 1 thread: it was asked in the laptop session's report; the
thread holds the request quoted above.

**Cause.** The field `R.prov.host`. The M2 scripts fill it with `getenv('COMPUTERNAME')` (`recover_load.m`), a
Windows variable: the archived files have `'DESKTOP-SO0ECD5'`, and on MATLAB Online (Linux) it is empty. In a
v7.3 file MATLAB stores an empty text as an "empty" dataset, which `registry/tools/matflat.py` reads as an empty
numeric array, so `compare_flat` compared a string with an array and Python could not decide. The read-only
check found this field, in 80 M2 files, and no other field that is text in one file and not in the other. `host`
has been in the `VOLATILE` set since the freeze (expected to differ). The self-test of section 6 (archive
against itself) could not show this, because both sides are the same file.

**The change (`compare_R0.py` only, `compare_flat`).** When a field is text in one file and not in the other:
an empty array opposite a text is read as the empty text and compared as text (so `R.prov.host` becomes a
volatile row, as the frozen rule intends); a non-empty array opposite a text is a C1 difference ("a string in
one file and a number in the other"), where before it would have stopped the tool. `matflat.py` (shared with the
registry checks) is not touched. Gates, bounds, the `VOLATILE` set, the R0 rules, the class X lists and the
predictions are as frozen.

**Can it change a PASS or a FAIL?** Not from FAIL to PASS. Without it the tool gives no result at all. With it,
`R.prov.host` is a volatile row (accepted, and left out of C1 and of bit-identity), which is what the frozen
`VOLATILE` set says. The new C1 branch can only add failures, and the read-only check showed it has nothing to
act on in these outputs. No bound or gate is involved.

**Tests (before any comparison result was seen; `compare_R0_tests.md`, test 5).** The self-test gives byte for
byte the same `summary.md`, `fields.csv` (13,339 fields, all six PASS) and printed output before and after the
change. Seven cases on made-up fields: a volatile text against an empty array, both ways round (volatile row, no
C1); a non-volatile text against an empty array (C1 "string differs"); a text against a number, volatile or not
(C1); equal texts and numbers (unchanged).

**Approval.** Suhail's "yes" of 08:00:49 UTC, read as above. It covers this amendment's commit and the
comparison run with the changed tool. Any further change comes back to him.

