# R0-M1M2-26b: run record

**Batch:** R0-M1M2-26b (spec `SPEC.md`, frozen at `811cc66`; amendments 1 to 3 at `b1ce09f`, `bb1802f`, `fc7f672`).
**Operator:** Claude (cloud session), through Claude in Chrome on Suhail's laptop Chrome (sonu_laptop), on
Suhail's MATLAB Online login (IIT KGP campus licence). Laptop checks through a Remote Control session on the
same laptop (read-only, except where stated).
**Platform:** MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2, GLNXA64, git 2.53.0, `tempdir` `/tmp/`.
Clone `/MATLAB Drive/shovel_dynamics`. Times are IST (UTC+5:30) unless marked UTC. MATLAB Online reports
`datetime('now')` in IST and file dates (`dir`) in UTC (see attempt 1).

## 1. Before the first smoke (20 Dec 2026)

- 16:00:53 UTC: Suhail typed "continue" (D3 approval of the draft `6ae972c`). Freeze commit `811cc66`, pushed
  from the laptop (bundle; 16:07 UTC Suhail typed "ok" for the bundle download).
- Clone state at session start: at `c4e031d` with one untracked file,
  `M2/experiments/08_held_out/rev2/P08B_addendum/MS02P08B_addendum_results.mat`, whose blob
  (`0a66572816ee1ff8d3c8755cbbfdb66b61d79e1a`) equals the tracked blob at `811cc66`. Moved aside, unchanged, to
  `/MATLAB Drive/p08b_logs/MS02P08B_addendum_results_untracked_copy_20Dec.mat`; then `git checkout --detach
  811cc66`; the file restored by the checkout hashes to the same blob.
- `extensions.worktreeConfig` was not set before the smoke.
- Git on MATLAB Drive is slow: first `git status` about 7 min; fetch and two statuses about 6 min; checkout
  about 4 min.
- Operator slip: one command line (git fetch/status text, no secrets) went into the MATLAB Copilot chat box
  instead of the command window, because the Copilot panel had focus. Copilot only explained it; nothing ran from
  it. The command was retyped in the command window.

## 2. Smoke 1 (20 Dec, 21:56:21 to 22:39:00 IST, stamp `20261220_215621`, commit `811cc66`)

PASS by section 5's rule. R0-G0: all 12 commits in HEAD's history; release, products, licence, Java, git, clean,
no shadowing, no model loaded, space, FROZEN: all PASS. Every experiment: worktree at its run commit, clean, no
outputs present; R0-G1 MD5s PASS; every model loaded from the worktree; worktree clean after loading; dummy file
copied and verified; worktree removed. Log 89 lines: 0 FAIL, 0 STOP, 0 "error", 38 PASS lines, 15 model lines
all "warning: none".

| Experiment | Run commit | Model MD5s (R0-G1) | Smoke time |
|---|---|---|---|
| M1-CLOSE | `7e26eba` | ShovelSimulatorr2025b 6d413436…, _M1C bb18f3b0… | 54.5 s |
| MS02P01-rev2 | `523a944` | M2_LoadInjection f17dcb99…, _ExactDamping 571cf954… | 34.9 s |
| MS02P02-rev2 | `f3353b4` | f17dcb99…, 571cf954…, _Fxy 0f2f8a8b… | 30.5 s |
| MS02P02-rev3 | `7c99be7` | _FxInd 82a781c4…, _Fxy 0f2f8a8b… | 33.8 s |
| MS02P03-rev2 | `34eacb2` | f17dcb99…, 571cf954…, 0f2f8a8b… | 33.0 s |
| MS02P04-rev2 | `ad90608` | f17dcb99…, 571cf954…, 0f2f8a8b… | 29.6 s |

