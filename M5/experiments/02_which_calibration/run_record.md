# Which calibration does the shovel model need: run record

Plan: `test_plan.md` in this folder, locked in commit `5e2a893`. All times are UTC on 27 Dec 2026.
Approval by Suhail: 14:41:04, the plan (decision card): scripts, lock, one Python run of 400 random shovels and a check on saved runs. No new MATLAB run. GitHub needs its own yes.
Platform: Python 3 in the cloud, four processes. The saved Simscape runs are from 23 and 24 December.

## 1. Before the lock: code tests and trials only

- Trial shovels with the start numbers 41 (40 shovels) and 42 (400 shovels), for the predictions. A third trial (43) was stopped to free the computer; nothing from it was used.
- The separate check found that the fit stopped a little early, mostly with the textbook model. Corrected before the lock; on 40 trial shovels no count changed by more than 2.
- `code_check.py`: 4 of 4 pass. Self-test of the comparison: passes and catches the planted mistakes. Separate check on eight trial shovels: 28 of 28 pass.

## 2. Lock

- 15:11:58, commit `5e2a893`: plan, scripts, predictions, `locked_files_md5.txt` with 21 files. Copied with checksums to the project folder. Not on GitHub, so the lock was not public before the run.

## 3. Random shovels

- 15:12:04 to 15:23:56, `design/random_shovels_calibrated.py 202612271441 400` at the locked commit, no changed file. One start, no repeat. 400 different shovels, 0 of 44,800 calculations failed.

## 4. Simscape shovel

- 15:12:17 to 15:14:00, `design/simscape_shovel.py` at the locked commit. All eight saved runs have the known checksums. One start, no repeat.

## 5. Judging

- 15:24: `compare_with_predictions.py`, unchanged since the lock: all six checks pass, 138 of 140 rows of predictions hold, two missed. Answer: number 4 for good and for rough machine data.
- 15:24: `look_at_checks.py` (locked, looked at only) and `draw_results.py`.
- 15:25: `look_at_failing_shovels.py`, written after the answers were known. The same 400 shovels, no new draw. It changes no answer.
- 15:24:11 to 15:42:59: `separate_check.py`, unchanged since the lock, all 400 shovels and the 112 Simscape cases: 29 of 29 comparisons pass, same answers.
- Results are committed locally only. Nothing of this test is on GitHub.
