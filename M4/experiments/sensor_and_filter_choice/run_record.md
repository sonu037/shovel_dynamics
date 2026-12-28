# Which sensors and which filter for the digging force: run record

Plan: `test_plan.md` in this folder, locked in commit `5e3e638`. All times are UTC on 28 December 2026.
Approval by Suhail: 07:07:04, on a decision card ("Yes, but 59 MATLAB runs"): lock on GitHub, one Python run of 1,000 random shovels, a short MATLAB trial, 59 MATLAB runs, the check with separate code, the results page.
Platform: Python 3 in the cloud, four processes. MATLAB Online R2026b Update 2 for the 59 runs, one after the other; the MATLAB on the laptop (R2026b Update 3) only for a trial.

## 1. Before the lock: code tests and trials only

- Trial shovels with the start numbers 7, 51, 52, 61 and 71, for the settings of the filters, the predictions and the code tests. No MATLAB run.
- The separate check found a wrong sign in itself (the unknown tilt of the ground). Corrected in the check, with a comment.
- `code_check.py`, `judge_answers.py --self-test`, `check_with_separate_code.py` on 12 trial shovels and `matlab/check_shovels.m` (in Octave) passed.

## 2. Lock

- Commit `5e3e638`: plan, scripts, predictions and `locked_files_md5.txt` with 39 files. On public GitHub at 07:17, branch `claude/project-thread-h5fgrz`, read back at 07:18:06, before any calculation of the test.

## 3. Random shovels in Python

- 07:18:11, `design/many_shovels.py 202612280707 1000` at the locked commit, all 39 checksums right. **Stopped without a result:** the cloud computer was switched off while the run was going. No output existed and nothing was seen.
- 07:29:17, the same command again, nothing changed.
- 07:41:15, finished after 714 s: 1,000 different shovels, 0 failed. `results/random_shovels_log.txt` shows both starts.
- 07:42:13 to 07:46:01, the first 300 shovels with three other noise levels (`results/other_noise.npz`), looked at only.

## 4. Saved Simscape digging run

- 07:41:32 to 07:42:05, `design/simscape_digging_run.py`, 160 cases, the eight saved runs have the known checksums. One start.

## 5. Judging the Python part

- 07:42:06, `judge_answers.py --without-matlab`, unchanged since the lock: all checks pass, 40 of 40 rows of predictions hold. Output in `results/answers_python_part.txt`. Not confirmed yet by MATLAB.
- 07:49, `draw_results.py`, written after the lock. It draws figures from the saved files and changes no answer.

## 6. MATLAB: short trials

- 07:21:08, laptop, R2026b Update 3, `run_random_shovels('ShortTrial', true)` at the locked commit, clean repository: every check passes. 409 s and 238 s for 12 simulated seconds. All 59 shovels would have taken 20 to 26 hours there, so they were not started on the laptop.
- 07:44:40, MATLAB Online, R2026b Update 2 (the version of the audited runs), same command, same commit, clean repository: every check passes, 52 s and 40 s for 12 simulated seconds.
- A pool of parallel workers was tried and refused ("Local clusters are not supported in MATLAB Online"). No shovel was simulated in that attempt. The shovels run one after the other.

## 7. MATLAB: the 59 shovels

- 07:48, MATLAB Online, `run_random_shovels('Folder', '/MATLAB Drive/sensor_filter_runs', 'Shovels', 1:59)` at the locked commit.
- 11:14:35, 52 shovels saved. **11:18:07, MATLAB crashed** during shovel 53 (segmentation violation; the report stands at the end of `run_log.txt`). The session was gone, the saved files on MATLAB Drive were not touched.
- 11:26, new session, a new copy of the locked commit, the same command, nothing changed. It leaves the 52 saved shovels out and goes on with number 53 (`run_log_after_the_crash.txt`). The plan allows this (section 5: a run that stops for a technical reason is started again without any change).
- 11:55:15, finished: shovels 53 to 59 saved, `MACHINE CHECKS: PASS`. All 59 runs together took 3.9 hours of calculation (212 to 261 s each).
- 11:58:56, `run_random_shovels('Folder', ..., 'Collect', true)`: 59 shovels, machine checks pass in 59, one file at 30 values per second. No line with FAIL in any log. Checksums of the 59 raw files (257 MB, they stay on MATLAB Drive) in `raw_files_md5.txt`.
- 12:04, the file and the logs reached GitHub as `results/matlab_shovels_results.zip` (commit `893dfd0`), checksum equal to the one in MATLAB (425f12241b28423abbe680558408fe91).

## 8. Comparison, final judging, checks

- 12:04 to 12:05, `matlab/compare_matlab_with_python.py`, 75 s, one start (`results/matlab_comparison_log.txt`).
- 12:05, `judge_answers.py` in full, unchanged since the lock: all checks pass, `ANSWER CONFIRMED BY MATLAB` (`results/answers.txt`). Everything else in the output is the same as in `answers_python_part.txt`.
- 07:46:49 to 07:57:48, `check_with_separate_code.py` for the 1,000 Python shovels: PASS (`results/separate_check_log.txt`). 12:05:41, the same for the MATLAB signals: PASS (`results/separate_check_matlab_log.txt`).
- 12:06, `draw_results.py with matlab`: figure 4.
- The checksums of the 39 locked files were right again after the last calculation.