Model settings read back: M1 RelTol 1e-3, StopTime 30, Refine output; M1C ode15s, RelTol 1e-3, StopTime 30.0;
all 13 M2 model loads RelTol 1e-3, StopTime 30, specified output times. `CompiledSolverName` after a compile
without simulation reads `VariableStepAuto` for the auto-solver models (the solver actually used is known only
after simulating; observation). Each worktree took about 6 min to create.

Missed in smoke 1 (found later, see section 4): its `MANIFEST.csv` shows `written_this_run` = 0 for the six dummy
files, which were written after `t0`. No smoke rule read that column.

Smoke log copied to `/MATLAB Drive/r0_logs/R0_smoke_20261220_215621/` (14 files, 15,769 bytes).

## 3. Run attempt 1 (20 Dec, from 22:42:49 IST, stamp `20261220_224249`, commit `811cc66`): technical stop

- 22:41: `exit` ended the smoke session; a fresh session was opened.
- 22:42:49: `run_R0_batch('run')`. R0-G0 all PASS (HEAD `811cc66bf2f747b37fca56acfe27256bcab4b739`), 6.5 min on
  the cold session.
- M1-CLOSE (header 22:49:22): worktree at `7e26eba` clean; R0-G1 PASS. The closure script (started 22:54:50) ran
  to its end: its G0 PASS; its G1 prints "MD5 … = unavailable" for both models (it uses Windows `certutil`;
  the driver's R0-G1 had checked both); G2 PASS; summary "G2 PASS | A FAIL | B PASS | C PASS | D PASS".
  Case A: N = 365, RMSE 1.3516e-06 N m / 8.2262e-11 N (archived 8.1639e-11 N; criterion ±5e-15 N), estimates
  m 54,300.000000, c −1.32000000, Izz 287,900.0000, fv3 3,800.000024, fc3 9.429e-13 (archived 1.111e-11).
  The driver line: "M1-CLOSE PASS in 50.3 s; 6 files copied …; all copies verified: FAIL", then "worktree KEPT"
  (the cause is defect 1 below).
- MS02P01-rev2 header 22:55:39, worktree being built. The laptop's network connection dropped (Windows network
  log: 22:56:26 for 2 s, 22:57:14 for 30 s, 23:01:18 for 2 s; the log does not name the adapter; the wired USB
  adapter was the only one connected). Correction: SPEC section 15 says "the laptop's wired USB network adapter
  dropped"; the log supports "the network connection dropped", with the adapter inferred.
- About 22:59: MATLAB Online dialog "Session Disconnected … poor internet connection or inactivity … will
  disconnect in 56 seconds". The operator clicked the dialog's close (x); the tab then showed the MATLAB Login
  page: the session had ended. A new session opened at about 23:02 had no run in it. Technical stop during
  MS02P01-rev2's worktree build; no MS02P01 script had started.
- Laptop at 23:04: 754 MB of 7.8 GB free (9 %), Antigravity about 0.9 GB, Edge 0.5 GB; no sleep event.

## 4. Defects found and amendment 1 (20 Dec, 23:07 to 23:15 IST)

State of `out/` in a fresh session (23:07): `MANIFEST.csv` 0 bytes and `R0_batch_run_log.txt` 0 bytes (dated at
their opening), the six M1-CLOSE outputs and its console (7,600 bytes) whole, `MS02P01-rev2_console.txt`
0 bytes. Tests (fresh session, temporary files only):
- TZTEST 23:08:45: a file written just after `t0 = datenum(datetime('now'))` has a `dir` date 5.5000 h before
  `t0` (defect 1).
- CLKTEST 23:11:57 in `tempdir`: with `t0` from a marker file's `dir` date, a file written 1.5 s later reads
  +2.000 s (written), a file written 3 s earlier reads −3.000 s (not written); with the old `t0` both read not
  written. `dir` dates are whole seconds.
- APPTEST (scratch folder on MATLAB Drive, deleted): within a session `dir` shows the bytes of a file written
  through an open handle; so the empty files after the stop are files that were still open when the session
  ended (defect 2).

