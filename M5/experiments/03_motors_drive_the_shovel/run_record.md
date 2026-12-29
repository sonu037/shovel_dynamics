# The motors drive the shovel: run record

Plan: `test_plan.md` in this folder. All times are UTC.
Approvals by Suhail, on decision cards: 28 December 2026, 16:26:59, the plan (lock, 1,000 shovels in Python and 59 in MATLAB, one time, own check, results page); 29 December 2026, 06:21:01, the scripts on public GitHub, so that MATLAB Online can load them; 29 December 2026, 12:59:24, the MATLAB result file to the laptop and on to the private Google Drive.
Platform: Python 3 in the cloud, four processes. MATLAB Online R2026b Update 2, one run after the other.

## 1. Before the lock: code tests and trials only

- Trial shovels with the start numbers 81 to 91: for the model, the ground, the torque limit of the crowd, the predictions (start number 89, 250 shovels) and the code tests.
- Found and corrected in the trials: steps of 1 ms made a false digging force on very stiff ground (now 0.33 ms); motions with a slack rope or with the handle outside its travel are drawn again; the ground was made harder (eight hard spots, yield speed 0.1 to 0.4 m/s) and the torque limit of the crowd lower, until the middle shovel worked about as hard as the real one.
- `code_check.py`, `judge_answers.py --self-test`, `check_with_separate_code.py` on trial shovels and `matlab/check_functions.m` (in Octave) passed. The separate check first stopped with an error of a stored program part; corrected in the check.
- 29 December, 06:27, commit `5ec50e9` on public GitHub, branch `claude/project-thread-f6sdmh`, **not locked**, for the trial in MATLAB.
- 06:30:53, MATLAB Online, 14 s of two trial shovels (start number 91): the script stopped at its list of shovels (a wrong default; corrected). Started again with the list typed in: every check passes, 57 s and 34 s.
- 06:33 to 06:44, three full trial shovels with plain drives and one with drives that correct for heat, 137 to 142 s each: every machine check passes, the errors differ from Python by at most 0.004 % (`matlab/trial_comparison_output.txt`).

## 2. Lock

- Commit `f9cc219`, 06:48: plan, scripts, predictions, the 59 shovels for MATLAB and `locked_files_md5.txt` with 48 files. On public GitHub, branch `claude/project-thread-f6sdmh`, read back at 06:50:20, before any calculation of the test.

## 3. Random shovels in Python

Every case at commit `f9cc219`, all 48 checksums right before the start, one start each (`results/random_shovels_log.txt`):

| Case | Start | End | Shovels whose motion was drawn again |
| --- | --- | --- | --- |
| smooth ground | 06:50:31 | 06:57:59 | 1 |
| hard spots | 06:58:06 | 07:05:43 | 46 |
| smooth ground, October field curve | 07:05:46 | 07:13:21 | 2 |
| hard spots, October field curve | 07:13:21 | 07:20:57 | 44 |
| stuck for 10 seconds | 07:20:57 | 07:28:39 | 150 |

1,000 different shovels in every case, 0 failed.

## 4. Judging the Python part

- 07:28:42, `judge_answers.py --without-matlab`, unchanged since the lock: all checks pass, 30 of 30 rows of predictions hold. Output in `results/answers_python_part.txt`. Not confirmed yet by MATLAB.
- The numbers of the first two cases were looked at from 06:58 on, before the other cases were finished. Nothing was changed because of them.
- 07:28:50, `draw_results.py` (locked): figures 1 to 3.
- 07:13, `look_at_why.py`, **written after the lock** to explain the result: two tables (`results/why_output.txt`) and figure 5. It reads the saved files and changes no answer.

## 5. Second calculation with separate code

`check_with_separate_code.py`, unchanged since the lock, one start of every part, all PASS (`results/separate_check_log.txt`):

- 07:29:14 to 07:30:23, the digging run solved again: shovels 0 to 39 with hard spots, 0 to 19 on smooth ground, 0 to 19 stuck.
- 07:30:23 to 07:44:53, every error of the four ways again, 1,000 shovels with hard spots and 1,000 on smooth ground.

## 6. MATLAB: the shovels in Simscape

- 06:51, MATLAB Online, a copy of the locked commit in a temporary folder, `run_motor_driven_shovels('Folder', '/MATLAB Drive/motor_driven_runs', 'Shovels', 1:40)`. Finished before 08:34: 40 shovels saved, `MACHINE CHECKS: PASS`, 244 lines with PASS and none with FAIL (`run_log_plain_1_to_40.txt`).
- 08:35, the MATLAB session was ended on purpose and a new one opened, because MATLAB had crashed after 52 runs in one session in the sensor and filter test. New copy of the locked commit, clean, checksums right.
- 08:37, in one command: `'Shovels', 41:59` (`run_log_plain_41_to_59.txt`), then `'Shovels', 1:10, 'CorrectsForHeat', true` (`run_log_corrected_1_to_10.txt`).
- 09:24, shovels 41 to 59 saved, `MACHINE CHECKS: PASS`, 139 lines with PASS, none with FAIL. 09:49, the ten with heat correction saved, `MACHINE CHECKS: PASS`, 94 lines with PASS, none with FAIL. One start of every run, no crash. The idle session timed out after the last run was saved; nothing was lost.
- 09:54:40 to 09:56, new session, new copy of the locked commit, `run_motor_driven_shovels('Folder', ..., 'Collect', true)`: 69 runs (59 with plain drives), machine checks pass in 69, one file at 60 values per second, MD5 636aa9cee7dfd21a9741a1db17f88915. The checksums of the 69 raw files, which stay on MATLAB Drive, are in that file.

## 7. The way of the files

- 12:59:24, Suhail said yes on a decision card to the download of the zip file (23 MB) to the laptop and from there to the private Google Drive.
- 13:08 to 13:11, `a_motor_driven_shovels.zip` (23,333,522 bytes, MD5 6c9ebb0e1322a38575a719111d9ccf1c) went from MATLAB Drive to the laptop, in four parts to the private Drive and from there here. The same checksum in MATLAB, on the laptop and here. The copies on the laptop and on Google Drive are in the bin. The file is not in git (23 MB); it is kept in the project files as `matlab_shovels_results.zip`. Its logs and the checksums of the raw files are in `results/matlab_logs/`. The original and the 69 raw files stay on MATLAB Drive.

## 8. Comparison, final judging, checks

- 13:11:17 to 13:12:27, `matlab/compare_matlab_with_python.py`, 61 s, one start (`results/matlab_comparison_log.txt`).
- 13:12:38, `judge_answers.py` in full, unchanged since the lock: all checks pass, every answer `CONFIRMED` (`results/answers.txt`). Everything else in the output is the same as in `answers_python_part.txt`.
- 13:12:45 to 13:13:27, `check_with_separate_code.py matlab`: PASS (`results/separate_check_matlab_log.txt`).
- 13:12, `draw_results.py with matlab`: figure 4, and figures 1 to 3 again, unchanged.
- The checksums of the 48 locked files were right again after the last calculation.
