# Which motor signals are enough: run record

Plan: `test_plan.md` in this folder, locked in commit `701ceb3`. All times are UTC on 24 Dec 2026.
Approvals by Suhail: 08:48:07 the plan (decision card); 09:41:29 typed "yes" to the push of the lock and the one run.
Platform: MATLAB 26.2.0.3476561 (R2026b) Update 3 on the laptop, batch mode, driven by Claude. Python 3 in the cloud.

## 1. Before the lock: code tests only

- About 09:05 to 09:28: the Simulink model was built three times and tested with 12 s of a motor heat that is not in the plan (1.10). The first two builds had blocks that
  overlapped or showed faint pictures; only the drawing changed, the signals stayed the same. Simulink and Python differ by at most 2.0e-6 of the
  rated value (`code_tests/compare_trial_with_python_output.txt`).
- Twenty trial draws (start numbers 1 to 20) for the predictions. The self-test of the comparison passes and catches five planted mistakes.

## 2. Lock

- Commit `701ceb3`: plan, scripts, model, predictions, `locked_files_md5.txt` with 24 files.
- Pushed at 09:42 and read back from GitHub before the first calculation. Branch `claude/project-thread-025199`; main unchanged (`9534145`).

## 3. Random shovels

- 09:42:59, `design/random_shovels_with_motors.py 202612240848 400` at the locked version. One start, no repeat. 400 different shovels, all numbers finite.

## 4. Four runs in Simulink

- Fresh copy from GitHub at commit `701ceb3`, no local change, all 24 locked files equal to `locked_files_md5.txt`, both saved shovel runs the right ones.
- 09:46:09 to 09:52, one start, no error, no warning. The model file on disk is unchanged.
- Shorter than the 14 minutes expected: the first run took 139 s, the others 14 to 31 s.
- All four files arrived in the cloud unchanged; the checksums in `results/run_log.txt` are the ones in `results/raw_files_md5.txt`.

## 5. Judging

- 09:56: `compare_with_predictions.py`, unchanged since the lock: 49 of 49 checks pass, 30 of 30 rows of predictions hold. All locked files were
  checked against their MD5 just before.
- `separate_check.py` on all 400 random shovels: same six answers.
- After the answers: `draw_results.py` and `look_at_october_recordings.py`. They change no answer.
- The raw files are not in this repository (67 MB). Checksums: `results/raw_files_md5.txt`.