17:41 UTC: Suhail asked to type A (amend, smoke again, run all six from the start) or B (restart at MS02P01
unchanged). 17:45:23 UTC: Suhail typed "a". Amendment commit `b1ce09f` (SPEC section 15 and the driver only),
pushed from the laptop (bundle check: 5,027 bytes, SHA-256 16c98c9b…539a1; FETCH_HEAD `b1ce09f`, parent
`811cc66`; push fast-forward, no force).

Attempt 1's `out/` moved unchanged to `/MATLAB Drive/r0_logs/R0_run_attempt1_STOPPED_20261220_224249/` (the
session ended during the move command at 23:18; checked on 21 Dec at 11:23: `out/` gone, all 10 files there with
the same sizes and dates as at 23:07).

## 5. Laptop between attempts

- 23:20: memory 566 MB free; Suhail closed Antigravity (memory then about 2.6 GB free).
- 23:26: battery 6 % and not charging; the laptop slept at 23:32 (battery empty) and was next used on 21 Dec at
  10:54; it slept again at 10:55 (battery) and 11:16 to 11:18 (idle).
- 21 Dec 11:22: charger in (51 %, charging); Keep Awake started from Suhail's desktop shortcut (by the laptop
  session); laptop on Wi-Fi (5 GHz, 79 %) since 11:20:04, USB adapter disconnected; 779 MB free; Suhail asked to
  close Brave and Edge.
- 05:50:22 UTC (11:20 IST) 21 Dec: Suhail typed "CONTINUE".

## 6. Smoke 2 (21 Dec, 11:32:19 to 12:16:35 IST, stamp `20261221_113219`, commit `b1ce09f`)

- New session about 11:22; move check (section 4); `git fetch origin claude/project-thread-azacd6` and
  `git checkout --detach b1ce09f` (11:24 to 11:32): HEAD `b1ce09f4c43b4f35a179d6a0affb50f706f174b2`, status clean.
- 11:32:19: `run_R0_batch('smoke')`. New clocks line: `datetime now 21-Dec-2026 11:32:19 | UTC 06:02:19 |
  file-system clock 06:02:19` (the file-system clock is UTC, as `dir` dates are).
- PASS by section 5's rule and section 15's added rule. R0-G0 all PASS (HEAD `b1ce09f`). Every experiment as in
  smoke 1 (same R0-G1 hashes; worktrees clean after loading, removed). Log 89 lines: 0 FAIL, 0 STOP, 0 "error",
  38 PASS, 15 model lines all "warning: none".
- `MANIFEST.csv`: `written_this_run` = 1 for all six dummy rows (smoke 1: 0). Amendment 1's clock change works.
  The log and manifest are complete (written line by line).

| Experiment | Smoke 1 | Smoke 2 |
|---|---|---|
| M1-CLOSE | 54.5 s | 56.6 s |
| MS02P01-rev2 | 34.9 s | 41.1 s |
| MS02P02-rev2 | 30.5 s | 36.9 s |
| MS02P02-rev3 | 33.8 s | 28.7 s |
| MS02P03-rev2 | 33.0 s | 30.9 s |
| MS02P04-rev2 | 29.6 s | 34.5 s |

Smoke log copied to `/MATLAB Drive/r0_logs/R0_smoke_20261221_113219/` (14 files, 15,916 bytes; names and MD5s of
the copy equal the source). No file changed, so the run followed (section 15, step 3).

## 7. Run attempt 2 (21 Dec, 12:19:37 to 13:07:30 IST, stamp `20261221_121937`, commit `b1ce09f`)

- 12:17: `exit` ended the smoke session; a fresh session was opened.
- 12:19:37: `run_R0_batch('run')`. Clocks: now 12:19:37, UTC 06:49:37, file-system clock 06:49:37. R0-G0 all
  PASS (HEAD `b1ce09f`). No technical stop; the laptop stayed on Wi-Fi and charger.
