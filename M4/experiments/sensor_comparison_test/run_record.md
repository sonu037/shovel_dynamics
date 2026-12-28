# Sensor comparison test: run record

Plan: `test_plan.md` in this folder, locked in commit `15be66b`. All times are UTC on 23 Dec 2026.
Approvals: Suhail chose "Approve the plan as written" at 10:10:41 (scripts, push, Parts A to C, results) and typed "yes" at 10:55:21
to the push of the plan and the scripts.
Platforms: cloud, Python 3.13.18, numpy 2.5.5, scipy 1.18.1; MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2, driven through
Claude in Chrome on the laptop.

## 1. Locks

- `15be66b` (10:12:00): plan and all Python scripts, `locked_files_md5.txt`. Nothing had been computed.
- `596ecdb` (10:16:08): MATLAB script of Part B with code tests, `locked_files_md5_part_b.txt` with 13 files. The numbers of the slow
  load were already known then. The limits, filters and predictions had been locked before.
- Both pushed through the laptop and read back from GitHub at 10:58. Branch `claude/project-thread-wwv8vq`; main unchanged (`9534145`).

## 2. Part A, slow load

- Finished 10:12:27. `design/compare_sensors.py --shovel simscape --seed 202612231010 --loads "slow load"` on the saved runs A5 and B5 of
  the audited rope and rack experiment. Output `results/slow_load_output.txt`, `results/slow_load.json`.

## 3. Part C, random shovels

- 10:12 to 10:22:32, `design/random_shovels.py`, 200 shovels of each type, seed 202612231010 (date and minute of the approval), all usable.
  Table `results/random_shovels.csv` (MD5 `c2300f8b3824dbc0e51426b3fe646b8f`).

## 4. Part B, sudden changes

- Control run of 12 s at about 11:00, commit `596ecdb`: all checks pass, equal to the saved run. Nothing kept.
- 11:02:20 to 11:12, one start, no restart: `run_sudden_changes`, commit `596ecdb`, clean 1, 13 locked files PASS. The control run again (43 s),
  then two runs of 72 s (314 and 236 s). `MACHINE CHECKS: PASS`, model file on disk unchanged (`results/run_sudden_changes_log.txt`).
- One zip (8,945,055 bytes, MD5 `76c67229887286790aec3b68370616f7`) from MATLAB Drive by Chrome download. The MD5 of the zip and of the
  three files inside equal the values printed on MATLAB Online.

| File | MD5 |
| --- | --- |
| `run_geometry_only_sudden_changes.mat` | `b1568e7dfe6065d97731b3c2d7f6ad8f` |
| `run_with_drives_sudden_changes.mat` | `c5673bee93dc03c8335c61ab9127bb39` |
| `run_sudden_changes_log.txt` | `0b3ffca02bb324d0384ab2a276c80f20` |

## 5. Evaluation

- 11:15 to 11:16, locked scripts: `check_new_runs.py` (all pass, `results/check_new_runs_output.txt`), then `design/compare_sensors.py` with
  "slow load and sudden changes" (`results/sudden_changes_output.txt`, `results/sudden_changes.json`), then `judge_answers.py`
  (`results/answers_output.txt`): 108 of 108 numbers inside the allowed difference, answers encoders, yes, no.
- All files of both lock lists are unchanged after the evaluation.

## 6. Written after the lock, without influence on the answers

- `check_numbers_with_separate_code.py`: 28 of 28, 28 of 28 and 40 of 40 numbers agree (`results/*_separate_check.txt`).
- `draw_result_figures.py`: the three figures, drawn only from the result files; plotted numbers in `results/figures_output.txt`.
- `seen_after_the_test/`: effect of the noise read from a published field record. Not part of the test.
