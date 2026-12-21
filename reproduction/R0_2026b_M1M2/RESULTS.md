# R0-M1M2-26b: results

**Batch:** reproduce M1-CLOSE and MS02P01-rev2, P02-rev2, P02-rev3, P03-rev2, P04-rev2, unchanged, on MATLAB
Online R2026b (spec `SPEC.md`, locked at `811cc66`; amendments 1 to 3 at `b1ce09f`, `bb1802f`, `fc7f672`).
**Run:** attempt 2, 21 Dec 2026, 12:19:37 to 13:07:30 IST, stamp `20261221_121937`, commit `b1ce09f`; outputs
committed unchanged in `4733979` (`out/`, `MANIFEST.csv`). How it ran: `RUN_RECORD.md`.
**Comparison:** `compare_R0.py --commit 811cc66`, run on 21 Dec at 08:09 UTC from `fc7f672` (tool blob
`e1a0cbedf726fe14192d838ec367d4c7610f2192`, amendment 3); report `comparison/summary.md`, every field of every
file in `comparison/fields.csv` (13,339 rows). Evidence class of every experiment: VER-MM (section 12).

## 1. Answer

**Not reproduced, by the rule of section 9: five of the six experiments pass every gate; M1-CLOSE fails C4.**

| Experiment | C0 complete | C1 structure | C2 registry | C3 signals | C4 script verdicts | Reproduced | Bit-identical |
|---|---|---|---|---|---|---|---|
| M1-CLOSE | PASS | PASS | PASS | PASS | **FAIL** | **no** | no |
| MS02P01-rev2 | PASS | PASS | PASS | PASS | PASS | yes | no |
| MS02P02-rev2 | PASS | PASS | PASS | PASS | PASS | yes | no |
| MS02P02-rev3 | PASS | PASS | PASS | PASS | PASS | yes | no |
| MS02P03-rev2 | PASS | PASS | PASS | PASS | PASS | yes | no |
| MS02P04-rev2 | PASS | PASS | PASS | PASS | PASS (see 3) | yes (see 3) | no |

**Why M1-CLOSE fails.** Its own check of case A (`run_M1_closure.m` lines 61 to 62 at `7e26eba`) requires the
crowd-channel forward RMSE to be within ±5e-15 N of 8.1639e-11 N. On R2026b it is 8.2262e-11 N, 6.23e-13 N away
(`out/M1-CLOSE/M1_closure_log.txt`, line "A"; `run_A_M1.mat`, `results.fwd_prismatic.RMSE`). Every other part
of case A passes: N = 365, m, c, I_zz and f_v3 within 1.29e-13 relative of the 2026-07-30 reference, f_c3
9.4e-13 (archived 1.1e-11; truth 0), saddle RMSE 1.3516e-06 N m. Cases B, C and D pass.

**What the failing number is.** The crowd channel of M1 has no model error, so its forward RMSE is round-off: 8e-11 N
against a crowd force of order M_d g = 5.3e5 N, about 1.5e-16 of it. The tolerance of 5e-15 N is 6e-5 of the RMSE
itself and so below the change that a different platform's rounding makes in it. This is the same kind of finding
section 9 (P5) foresaw for P03 P3, here in M1. The value 8.2262e-11 N is also the one in the 2026-07-07 Stage-1
archive (`research_log.md`, entry of the M1 closure). Under section 10 this is a failure, recorded as one; no
bound is changed and nothing is rerun. Whether the closure criterion should be restated is an M1 finding for
Suhail (M1-13 in the M1 findings status draft), not part of this batch.

**What did reproduce in M1-CLOSE.** The solver grid: all 374 points identical (max difference 0 s, bound 1e-9 s),
so the M1-12 worry that the solver might choose a different grid on R2026b did not happen. The registry numbers:
R001 (case B I_zz 125,803.58017979271 against 125,803.58017980347 archived) and R002 (case D f_v3 error
0.0362577778351 against 0.0362577778350), both PASS. The 68 numeric fields of M1-CLOSE that are not bit-identical
are all round-off-sized: covariances and standard errors of the identification, RMSEs of residuals that are
round-off, and f_c3 near 0 (`comparison/fields.csv`).

## 2. Predictions (section 9)