- Batch log 68 lines: 0 FAIL, 0 STOP, 0 worktrees kept, 6 removed. `MANIFEST.csv`: 96 rows, all `expected`
  (0 unexpected), `written_this_run` = 1 for 96, `copy_ok` = 1 for 96.

| Experiment | Header | Driver time | Files | Script summary (as printed) |
|---|---|---|---|---|
| M1-CLOSE | 12:26:43 | 56.3 s | 6 | G2 PASS, A FAIL, B PASS, C PASS, D PASS |
| MS02P01-rev2 | 12:33:26 | 20.5 s | 4 | G1, G2, A1, A2, B1, B2, B3 all PASS |
| MS02P02-rev2 | 12:39:34 | 35.9 s | 7 | G1 PASS, G2 PASS, A1 FAIL, B1, Bp1, C1, D1, D2 PASS |
| MS02P02-rev3 | 12:45:48 | 25.1 s | 11 | G1 PASS, G2 PASS, P1 FAIL, P2 to P5 PASS |
| MS02P03-rev2 | 12:52:39 | 66.0 s | 26 | G1 PASS, G2 PASS, P1 FAIL, P2 to P9 PASS |
| MS02P04-rev2 | 13:00:04 | 107.1 s | 42 | G1 PASS, G2 PASS, P1 FAIL, P2 onward PASS (full line in its console file) |

Values read from the screen during the run (the console files in `out/` are the record):
- M1-CLOSE case A: same verdict and numbers as attempt 1 (prismatic RMSE 8.2262e-11 N against the criterion
  8.1639e-11 ± 5e-15 N). Case D relative errors m −0.0010 %, c −0.0056 %, Izz −0.1494 %, fv3 +3.6258 %,
  fc3 −2.5313 %.
- MS02P01-rev2: case A max|e3| 1.999550e-06 and max|e4| 2.910383e-10, both equal to the archive as printed;
  case B max|e3| 1.862645e-09 N m; relative q3 floor 6.555e-16.
- MS02P02-rev2 A1 (digit match against the archive): q3 slope and both maxAbsErr PASS; the d4 slope FAILS
  (both print −1.0000000000e+00, so they differ beyond the printed digits; `MS02P02_rev2_log.txt` line 19); the
  intercepts, 1−R² and NRMSE differ in the trailing digits (e.g. q3 intercept −2.4638322929e-07 against
  −2.4637584443e-07). (Corrected after `d96cd2a`; see section 10.)
- MS02P02-rev3 P1: new E0 against archived rev2 D, max difference 1.63e-09 N m (tau3, e_tau3), 2.33e-10 N (f4,
  e_f4), 0 for the kinematics.
- MS02P03-rev2: P3 FXY_XY 1000 kN max error 7.916e-09 N m (bound 1e-8, equal to the archive); P6 saddle against
  P04 rev2 max|diff| 0; P7 crowd against job 119 max relative difference 1.40e-06, H/V 261.1; P9 min |det_H|
  26.2818. (A Mechanics Explorer window opened during P03; it was not touched.)

Which script gates are "class X" (exact-equality checks across releases, reported only) and what the run means
against the archived runs is set out by `compare_R0.py` and `RESULTS.md`, not here.

## 8. Transfer to the repository (spec step 4, 21 Dec)

- In the run session: `out/`, attempt 1's folder and both smoke logs staged in `/tmp/r0_transfer/` with
  `R0_TRANSFER_MD5.txt` (MD5, bytes and path of each of the 142 files, by `Simulink.getFileChecksum`); zipped to
  `R0_M1M2_26b_results_20261221.zip`: 31,537,781 bytes, MD5 `8417a837b6f5554c5bc9c1873d52abc6`; 142 files,
  42,296,741 bytes unzipped (`out/` 104, `attempt1_stopped/` 10, `smoke_logs/` 28). Copy in
  `/MATLAB Drive/r0_logs/` (same size and MD5), downloaded with Chrome (Files panel); the file on the laptop is
  dated 13:15:41 IST and was checked there by 13:17. (Corrected after `d96cd2a`; see section 10.)
