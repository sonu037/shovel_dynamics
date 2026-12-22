# Audit of milestone M3 (30 Hz momentum observer)

Date: 22 December 2026 (master plan Phase 2). Branch `claude/project-thread-n7ihiq`, tree audited: `7e13549`.
Method: as in the P05 audit of 20 Dec. Every file is listed and read; every quoted number is recomputed from the
saved archives by a second implementation, written from the equations, in this folder; the documents are checked
line by line against the archives. **Accepted by Suhail on 22 December 2026, 08:22 UTC; see section 8.** (Until then: draft, no status, `claims.md` row or README changed.)
No project experiment was run. Calculations that go beyond a recomputation are marked *diagnostic* and may not be quoted.

## Verdict

| Experiment | Numbers in the archive | What is wrong | Proposed status |
|---|---|---|---|
| MS03-SUITE (5-case archive) | All correct: signals to 3.8e-10, 80 scalars to 6.7e-11 (relative) | Four README/claims statements do not match the archive; the Simulink "observer" block is empty | **Audited** as a code check (VER-MM), quoted only as in section 5 |
| MS03-IND1 | All correct (signals to 3.2e-10 N) | Nothing in the numbers; never re-run to the end | **Audited** (VER-IND), limits in section 5 |
| Test1 payload | Correct where checkable (64 values to 9e-12 kg; 96 of 96 noisy values plausible) | Result is true by construction; a 5 % mass error alone breaks its gate five times over | Stays **Recorded**, not quotable; M7 topic |
| Test9 friction smoothing | All correct | Two of five "PASSED" lines test nothing; the 96 % figure has the wrong reference | Stays **Recorded** with a correction note |

---

## 1. Files

Blob = first 8 characters of the git blob hash at `7e13549`. "Last commit" is the commit that last changed the content.

| File | Blob | Last commit | Written by (MAT header time, IST) |
|---|---|---|---|
| `M3/06_RESULTS_MAT/M3_discrete_30Hz_verification.mat` and the identical copy in `M3/experiments/` | `e95d5fc2` | `fc749e2` 16 Nov | `build_M3_DiscreteObserver_30Hz.m`, 16 Nov 15:24:55. No commit, dirty flag or MATLAB version stored; no log kept |
| `M3/experiments/M3_observer_audit_results.mat`, `M3/reports/m3_audit_results.json` | `39a0cb7b`, `e4dfb2a7` | `18e6c88` 14 Nov (moved), first `cdb6b2e` 10 Nov | `m3_observer_suite.m`, 9 Nov 16:49:25. Marked "PRELIMINARY" by its own metadata; its M2 input files are marked DIRTY. No claims row cites it. Listed, **not recomputed here** |
| `M3/model/M3_DiscreteObserver_30Hz.slx` | `f0d3c5c4` | `4038576` | builder script |
| `M3/scripts/build_M3_DiscreteObserver_30Hz.m` | `9a62fad2` | `4038576` 17 Nov | changed after the archive was made; forensic runs D01A/B show the change did not alter results |
| `M3/scripts/m3_observer_30Hz.m` | `39bed587` | `6f6ed82` 18 Nov | the observer used by IND1, Test1 and MS04-IND1 |
| `M3/scripts/m3_observer_suite.m` | `d50670fd` | `18e6c88` | |
| `M3/experiments/ind1_p08b/MS03_IND1_SPEC.md`, `M3/scripts/run_MS03_IND1_on_P08B.m` | `604d0ad8`, `1a96918a` | `6f6ed82` 18 Nov | committed before the run |
| `M3/experiments/ind1_p08b/MS03_IND1_20261118_160926.{mat,png}`, log | `dc6dc894`, `25dd41c9`, `3c426871` | `0dd6fa9` 18 Nov | run from clean `6f6ed82`, 18 Nov 16:09:28 |
| `M3/06_RESULTS_MAT/Test1_payload_results.mat` | `083f5511` | `202ce39` 18 Nov | `run_Test1_payload_estimation.m` (`8ed5b146`), 18 Nov 23:48:33, from a dirty tree at `887fb8b`; overwritten by each of three runs, so it belongs to the last log |
| `Test1_payload_log_20261118_{220040,220652,234831}.txt` | `2692fe50`, `493a2fb1`, `c89f4092` | `202ce39` | identical except stamp and path |
| `Test9_coulomb_smoothing_mismatch_results.mat`, log | `d1e21330`, `f3d17b1e` | `202ce39` | **the Python copy** `run_Test9_..._mismatch.py` (`7b732b1a`), 18 Nov 23:47:55. The `.m` copy (`0580baf0`) saves only a peak value and a date. This settles the registry's "unknown". The date inside the file, 22:58:00, is typed text |
| Input of IND1 and Test1: `MS02P08B_simscape_20261118_130959.mat` | MD5 `5eaa1131...3d` | | checked |