| | Prediction | Result | Numbers and source |
|---|---|---|---|
| P1 | All six run to the end; no STOPPED, no R0-G1 failure | **PASS** | batch log `out/R0_batch_run_log.txt`: 0 STOP, 0 FAIL, 6 worktrees removed; all R0-G1 MD5s PASS |
| P2 | C0 and C1 pass for all six, run-commit strings equal | **PASS** | `comparison/summary.md`; MANIFEST 96 rows, `written_this_run` 1, `copy_ok` 1 |
| P3 | C3 passes for all six; most `.mat` files not bit-identical; largest physics-signal difference near 1e-13 of peak | **FAIL in the size** | C3 PASS; 0 of 90 `.mat` files bit-identical. The largest physics-signal difference is 1.17e-15 of peak (`MS02P03_rev2_FXY_XY_1000kN.mat`, `R.sig.tau3_meas`, 6.52e-9 N m on 5.58e6 N m), about 100 times smaller than predicted. 1,280 of 1,440 physics signals and all 81 time grids are identical; only the measured efforts `tau3_meas`, `f4_meas` differ. Residuals: largest 0.13 of the bound (`R.sig.e_tau3`, same file, 7.45e-9 N m against 5.58e-8 N m) |
| P4 | C2 passes for all six with the R0 rules; for R003, R004, R011, R012 the registered check may fail | **PASS** | C2 PASS for all 18 checks. The four round-off entries are not only within the R0 rules but equal to the archive: R003 and R011 differ by 0; R004 = 1.862645149230957e-09 N m and R012 = 7.916241884231567e-09 N m, the archived values. Their registered checks pass too |
| P5 | C4 passes for all six; least-margin tests P03 P3 and P03 P4 pass | **FAIL** | M1-CLOSE C4 fails (section 1). P03 P3: 7.916e-09 N m against 1e-8, the archived value. P03 P4: ED/remainder ratios 0.89, 0.89, 0.89, 0.90, 1.16, 0.93, each line identical to the archived log |
| P6 | M1: same 374-point grid within 1e-9 s, N = 365, cases A to D PASS | **FAIL (case A)** | grid identical (difference 0), N = 365, B to D PASS; case A FAIL as in section 1. The part called least certain held; the round-off tolerance did not |
| P7 | Class X: P01 A1, P02 rev2 A1, P02 rev3 P1, P03 P1 false; P03 P6, P04 P2 uncertain | **FAIL (P01 A1)** | P01 A1 **true** (max residuals exactly equal (`==`) to the original P01 file: 1.999550e-06 N m and 2.910383e-10 N); P02 rev2 A1 false (d4 slope beyond the printed digits; intercepts, 1 − R², NRMSE in the trailing digits; d4 slope added after `d96cd2a`, `RUN_RECORD.md` section 10); P02 rev3 P1 false (1.63e-09 N m, 2.33e-10 N); P03 P1 false; P03 P6 true; P04 P2 true |

P04 P1 is false and is not scored under P7 (section 16).

## 3. MS02P04-rev2 under both readings of class X (sections 16 and 17)

`experiments.json`, which `compare_R0.py` reads, lists P1 and P2 as class X for MS02P04-rev2; section 8's table
lists P2 only. P04 P1 asks for the ORIG signals and q3 statistics to be `isequal` to the ten 4 September files made
on the lab PC; on R2026b all ten lines read FAIL (`out/MS02P04-rev2/MS02P04_rev2_log.txt`, lines 46 to 55).

| Reading | P04 C4 | P04 reproduced |
|---|---|---|
| `experiments.json` (as the tool ran) | PASS | yes |
| Section 8 as written (P1 counted) | FAIL | no |

The answer of section 1 does not depend on it: M1-CLOSE fails either way.

## 4. Repeatability on R2026b (section 15)

Attempt 1 (20 Dec, stopped after M1-CLOSE) and attempt 2 (21 Dec) ran M1-CLOSE at the same commit on the same
platform. Field by field (`compare_R0.py --pair`), all five `.mat` files are identical except their `date` string,
and the logs differ only in their first line (the start time). Case A's 8.2262e-11 N is the same in both. So the
R2026b result is deterministic; the difference from the archive comes from the platform, not from the run.

## 5. What may be claimed, and what may not

May be claimed (VER-MM, section 12):
- MS02P01-rev2, P02-rev2, P02-rev3, P03-rev2 and P04-rev2 reproduce on MATLAB Online R2026b (Linux) within the
  bounds of section 6; every registry number of these five experiments (R003 to R018) reproduces, the four
  round-off entries exactly. R2026b results can be compared with these archives directly.
- For M1-CLOSE, the quotable numbers (R001, R002) and the 374-point solver grid reproduce.

May not be claimed:
- That the batch, or M1-CLOSE, is "reproduced": the frozen rule says no, because case A's check fails.
- Any validation against the real shovel: all six are VER-MM (same equations make and estimate the data).
- Anything about the 19 Nov M1 findings (M1-01 and others), which this batch does not address.

Open item for Suhail: whether the M1 closure's case A criterion (±5e-15 N on a round-off RMSE) should be restated
in a corrected M1 record (an R1 decision with its own spec), or left as it is with this result noted. Until then
M1-CLOSE keeps its archived 2 Dec verdict, with this dated R2026b result beside it.

## 6. Records

- `out/`: outputs, consoles, batch log, `MANIFEST.csv` (commit `4733979`); `attempt1_stopped/`, `smoke_logs/`.
- `comparison/summary.md`, `comparison/fields.csv`: the comparison as printed by the tool.
- `RUN_RECORD.md`: smokes, both attempts, transfer, comparison.
- Registry: `EXPERIMENTS.csv` row `R0-M1M2-26b`, `RUNS.csv` rows for both smokes and both attempts, dated notes on
  the six experiments' rows. `research_log.md` entry of 21 Dec 2026.
