# MS02P05 rev3 (R1): configuration maps and Simscape spot checks on MATLAB R2026b, with a same-session reference for the read-back

**LOCKED SPECIFICATION** (21 Dec 2026, after Suhail's typed yes; section 13). Draft `acd552d`; nothing was run before the lock.
**Date:** 2026-12-21. **ID:** `MS02P05-rev3`. **Run kind:** R1 (corrected revision of `MS02P05-run1118`).
**Plan:** master plan "Full re-audit and rerun of all milestones", Phase 1, P05 ("decide after audit").
**Decision:** Suhail chose "Corrected rerun (R1)" on 21 Dec 2026 at 09:11:51 UTC (card "Choose how to rerun
the P05 configuration sweep on R2026b"), against "Unchanged rerun (R0)" and "No rerun".
**Evidence class:** VER-MM (the Simscape plant is checked against the rigid model equations it was built
from). **Paper:** A. **Folder:** `M2/experiments/05_configuration_sweep/rev3/`. Written by Claude (cloud
session); to be run by Claude through Claude in Chrome on Suhail's MATLAB Online login, after his typed yes.

---

## 1. Why

`MS02P05-run1118` (18 Nov, lab PC, MATLAB R2025b Update 5, commit `15d918e`, results `d28d698`) is sound: the
P05 audit (`M2/audit/MS02P05_audit_2026-12-20/AUDIT.md`) recomputed every quoted number from the saved files.
But it has never been reproduced (finding P05-6: the 20 Nov lab-PC rerun stalled three times), and the
committed script cannot be reproduced on the platform all new runs use (decision D4, MATLAB Online R2026b):

- Its acceptance (a) checks that the model copy `M2_LoadInjection_P05.slx`, with the handle trajectory set
  back to the original (A_q3 = 15 deg, B_q3 = 45 deg), gives the original model's result. It does so by
  comparing the read-back with the file `M2/experiments/02_known_load/M2_100kN_0p1111Hz_sp1p50.mat`, made
  on R2025b, in all 18 printed metrics, including 1 − R² to seven digits. If any digit differs, the script
  prints STOP and runs **none of the ten spot checks** (lines 252 to 296 at `15d918e`).
- 1 − R² here is about 1e-24 (q3) and 1e-30 (d4): pure round-off. The R0 batch (`R0-M1M2-26b`, 21 Dec) ran
  the same simulation as the read-back on R2026b (MS02P02-rev2 case A; on R2025b the two are identical in all
  20 saved signals). Its 1 − R² prints as 7.673420e-24 and 1.630673e-30, against 7.673389e-24 and
  1.852886e-30 in the file; the other 16 metrics print the same.
- Run in GNU Octave on those saved results, the committed (a) block prints `DIFFERENT` for exactly these two
  metrics, then `(a) -> FAIL` and `Spot checks are not run.` (`code_tests/test_a_committed_output.txt`).

So the check tests the platform, not the model copy (audit finding P05-10). On one platform it does what it
was written for: it shows that the copy is connected and otherwise unchanged. rev3 keeps that meaning by
taking the reference from the same session.

## 2. Question

Run on MATLAB R2026b, with acceptance (a) referred to the original model run in the same session, does P05
give the 18 Nov result: Part 1 maps, acceptance (a) to (d), predictions P1 to P6, and the ten spot checks,
and how close is every saved number and signal to the 18 Nov files?

## 3. What changes, and what does not

The rev3 script `M2/scripts/run_MS02P05_rev3.m` is the committed script's text with these changes, each
marked `rev3` in the file (`git diff --no-index` against the script at `15d918e` shows all of them):

| Change | Why |
|---|---|
| (a): the read-back is compared, in the same 18 printed metrics with the same function `local_compare`, with a run of the original model `M2_LoadInjection.slx` made in this session with the settings read from the baseline file (`MS02P05_<stamp>_baseline.mat`). The control run must differ from that run. | section 1 |
| (a): before that, the original model's MD5 must be `f17dcb99da107e28bae416fc79d4f5ec`, the model MS02P01 to P04 rev2 and the R0 batch ran | the new reference must be the original model |
| Reported in the log and in `R.acc_a`, not gates: the comparison with the R2025b file (`identical_to_R2025b_file`, `table_R2025b_file`) and whether the read-back's signals and time base equal the reference run's bit for bit (`signals_identical_to_reference`); also `reference`, `reference_md5` | keeps the platform comparison visible |
| Output folder `rev3/` instead of `rev2/`; function name; header; "rev3" in the first log line and the summary banner | the 18 Nov files stay untouched |

Not changed: the grid (q3 −60:1:70 deg, d4 4.0:0.1:11.0 m), the envelopes, Part 1 and its predictions P1 to
P5, the ten spot centres, every amplitude, rate, trim, stop time and tolerance (RelTol 1e-10, AbsTol 1e-12),
the factor 10 and the Module-01 floors read from `M2_null.mat`, (b), (c), (d), P6, the rule that a failed (a)
stops Part 2, and the file names.

Inputs (checked 21 Dec, unchanged since `15d918e` unless stated): `M2_LoadInjection_P05.slx` (MD5
`436423ca4790698bf4d334679df6ccc4`, matches its receipt `M2_LoadInjection_P05_BUILD.txt`),
`M2_LoadInjection.slx` (`f17dcb99da107e28bae416fc79d4f5ec`), `M2_100kN_0p1111Hz_sp1p50.mat`, `M2_null.mat`,
`M2_formal_svd_summary.mat` and the 12 files of the (d) code check. Two read files did change, without effect
on P05: `M2/scripts/recover_load.m` (`389d1f0`, `43b8592`) gained the options `FxFrequency` and `FxPhase`;
P05 never sets them, so every computed value is as before, and each saved file gains the two empty fields
`R.opt.FxFrequency` and `R.opt.FxPhase`. `M1/scripts/shovel_params.m` (`fc5a46d`) gained the M1/M1C flags;
the values P05 reads (g 9.80665, x_ref 1.50 m, L_COG 2.82 m, c −1.32 m) are unchanged.

## 4. The run

13 Simscape runs of 30 s, each analysed by `recover_load.m`: the baseline (original model, the baseline file's
settings), the read-back (copy, A_q3 15 deg, B_q3 45 deg), the control (copy, A_q3 10 deg), and the ten spot
checks (copy, A_q3 2 deg, A_d4 0.25 m, omega_traj 0.5 rad/s, 100 kN vertical, trim 0 s; centres q3 −40, −20,
−10, −3, 0, 10, 20, 45 deg at d4 7.3 m, and q3 0 at d4 4.5 and 8.5 m). The 18 Nov run took about 20 s on the
lab PC (log stamp 14:59:54, last spot saved 15:00:11). Outputs, all in `rev3/`, 19 files: `MS02P05_<stamp>.mat` (summary), `MS02P05_log_<stamp>.txt`,
`MS02P05_map1..4_<stamp>.png`, and `MS02P05_<stamp>_<case>.mat` for the 13 runs.

## 5. Acceptance (the script's own; validity of the module)

(a) the read-back equals the same-session reference in all 18 printed metrics, the control differs from it in
q3 1 − R², and the control's slopes print −1.000000; (b) at all ten centres slope −1.000000 on both channels and
max |error| / max |model effort| ≤ 10 × the Module-01 relative floor of that channel; (c) the zero of det lies
within 1 deg of q3 = 0 for every d4 column; (d) the 12-case code check within 1 %. Predictions P1 to P6 as in
the frozen module 05 spec; a refuted prediction is a result.

## 6. Predictions (written before the run)

| | Prediction | Reason |
|---|---|---|
| Q1 | (a) PASS, and the read-back's 20 signals and time base equal the reference run's bit for bit | on R2025b the 18 Nov read-back equals both the baseline file (audit, section 3) and MS02P02-rev2 case A (checked 21 Dec) bit for bit in all 20 signals and the time base; in rev3 copy and original run on one platform |
| Q2 | The baseline file equals the R0 batch's `out/MS02P02-rev2/MS02P02_rev2_A.mat` bit for bit in every signal and the time base; its 1 − R² prints as 7.673420e-24 (q3) and 1.630673e-30 (d4) | same model, settings and platform; the R0 run attempts 1 and 2 were identical. **Least certain**: if MATLAB Online has moved to a later update since 21 Dec, round-off may differ |
| Q3 | Against the R2025b file (report), exactly 2 of the 18 metrics differ: q3 and d4 1 − R² | section 1 |
| Q4 | K2 passes; Part 1 numbers identical or within about 1e-15 of their largest value | Part 1 is arithmetic on exact grid values; θ_W on q3 = 0 is exactly 0 on any platform (parallel vectors give num/den = 1 exactly) |
| Q5 | (b) 10 of 10, P6 holds, OVERALL acceptance PASS; the largest err/eff stays the d4 channel near 1.2 × its floor (18 Nov: 7.83e-16 against 6.461e-16) | round-off-sized changes cannot reach the factor 10 |
| Q6 | K3 passes; only `tau3_meas` and `f4_meas` (and the residuals made from them) differ from the 18 Nov spot files, at most about 1e-15 of peak | the R0 batch's pattern on the same model family (largest 1.17e-15 of peak) |

## 7. Comparison with the 18 Nov run (fixed now, before any result is seen)

`compare_P05_rev3.py` (this folder) reads the 18 Nov files from git at `d28d698` and the new files from this
folder, reads the new stamp as the old one inside strings (case names carry it), and writes
`comparison/summary.md` and `comparison/fields.csv`. It reuses the R0 batch's `compare_flat` and signal bounds
from `reproduction/R0_2026b_M1M2/compare_R0.py` (imported, not changed).

| Gate | Passes when |
|---|---|
| K0 complete | the 19 files of section 4 are present under one stamp, and no other `MS02P05_*` file |
| K1 verdicts | every acceptance and prediction flag of the new summary is true: `allAcceptancePass`, `acc_a` to `acc_d` `.pass`, `acc_a.readback_identical`, `control_differs`, `control_slopes_ok`, `predictions.P1` to `P6`, every `spot.pass` |
| K2 summary numbers | every number of the summary file within 1e-9 × the archived largest \|value\| of that field (exact where that is 0). Round-off fields are reported only: `maps.det_closed_reldiff`, `predictions.P3.d4_dependence`, `acc_d.table.reldiff`, and the spot table's `intercept`, `oneMinusR2`, `relMaxErr`, `rel` (the script's own (b) tests the last two) |
| K3 signals | for the read-back, the control and the ten spots: every `R.sig` channel within 1e-9 × its archived peak, `e_tau3`/`e_f4` within 1e-14 × the peak of `tau3_meas`/`f4_meas`, `R.t` within 1e-12 s (the R0 bounds; reasons in `reproduction/R0_2026b_M1M2/SPEC.md` section 6) |
| K4 structure | same fields and shapes, except the rev3 additions (the `R.acc_a` fields of section 3, of which `reference`, `reference_md5`, `signals_identical_to_reference` and `identical_to_R2025b_file` must be present, and the two empty `R.opt` fields); every string equal except those that record when, where and by what (date, MATLAB version, host, paths, git fields of `recover_load`, stamp); run settings `R.opt.*` and `R.params.*` exactly equal; `R.commit` equals the lock commit |

Reported, not gates: the printed read-back table (class X: rev3 compares with a different reference, so its
"base" column is expected to change), the baseline file against the R0 batch's case A (Q2), bit-identity, the
log's summary block, and the four PNG files (present; not compared pixel by pixel).

**Reproduced** means K0 to K4 pass. The tool was tested on 21 Dec (`compare_P05_rev3_tests.md`): the archive
against itself passes K0 to K3 with every value identical and fails K4 only for the missing rev3 fields; 22
planted changes each fail the right gate, or none when inside the bound.

## 8. Steps after approval

1. **Lock commit** (cloud): changes only the status line and section 13 of this file; every other file keeps
   the blob of section 12. Sent to the laptop and pushed; then fetched on MATLAB Online.
2. **MATLAB Online, fresh session** (Claude in Chrome): in `/MATLAB Drive/shovel_dynamics`, `git fetch` the
   branch, `git checkout --detach <lock commit>`, `git status` clean; `version` recorded. PNG check (writes only
   to tempdir): `f = figure('Visible','off'); plot(1:3); exportgraphics(f, fullfile(tempdir,'png_check.png'),
   'Resolution',150); close(f); dir(fullfile(tempdir,'png_check.png'))`.
3. **Smoke:** `d = tempname; mkdir(d); cd(d); addpath('/MATLAB Drive/shovel_dynamics/M2/scripts');
   R = run_MS02P05_rev3('SmokeTest', true);` It runs Part 1, the baseline, read-back, control and one spot,
   and saves nothing. **The smoke passes** when it ends without error, (a) prints PASS, the spot prints PASS,
   the PNG check wrote its file, and `git status` is still clean. If it passes and no file had to change, the
   run follows without asking again (D3). If (a) fails in the smoke, nothing is run: that is a result
   (Q1 refuted) and comes back to Suhail.
4. **Run**, fresh session, same commit: `d = tempname; mkdir(d); cd(d); addpath('/MATLAB Drive/shovel_dynamics/M2/scripts');
   R = run_MS02P05_rev3;` Then the MD5 of each of the 19 files is printed in the console (Java MD5, as the
   script's `local_md5`) and copied into the run record.
5. **Transfer:** zip the 19 files, download with Chrome; on the laptop unzip into `rev3/`, check every MD5,
   commit and push (the cloud cannot push).
6. **Comparison and records** (cloud): `python3 -I M2/experiments/05_configuration_sweep/rev3/compare_P05_rev3.py
   --lock <lock commit>`, then section 11.

## 9. If something fails

- A failed acceptance item, a refuted prediction, or a failed gate K0 to K4 is a result, reported as a failure,
  investigated in the order of the Experiment Defensibility Protocol section 20 (input, model, signal, numerical
  method, design, physics), and **not rerun with any change** (section 24). A further corrected run would be a
  new revision with its own spec and Suhail's approval.
- A **technical stop** (session ends or disconnects, out of memory, disk full) leaves the partial outputs; they
  are moved out of `rev3/` into `/MATLAB Drive/p05_rev3_stopped_<stamp>/`, the stop is written in the run record,
  and the run is started **once** more at the same commit with no file changed. A second stop comes back to
  Suhail.
- No bound of section 7 is changed after a result is seen. A wrong bound is reported as a wrong prediction.

## 10. Scope: what a pass establishes and what it does not

A pass establishes that the P05 result (maps, acceptance, predictions, ten spot checks) holds on R2026b, so P05
can be quoted beside the other Phase 1 results, and it measures how far each number moves between platforms.
It does not change what P05 can claim (audit section 6): the spot checks exercise only the load columns, not
the mass-error columns (P05-3); the q3 = 0 blind spot holds for any perpendicular offset but "zero only on
q3 = 0" only on the handle axis (P05-4); every check is VER-MM.

## 11. Records after the run

In this folder: the 19 outputs, `RUN_RECORD.md` (who, when, where, MATLAB version string, lock commit, smoke
result, run time, MD5 list, any stop), `comparison/summary.md`, `comparison/fields.csv`, and `RESULTS.md` (the
answer, each acceptance item, Q1 to Q6 with the numbers they rest on and their files, what may and may not be
claimed). Registry: `EXPERIMENTS.csv` row `MS02P05-rev3` (status after the result), `RUNS.csv` rows for smoke
and run, `ARTEFACTS.csv` rebuilt, a dated note on `MS02P05-run1118`. A dated note in the P05 audit. An entry
in the research log.

## 12. Files of this revision (git blob hashes at the draft commit)

| File | What it is | Blob |
|---|---|---|
| `M2/scripts/run_MS02P05_rev3.m` | run script (section 3) | `0a0d9e0bec3ffd4026efcc73bbec5bb24fedf7fe` |
| `compare_P05_rev3.py` | comparison tool (section 7) | `5ff9ed853f05f6107254a00766d41f76051aed9e` |
| `test_compare_P05_rev3.py` | its planted-change tests | `c018f4f2d117d146f78e4b831a956795e7ea9137` |
| `compare_P05_rev3_tests.md` | the tests' record, 21 Dec | `b9f0e025df15396f362881828f2b76039a82cad3` |
| `code_tests/` | Octave tests of the (a) block, committed and rev3 (`code_tests/README.md`) | see git |

## 13. Approval

- Draft sent to Suhail: 2026-12-21, commit `acd552d` (this file as drafted and the files of section 12), message
  in the thread "Close M1 and M2 (Phase 1)" at about 11:16 UTC.
- Approval (D3): Suhail typed "yes" in the project chat on 2026-12-21 at 13:29:05 UTC (18:59 IST), in reply to
  the summary that said the P05 rev3 rerun and the horizontal-load test both wait on his "yes to both"; it reached
  this thread through the coordinator with his message copied verbatim. Taken as the approval of this spec and
  of MS02-HLOAD: it covers the lock commit, the smoke and the run, provided the smoke passes with no file
  changed. Any change comes back to him.
- Locked by the commit that changes only the status line and this section (parent `9a40ecd`); every file of
  section 12 keeps its blob.