Documents that quote M3: `claims.md` rows 112, 114, 145, 148 to 154, 291; `M3/README.md`; `M4_README.md`;
`papers/paper1_identifiability_gmo/` (draft text, README, two figure scripts); `research_log.md`; five PDFs in `M3/reports/`.

## 2. Timeline

| When (IST) | What |
|---|---|
| 9 Nov | Preliminary suite |
| 16 Nov 15:25 | Five-case archive (committed 15:41, `fc749e2`). No spec existed before the run |
| 18 Nov 16:09 | MS03-IND1, spec and script committed first, clean tree, all gates pass |
| 18 Nov 22:00 to 23:48 | Test1 three times, Test9; scripts committed only afterwards, in `202ce39` |
| 19 to 20 Nov | Forensic reruns on the lab PC: archive reproduced in all 153 numbers (D01A/B), Test9 identical; IND1 rerun (D02) stalled at the figure command, so **neither reproduced nor refuted** |

## 3. Recomputation

    python -I M3/audit/MS03_audit_2026-12-22/recompute_M3_suite.py
    python -I M3/audit/MS03_audit_2026-12-22/recompute_IND1_Test1_Test9.py

`gmo_check.py` holds the observers. Branch A is reduced to its exact one-step gains, Branch B is run as a digital
filter, the Kalman filter is written again, and the noise of the fifth case is regenerated from its seed
(202603). Printed outputs are saved beside the scripts (`output_*.txt`).

**Archive suite** (rms error of the load estimate; saddle in N m, crowd in N):

| Case | Branch A | Branch B | KF-GMO | A−B within friction bound | Branch B within f_c + 2σ | KF within 2σ |
|---|---|---|---|---|---|---|
| Zero load, saddle / crowd | 53.47 / 4.36 | **300.43 / 472.84** | 1.36 / 0.070 | 100 / 100 % | 100 / 100 % | 100 / 100 % |
| Constant, reversing | 53.47 / 4.36 | 300.43 / 472.84 | 1.35 / 0.070 | 100 / 100 | 100 / 100 | 100 / 100 |
| Constant, one direction | 51.63 / 4.60 | 306.35 / 475.69 | 1.14 / 0.066 | 100 / 100 | 100 / 100 | 100 / 100 |
| Sine 100 kN | 16,694 / 1,766 | 16,662 / 1,729 | 16,256 / 477 | 100 / 100 | 100 / 100 | 100 / 100 |
| Speed noise 3 mrad/s | 193,154 / 3,278 | 193,153 / 3,254 | 36,104 / 1,120 | **60.72** / 100 | **34.22 / 67.64** | 97.47 / 98.93 |

**MS03-IND1.** All 28 scalars and the eight saved signals agree. The table in claims row 154 is correct. Added from the
saved signals: at the 1/9 Hz load frequency Branch B has gain 0.999 and delay 49.9 ms; the KF has **gain 1.030 (E0) and
1.024 (E1) and delay 8.5 and 5.4 ms**. The figure matches the data and its labels; its title prints the stamp
with a subscript, which is cosmetic.

**Test1.** The 64 noise-free and encoder-only errors are reproduced. MATLAB's random numbers cannot be repeated in Python, so
the 96 noisy errors were compared with 400 independent noise records each: all 96 lie inside the 99 % range.
*Diagnostic*, 10 t payload, noise-free, E0 / E1: a dipper mass wrong by +5 % gives an error of +2,530 / +2,526 kg; a
centre of mass wrong by +0.05 m gives +347 / +436 kg; the P08B wrong set gives +2,901 / +2,968 kg. The gate is 500 kg.

**Test9.** Peaks 166.72, 78.91 and 6.25 N m and bias 0.000155 t are reproduced exactly.

## 4. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used;
**minor** = record keeping or wording.

