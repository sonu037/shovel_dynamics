# MS02P05 rev3: results

**Revision:** MS02P05 rev3, run kind R1 (corrected rerun) of the P05 configuration sweep, evidence class VER-MM,
paper A. Spec `SPEC.md` (locked at `c5475c5`), run record `RUN_RECORD.md`, comparison `comparison/summary.md` and
`comparison/fields.csv`. Run stamp `20261221_140241`, MATLAB Online R2026b Update 2, outputs committed unchanged in
`d522434` (19 files, MD5 list `P05_REV3_TRANSFER_MD5.txt`).

## 1. Answer

**The 18 Nov P05 run is reproduced on R2026b** once acceptance (a) compares the read-back with a reference run in
the same session. The comparison gates K0 to K4 all pass (`compare_P05_rev3.py --lock c5475c5`, exit 0, 21 Dec
14:26:33 UTC):

| K0 complete | K1 verdicts | K2 summary numbers | K3 signals | K4 structure | Reproduced |
|---|---|---|---|---|---|
| PASS | PASS | PASS | PASS | PASS | **yes** |

- The script's own verdict: acceptance (a) to (d) PASS, predictions P1 to P6 HOLD, "OVERALL acceptance: PASS"
  (`MS02P05_log_20261221_140241.txt` lines 424 to 436), the same block as the 18 Nov log.
- K2: 236 summary numbers; 205 identical; the other 31 are condition numbers of the (d) code check and the spot
  slopes, all at round-off size (largest relative difference 1.34e-14, `R.acc_d.table.cond2(7)` = 2110.04;
  bound 1e-9).
- K3: 252 signals in the read-back, control and ten spot files; 204 identical; only `tau3_meas`, `f4_meas`,
  `e_tau3` and `e_f4` differ, in all 12 files, by at most 5.24e-16 of the peak of the measured channel. No
  Simscape file is bit-identical to its 18 Nov counterpart (0 of 12), as in the R0 batch (0 of 90).
- Part 1 (the analytic maps and predictions P1 to P5) gives the same numbers as on 18 Nov: every `R.maps.*`
  and `R.predictions.*` number is identical, and log lines 5 to 12 read the same.

## 2. Acceptance (section 5)

| Item | Result | Source |
|---|---|---|
| (a) read-back = same-session reference in all 18 printed metrics; control differs; control slopes −1.000000 | PASS. Read-back signals and time base equal the reference bit for bit. Control A_q3 = 10: 1−R² q3 3.221583e-24 against 7.673420e-24 | log lines 108 to 148; `R.acc_a` |
| (b) ten centres: slope −1.000000 on both channels and err/eff ≤ 10 × floor | PASS, 10 of 10. Floors (M2_null.mat): q3 7.037e-13, d4 6.461e-16. Largest err/eff: q3 2.34e-13 (q3 0°, d4 4.5 m; 0.33 × floor), d4 7.83e-16 (q3 −40°; 1.21 × floor) | log lines 410 to 421; `R.spot.rel` |
| (c) zero of det within 1° of q3 = 0 | PASS, 71 of 71 d4 columns | log line 12 |
| (d) 12-case code check within 1 % | PASS, all 12 | log lines 13 to 27 |

## 3. Predictions (section 6, written before the run)

| | Prediction | Outcome |
|---|---|---|
| Q1 | (a) PASS; read-back signals and time base equal the reference run's bit for bit | **Holds.** `R.acc_a.pass` and `R.acc_a.signals_identical_to_reference` true; all 18 metrics "identical" |
| Q2 | Baseline = R0 `out/MS02P02-rev2/MS02P02_rev2_A.mat` bit for bit; 1−R² prints 7.673420e-24 / 1.630673e-30 | **Holds.** 21 of 21 fields (20 `R.sig` channels and `R.t`) identical; prints as predicted. Only differences: the case name and the two empty `R.opt` Fx fields that `recover_load.m` added after the R0 run (section 3 of the spec) |
| Q3 | Against the R2025b file exactly 2 of 18 metrics differ: q3 and d4 1−R² | **Holds.** `R.acc_a.table_R2025b_file` marks exactly q3.oneMinusR2 (7.673389e-24 → 7.673420e-24) and d4.oneMinusR2 (1.852886e-30 → 1.630673e-30) "DIFFERENT"; `identical_to_R2025b_file` false |
| Q4 | K2 passes; Part 1 numbers identical or within about 1e-15 of their largest value | **Holds for K2; the size statement is refuted for one number.** Maps and predictions identical. The (d) code check's condition numbers differ by up to 1.34e-14 relative (`cond2(7)` = 2110), 3.1e-15 (`cond2(8)`), 1.4e-15 and below for the rest. The reason given ("arithmetic on exact grid values") missed that (d) computes condition numbers by SVD, whose relative round-off grows with the condition number. Not a validity issue: (d)'s bound is 1 % |
| Q5 | (b) 10 of 10, P6 holds, OVERALL PASS; largest err/eff the d4 channel near 1.2 × its floor | **Holds.** d4 7.83e-16 against 6.461e-16 (1.21 ×), the same value as 18 Nov to the printed digits |
| Q6 | K3 passes; only `tau3_meas`, `f4_meas` (and their residuals) differ, at most about 1e-15 of peak | **Holds.** Those four channels only; largest 5.24e-16 of peak (`f4_meas`, q3 −20°); the residuals at most 3.2e-15 of their own peak |

## 4. Reported, not gates

- Class X, the printed read-back table (`R.acc_a.table`): its "base" column now holds the same-session
  reference, so the entries for q3 and d4 1−R² change from the R2025b values to the R2026b ones (4 strings).
- The four maps (`MS02P05_map1` to `map4`) were written and are valid PNG files (1171×805, 1176×805, 1511×1125,
  1173×729); not compared pixel by pixel.
- `recover_load` prints `Git : unknown (unknown)` in each Simscape run's header (it asks git in the working
  folder, a temporary folder); `R.commit` of the summary is the lock commit. Volatile in the comparison.
- `comparison/fields.csv` labels the signal rows "C3" and the structure rows "C1" (names inherited from
  `compare_R0.compare_flat`); in `summary.md` they are gates K3 and K4.

## 5. What may be claimed, and what may not

May be claimed (with this run's status in the registry):
- P05's 18 Nov results (Part 1 maps and predictions P1 to P5; Part 2 ten spot checks and P6) reproduce on MATLAB
  R2026b Update 2 to round-off: the largest difference in any summary number is 1.34e-14 relative, in any physics
  signal 5.24e-16 of peak.
- The rev3 fix: P05's (a) was a platform test (audit finding P05-10); with a same-session reference it passes and
  Part 2 runs. The R2025b comparison stays in the record as a report (2 of 18 metrics differ in round-off digits).

May not be claimed:
- Anything beyond P05's own scope (section 10 of the spec): VER-MM only; the same equations make and recover the
  load. It says nothing about an independent plant (gap G1) or field data.
- That the outputs are bit-identical to 18 Nov: 0 of 12 Simscape files are.
- Q4 as written: one condition number differs by more than "about 1e-15" (section 3).

## 6. Records

Run record `RUN_RECORD.md`; comparison `comparison/summary.md`, `comparison/fields.csv` (1,338 rows); outputs
`d522434`; registry rows `MS02P05-rev3` (EXPERIMENTS, RUNS), a dated note on `MS02P05-run1118`; a dated note in the
P05 audit draft (`M2/audit/MS02P05_audit_2026-12-20/AUDIT.md`); research log entry of 21 Dec 2026.
