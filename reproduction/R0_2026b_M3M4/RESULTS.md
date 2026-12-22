# R0-M3M4-26b: results

**Batch:** reproduce MS03-SUITE, MS03-IND1 and MS04-IND1, unchanged, on MATLAB Online R2026b (spec `SPEC.md`, locked at `eb8019e`).
**Run:** 22 Dec 2026, stamps `20261222_100000` and, after one technical stop, `20261222_104142`; outputs committed unchanged in `9f870ca`. How it ran: `RUN_RECORD.md`.
**Comparison:** `compare_R0_M3M4.py` (the locked file, blob `0ec52b00`), run on 22 Dec at 11:02 UTC from `9f870ca`; report `comparison/summary.md`, every field in
`comparison/fields.csv` (319 rows).

## 1. Answer

**Reproduced. All three experiments pass all five gates.**

| Experiment | C0 complete | C1 structure | C2 printed numbers | C3 values | C4 verdicts | Reproduced | Numeric fields identical to the last bit |
|---|---|---|---|---|---|---|---|
| MS03-SUITE | PASS | PASS | PASS (16 of 16) | PASS | PASS | **yes** | 136 of 141 |
| MS03-IND1 | PASS | PASS | PASS (16 of 16) | PASS | PASS | **yes** | 60 of 60 |
| MS04-IND1 | PASS | PASS | PASS (24 of 24) | PASS | PASS | **yes** | 97 of 97 |

The five fields that are not identical all belong to the noisy case of the M3 suite (`M3_DISC_NOISY_RESOLVER`): the three load estimates, one bias and one RMSE.
The largest change is 1.16e-9 N m on a signal of 1.2e6 N m (bound 1e-6). It is round-off.

The seeded noise of MS04-IND1 (conditions N1, N2 and N5) is identical on R2025b for Windows and R2026b for Linux.

The text fields differ only where they should: time stamp, MATLAB version, and stored paths (`comparison/fields.csv`, rules `when` and `path`). The verdict words of both logs are unchanged.

**The two figures**, looked at beside the archived ones: same curves, points, axes and labels. In the MS03-IND1 figure the dotted KF-GMO line is drawn thinner by R2026b, so it hides less
of the Branch B line. The data behind it are identical.

## 2. Predictions (SPEC section 7)

| | Prediction | Result | Evidence |
|---|---|---|---|
| P1 | All three run to the end, figures included | **Held after one restart** | In the first part, MS03-IND1 stopped in the figure export because the laptop's browser was offline (`RUN_RECORD.md`, section 3). With the browser connected, both figures were exported |
| P2 | C0, C1 and C2 pass for all three | **Held** | `comparison/summary.md` |
| P3 | C3 passes; largest signal change below 1.2e-8 N m in the M3 suite, below 1e-9 N in the others | **Held** | 1.16e-9 N m; 0; 0 |
| P4 | Coverage percentages unchanged; the noisy saddle `CovFricPct` may move by one sample | **Held** | all unchanged, `CovFricPct` included (60.72 %) |
| P5 | N1, N2 and N5 agree as closely as N0 (least certain) | **Held** | all differences 0 |
| P6 | C4 passes; G1 below 1e-13 and G3 below 1e-9 N, but not all exactly 0 | **Held in the bounds, wrong in the last part** | every G1 and G3 value is exactly 0 |

## 3. Separate check

A second reader (`comparison/check_second_reader.py`, written after the comparison), which does not use `matflat.py` or `compare_R0_M3M4.py` (plain `h5py` and `scipy.io`), compared the same three pairs of files. It found the same
counts (136 of 141, 60 of 60, 97 of 97), the same five fields and the same differences. It also confirmed that the new files are new: other MD5s, stamps of 22 December and,
in both IND1 files, `26.2.0.3468271 (R2026b) Update 2`. The M3 suite stores no MATLAB version; its new file names the temporary folder of this run.

The interrupted first attempt of MS03-IND1 had printed all its results before it stopped. They are the same as in the restart, digit for digit.

## 4. What this means

- The R2025b numbers of these three experiments and new R2026b results can be compared directly (SPEC section 8, "All pass").
- Audit findings M3A-11 and M4A-22 (MS03-IND1 and MS04-IND1 had never been re-run to the end) are closed.

## 5. What this does not mean

- It is **not** a validation on a real shovel. MS03-SUITE is still a code check (VER-MM). The two IND1 experiments are still checks on independently integrated simulation data (VER-IND).
- It shows that the same code gives the same numbers. It does not show that the code is right; that was the subject of the audits, and their limits on wording stay.
- MS04P01 to P06, Test1 and Test9 were not part of it.