| ID | Severity | Kind | Finding |
|---|---|---|---|
| M3A-1 | Critical | Claim against archive | "Composite bound f_c + 2σ captures 97.47 % under noise" (README line 64, claims 114) is not what the archive holds. That bound covers **34.22 %** (saddle) and 67.64 % (crowd). 97.47 % is the share of **KF** errors within 2σ, without f_c. |
| M3A-2 | Critical | Paper draft | `paper1_tmech.tex` (lines 72, 463, 505) says the KF "eliminates" the lag and cuts the error by 86.5 % (120.82 to 16.26 kN m). Against the plain observer in the same archive the cut is **2.4 %** (16.66 to 16.26). The delay does drop (49.9 to 8.5 ms) but a 3 % amplitude overshoot replaces it, so the size of the error hardly changes. The 120.82 value is in no archive. Claims row 150 is already right; the draft was not updated. |
| M3A-3 | Major | Model | The Simulink observer does not exist. In `M3_DiscreteObserver_30Hz.slx` block `M3_GMO_30Hz` holds one wire from input to output and is connected to nothing. The observer is MATLAB code only, so "native 30 Hz discrete observer" (claims 112) must not be read as a Simulink or PLC implementation. |
| M3A-4 | Major | Claim against archive | README Case 1 prints 53.47 N m in the Branch B column. That is Branch A. Branch B's zero-load error is **300.43 N m** and 472.84 N, because it leaves Coulomb friction out on purpose. |
| M3A-5 | Major | Claim against archive | README Cases 4 (STEP_50kN) and 5 (WK20_HARMONIC) are not in the archive. The real cases 2 and 3 (constant load, reversing and one direction) are missing from the table. |
| M3A-6 | Major | Wrong parameter | The friction bound is printed as ±380 N m (README 62, claims 112 and 149). Machine A and the code use **340 N m**. |
| M3A-7 | Major | Reasoning | CovFric is said to be automatic because the bound is "27,000 times the 0.0136 N m residual". No file holds 0.0136. The real reason: A − B is the friction term passed through a filter of unit gain, so it can never exceed f_c; it reaches 340.000 N m. The test therefore cannot fail and is not evidence. |
| M3A-8 | Minor | Not reported | Under noise that same figure is 60.72 % on the saddle. It is a tolerance effect: A − B exceeds 340 by 5e-5 N m of integration error against an allowance of 1e-6. With exact integration it is 100 %. The archive value is reported nowhere except the paper table. |
| M3A-9 | Minor | Unsourced numbers | "4.75× inertia variation" (README 41, claims 151, paper line 64 as 475 %): it is **2.71×** over the suite's stroke (6.75 to 10.75 m) and 6.46× over the paper's 4 to 10 m. "26 kN m ZOH error" (README 33, claims 148) has no source file; our calculation gives 26.5 kN m rms for a hold on the old sample and 21.3 for the new sample, against first-order hold. |
| M3A-10 | Major | Evidence class | Plant and observer share equations and parameters in the suite, so it checks code, not physics. README and claims say so correctly. Claims row 291 ("COMPLETE (Frozen)", "Validated") does not. |
| M3A-11 | Major | Reproducibility | MS03-IND1 has never been re-run to the end (forensic D02 stalled at the figure). |
| M3A-12 | Major | Design (Test1) | The payload is added with the same formula and lever arm (d4 − 0.82) that the estimator divides by, true parameters are used, and the mass is a 60 s mean. A small error is guaranteed. One realistic parameter error breaks the gate (section 3). |
| M3A-13 | Major | Geometry (Test1) | The lever called `r_teeth`, d4 − 0.82 m, lies 2.32 m behind the bail point (d4 + 1.5) and 0.50 m ahead of the dipper's centre of mass (d4 − 1.32). It may stand for a payload centre but not for the teeth, and no source is given. *Diagnostic:* if the 10 t acted at the bail point the answer would be 3.0 to 3.6 t too high. |
| M3A-14 | Minor | Provenance (Test1) | No spec, no claims row, dirty tree, script committed after the runs, one .mat overwritten by three runs. The per-row "PASS" is typed text; gates G3 to G5 are computed. |
| M3A-15 | Major | Test that cannot fail (Test9) | "Branch B immunity, 0.00e+00 difference" compares two identical calls: `run_branch_b(eps_val)` never uses its argument (line 107). Branch B's real error there is 331 N m peak, 297 N m rms, four times Branch A's 79 N m, and is not reported. |
| M3A-16 | Major | Wrong reference (Test9) | "KF attenuation 96.3 %" divides by the theoretical 166.7 N m. Against Branch A's actual peak it is 92.1 %. The KF tuning is not M3's: with M3's own process noise the peak is 28.1 N m, i.e. 64 % (*diagnostic*). |
| M3A-17 | Minor | Interpretation (Test9) | Branch A peaks at 54.3 N m even with the correct friction law, from sampling alone. The mismatch part peaks at 77.9 N m. |
| M3A-18 | Minor | Typed results (Test9) | Five "PASSED" strings, "0.0% (leaks)" and the date are typed text. |