- Laptop (Remote Control session, 21 Dec, approved by Suhail's "CONTINUE" with spec step 4): the downloaded zip
  has the same size and MD5; unzipped to a new folder outside the repository: 143 files (the 142 listed and the
  list), every listed file the same size and MD5, no unlisted file. `out/MANIFEST.csv`: 96 rows, each file's MD5
  equal to `md5_copy` and `md5_worktree`, `written_this_run` 1, `copy_ok` 1 (M1-CLOSE 6, MS02P01-rev2 4,
  MS02P02-rev2 7, MS02P02-rev3 11, MS02P03-rev2 26, MS02P04-rev2 42). Copied into this folder and checked again
  (142 of 142). No file ignored by git; the 45 text and CSV files are LF in git and on disk (the other three are
  attempt 1's empty files). Commit `47339793b6d19905bd43b2b2766c5d19de984171` (143 files added, nothing else
  changed, parent `b1ce09f`), pushed fast-forward; `main` unchanged at `9534145`.

## 9. Comparison (21 Dec)

- About 07:50 UTC: `compare_R0.py --commit 811cc66`, as frozen, stopped with a Python error on the first M2 file
  before writing any comparison (`R.prov.host`, empty on MATLAB Online). Fix written and tested; asked for a typed
  yes in the thread at 07:53:26 UTC; Suhail typed "yes" at 08:00:49 UTC. The laptop session had meanwhile
  recorded the P04 P1 note as amendment 2 (`bb1802f`, 08:02:12 UTC); the fix went in as amendment 3 on top of it
  (`fc7f672`, pushed 08:08 UTC). SPEC sections 16 and 17 give the order of events and the approval.
- 08:09:03 to 08:09:15 UTC: `compare_R0.py --commit 811cc66` from `fc7f672` (tool blob
  `e1a0cbedf726fe14192d838ec367d4c7610f2192`; section 13 lists the frozen blob, replaced by amendment 3). Exit
  code 1 (not all reproduced). Report `comparison/summary.md`, `comparison/fields.csv` (13,339 rows). C0 to C3
  pass for all six; C4 fails for M1-CLOSE (`S.pass.A` false). Results: `RESULTS.md`.
- Repeatability (section 15): `compare_R0.py --pair` of attempt 1 against attempt 2 for the five M1-CLOSE `.mat`
  files: identical except the `date` string.

## 10. Corrections after commit `d96cd2a` (21 Dec 2026)

Found by the laptop check of `d96cd2a` at its push (21 Dec, about 13:50 IST). None changes a result, a gate or a
prediction verdict.

| Where | Text in `d96cd2a` | Corrected | Evidence |
|---|---|---|---|
| Section 7, MS02P02-rev2 | "slopes, maxAbsErr equal" | q3 slope and both maxAbsErr pass; the d4 slope fails beyond the printed digits | `out/MS02P02-rev2/MS02P02_rev2_log.txt` line 19, "A  d4 slope ... FAIL" |
| Section 8, zip download | "at about 13:25" | file dated 13:15:41 IST on the laptop, checked by 13:17 | laptop file time of `R0_M1M2_26b_results_20261221.zip` |
| `RESULTS.md`, P7 row | P02 rev2 A1 differences listed without the d4 slope | d4 slope added | same log line |
| `registry/EXPERIMENTS.csv`, M1-CLOSE note | "R001, R002 and the 374-point solver grid reproduce exactly or within 1e-13" | grid exactly; R001 within 8.6e-14 relative; R002 within 1.2e-13 absolute (3.3e-12 relative) | `comparison/summary.md` lines 17 and 18 |
| `registry/ARTEFACTS.csv` | four new files listed with commit `989375e`, a local commit replaced before the push | first commit `d96cd2a` | `git log --diff-filter=A` |
