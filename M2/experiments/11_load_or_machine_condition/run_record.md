# Load or machine condition: run record

Plan: `test_plan.md` in this folder, locked in commit `c00d1bb`. All times are UTC on 24 Dec 2026.
Approvals by Suhail: 05:02:01 the plan (decision card); 05:35:00 typed "yes" to the push of the lock; 07:04:40 one repeat of the
run of 14 cases, because the files of the first one were lost (decision card).
Platform: MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2, driven through Claude in Chrome on the laptop. Python 3 in the cloud.

## 1. Lock

- Commit `c00d1bb`: plan, MATLAB settings and run script, load tables, comparison script, design files, trial with other random
  numbers, `locked_files_md5.txt` with 29 files.
- Pushed through the laptop and read back from GitHub at 05:38, before the first calculation. Branch
  `claude/project-thread-025199`; main unchanged (`9534145`).

## 2. Random shovels

- 05:38 to 05:41, `design/random_shovels.py shares 202612240502` at the locked version. One start, no repeat. Nine cases with
  400 shovels each, 3,600 different ones, all usable.
- The main case gave 32 false alarms among 400 healthy shovels. That is over the limit of the plan. No shovel was drawn again
  and no limit was changed.

## 3. Short trial in MATLAB Online

- About 05:40, 12 s of four cases at commit `c00d1bb`. All machine checks pass. Nothing was kept as a result.

## 4. The first run of 14 cases: finished, files lost

- 05:43 to 06:39, elapsed 3,323 s, at commit `c00d1bb`. The console showed all machine checks of the cases 1 to 13 as passed. Its last
  lines were partly hidden behind a warning window.
- The result files were only in the temporary folder of the MATLAB Online machine. After about 40 minutes without use MATLAB Online
  showed the warning "Session Disconnected". Claude closed it with the X. This ended the session, and the files were gone.
- Only the console text was seen: rope force, travel and the errors of the machine checks. Nothing that answers a question of the
  plan was read. The plan allows one run, so the repeat was started only after a new approval.

## 5. The repeat

- Same commit `c00d1bb`, fresh copy, no local change, all locked files equal to `locked_files_md5.txt`. Same command, same settings.
- 07:08 to 08:18, elapsed 4,200 s, no restart. **MACHINE CHECKS: PASS** in all 14 cases; the model file on disk is unchanged.
- A small loop copied every result file to MATLAB Drive within seconds. After the run all copies were equal to the originals (MD5).
- The checksums that MATLAB wrote at the end of the log are the ones of the files in `results/`.

## 6. Judging

- 08:31:48 approval by Suhail (decision card) to download the zip with the 14 run files (57,838,004 bytes) from MATLAB Drive to the laptop.
  All 15 files arrived unchanged (MD5).
- About 08:35: `compare_with_predictions.py`, unchanged since the lock: 100 of 100 checks pass, 9 of 9 rows of predictions hold. All 29
  locked files were checked against their MD5 just before.
- `check_numbers_with_separate_code.py`: same answers. `look_back_at_false_alarms.py`: a look back, not a result.
- The raw files are not in this repository (68 MB). Checksums: `results/raw_files_md5.txt`.
