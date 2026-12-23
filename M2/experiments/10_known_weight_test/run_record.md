# Known-weight test: run record

Plan: `test_plan.md` in this folder, locked in commit `c041d3a`. All times are UTC on 23 Dec 2026.
Approvals: Suhail chose "Approve the plan as written" at 08:50:20 (scripts, push, one run, random shovels, results) and typed
"yes" at 09:01:28 to the push of the plan and the scripts.
Platform: MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2, driven through Claude in Chrome on the laptop. Python in the cloud.

## 1. Lock

- Commit `c041d3a` (08:58:06): plan, MATLAB settings and run script, code tests, comparison script, `locked_files_md5.txt` with 23 files.
- Pushed through the laptop and read back from GitHub at 09:01:56. Branch `claude/project-thread-6m6tr7`; main unchanged (`9534145`).
- The two commits were remade once before the push, because the byline held a surname and a private document link. No number changed.

## 2. Short trial in MATLAB Online

- 12 s of the runs geometry only 4 and 8 and with drives 5 and 7, at commit `c041d3a`. All machine checks pass. Nothing was kept as a
  result. Console: `short_trial_console.txt` (MD5 `4c87dd574da7de6c07b874f4925a5c5f`).

## 3. The run

- 09:07:24 to about 10:22, one start, no restart: `run_known_weight_test` at commit `c041d3a`, clean 1, all locked files PASS.
- 16 cases of 72 s, each simulated in 246 to 340 s. `MACHINE CHECKS: PASS` (`results/run_log.txt`,
  MD5 `39d72550252248542b298e5af473a077`).
- After the run `git status` showed only the new results folder.

## 4. Random shovels

- 09:05:10 to 09:09:38, `design/random_shovels.py` at the locked version, 400 shovels, seed 202612230850 (date and minute of the
  approval), 800 rows, all usable. Table: `results/random_shovels.csv` (MD5 `8ade2d87debe3476d3094a1c3720f63c`).
- A first start with the Python option `-I` stopped with a missing module before anything was computed. The second start is the
  one kept.

## 5. Transfer and comparison

- One zip (64,755,140 bytes, SHA-256 `cd69ab05c3238f44187d3d5e0d875983418e0485ad5b50be8a5e32be30f0c6a2`) from MATLAB Drive by Chrome
  download. The SHA-256 and the MD5 of all 16 signal files equal the values printed on MATLAB Online.
- Signals and log committed unchanged in `fe5d2ad`; the table of random shovels in `bb4dd3a`.
- `compare_with_predictions.py` (locked version, MD5 `2d422d9fc2a880749cab1ac9328316cf`): 132 checks, 0 failed, 6 of 6 rows of
  predictions hold, answer yes (`comparison_output.txt`).
- All 23 locked files are unchanged after the comparison.

## 6. Written after the lock, without influence on the answer

- `check_numbers_with_separate_code.py` and `draw_results.py`: written at about 09:10, after the random shovels and before the run
  had ended. Output of the first: `separate_check_output.txt`.
- `results/random_shovels_summary.txt`: printed by the locked script `design/summarise_random_shovels.py`.