| M3A-19 | Minor | Registry | `registry/ARTEFACTS.csv` gave `d9d2e3a` (16 Nov) as the first commit of 356 files, because it had been generated in a clone whose history was cut there. Regenerated today with the full history. Eight rows of `EXPERIMENTS.csv` (M1-S1, M1-TRIM, MS04P01 to P06) repeat that hash as results commit and need the same correction after agreement. |
| M3A-20 | Minor | Rounding (MS03-IND1) | Claims row 154 prints the Branch B crowd error with wrong parameters as 18.66 kN (E0). The saved value is 18.6546, so 18.65: the log's 18.655 was rounded a second time. `research_log.md` line 1795 repeats it. Found on 22 Dec while the rerun's comparison script was being tested; added after this report was first sent. |

## 5. What may be quoted once Audited

- **MS03-SUITE (code check, model-matched):** the 30 Hz first-order-hold observer reproduces a 100 kN, 1/9 Hz load with
  16.66 kN m rms saddle error, which is its 50 ms delay; the KF gives 16.26 kN m (−2.4 %); under 3 mrad/s speed noise the KF gives 36.1
  against 193.2 kN m (−81.3 %), with 97.47 % of KF errors within 2σ, when the filter is told the true noise level.
- **MS03-IND1 (independently integrated Simscape data, noise-free):** row 154, with 18.66 corrected to 18.65 kN (M3A-20). Limits: the plant has the
  same rigid-body equations; wrong parameters pass straight through (+21.8 / +21.2 kN bias).
- **Not quotable:** any "composite bound" figure of 97.47 %, "lag eliminated", 86.5 %, Test1 accuracy, Test9 "immunity" or 96.3 %.

## 6. Lines to correct (only after agreement)

| Where | Printed | Should be |
|---|---|---|
| `M3/README.md` 33; claims 148 | 26 kN m ZOH error | delete, or "26.5 kN m rms for a hold on the old sample (audit 22 Dec)" |
| `M3/README.md` 41; claims 151 | 4.75× | 2.71× over the tested stroke |
| `M3/README.md` 51 | 53.47 (Branch A) in the Branch B column | 300.43 N m, 472.84 N |
| `M3/README.md` 54, 55 | STEP_50kN, WK20_HARMONIC | the archive's CONST_REV and CONST_UNI |
| `M3/README.md` 62; claims 112, 149 | ±380 N m; 27,000×; 0.0136 N m | ±340 N m; bounded by construction |
| `M3/README.md` 64; claims 114 | f_c + 2σ gives 97.47 % | 34.22 % (saddle), 67.64 % (crowd); 97.47 % is KF within 2σ |
| claims 112 | "native" observer | add "MATLAB code; the .slx block is empty" |
| claims 154 | crowd rms 18.66 kN (E0) | 18.65 kN |
| claims 291 | COMPLETE (Frozen), Validated | code check, audited; not validated on independent physics or field data |
| registry MS03-TEST9 | archive maker unknown | the Python copy |
| `papers/paper1_identifiability_gmo/` | lines 64, 72, 325, 463, 505 of the draft; README items 4, 5 | fix when paper work starts (Phase 4) |

## 7. Recommended runs

- **One R0 batch on MATLAB Online R2026b, unchanged scripts:** MS03-SUITE and MS03-IND1, together with MS04-IND1 (M4 audit).
  It closes M3A-11. Short spec for a typed yes, with round-off bounds fixed beforehand (lesson of R0-M1M2-26b).
- **Test1:** no rerun now. Redesign inside M7 with wrong parameters, a sourced payload centre and a spec.
- **Test9:** no rerun. If paper B needs the friction question, make it one case of the new M4 noise experiment.

## 8. Decision (added 22 December 2026)

Suhail chose "Accept statuses and rerun plan" on the decision card (08:22 UTC, for this report and the M4 report together). This accepts
the proposed statuses, the corrections of section 6 and the rerun plan. It does **not** approve any run: each run waits for a typed yes to its own spec.

| Applied | Where |
|---|---|
| MS03-SUITE and MS03-IND1 are Audited, with the limits of section 5; Test1 and Test9 stay Recorded, not quotable | `registry/EXPERIMENTS.csv` |
| Section 6, all lines except the paper draft | `claims.md`, `M3/README.md`, dated 2026-12-22 |
| Results commits of M1-S1 and M1-TRIM (M3A-19), now from the full history; "first in git 16 Nov" for M1-S1 was the same error (8 July) | `registry/EXPERIMENTS.csv` |
| Paper B table | `registry/PAPERS.md` |
| Not yet done: the paper draft (Phase 4) | |

## 9. Rerun (added 22 December 2026)

The rerun of section 7 was approved by Suhail (typed, 08:42 UTC), run unchanged on MATLAB Online R2026b and compared the same day: **MS03-SUITE and MS03-IND1 are reproduced (136 of 141 and 60 of 60 stored numbers identical to the last bit, the rest within 1.2e-9 N m)**.
Finding M3A-11 is closed. Details: `reproduction/R0_2026b_M3M4/RESULTS.md`.
