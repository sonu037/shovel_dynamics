# Rope- and rack-driven shovel model: run record

Spec: `SPEC.md` in this folder, approved version in commit `73e65a1`, locked in commit `ba9da27`.
Approvals: Suhail typed "yes" to the spec on 23 Dec 2026 at 05:38:58 UTC (build, one run, push), and "yes" at
06:12:26 UTC to the pushes of this experiment to the branch `claude/project-thread-cihssg`.
Platform: MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2, driven through Claude in Chrome on the
laptop. Git clone `/tmp/shovel` (sparse). All times are UTC on 23 Dec 2026.

## 1. Build (spec section 11, step 3)

- First drawing: the model did not assemble. Simscape needs the y axis of the rack frame to point to the
  pinion and meshes the teeth at an absolute angle. After the frame was turned and shifted, the short checks
  passed. Two block names were changed because of a name clash.
- The canvas was then redrawn with one block per part. On 12 s of run B6 the two drawings agree within 4e-7 of
  the peak in every force and within 3e-6 in the accelerations.
- Final build 06:39:53. `M2/model/rope_rack_shovel.slx`, 274,714 bytes, MD5
  `a8a64a1785f41e540876b11751f17302`; receipt `rope_rack_shovel_build_receipt.txt`.
- Build checks 06:42:07 on 12 s of runs A5, B5 and Z: G0 to G6 PASS (`build_check_console.txt`). The clone had
  the uncommitted new model in it, so the console says "clean 0", and no lock list existed, so it says
  "A1 ... FAIL". Both are expected at this step.
- Before the lock, the rope force ranges of these 12 s were compared with the Python prediction (equal to the
  printed digit). Nothing was changed because of it. This was the only look at a predicted quantity before the
  run.

## 2. Lock (step 4)

- Commit `ba9da27` (06:47:26): model, receipt, scripts, spec with the word LOCKED, and `locked_files_md5.txt`
  with 20 files. Code test and self-test of the comparison script PASS at this commit.
- Pushed through the laptop; GitHub branch read back at `86fe166` (06:49). main unchanged (`9534145`).
- MATLAB Online: clone moved to `ba9da27`; all 20 MD5s equal, `git status` clean.

## 3. Smoke check (step 5)

- 06:50:11, 2 s of runs A5 and B5 at `ba9da27`: A1, G0 and G1, G2, G4, G5, G6 PASS. Nothing saved. Console:
  `smoke_check_console.txt` (MD5 `3a44d040e3b1c67a66d5a49a1fc6e63e`).

## 4. The run (step 6)

- 06:51:22 to 07:48, one start, no restart: `run_rope_rack_shovel_experiment` from the working folder
  `/tmp/run_folder`. The console says commit `ba9da27`, clean 1, A1 PASS for 20 files, G0 PASS for 13 runs.
- 13 cases of 72 s, each simulated in 244 to 301 s. `PLANT GATES: PASS` (`results/run_log.txt`).
- During the run the MATLAB tab was only scrolled to read the console. A background copy of the results folder went
  to MATLAB Drive once a minute. The two did not touch the run folder's files.
- After the run `git status` shows only the new folder `rev1/results/`.

## 5. Transfer and checks

- Three zip files, MATLAB Drive, Chrome download, laptop. SHA-256 of the zips and MD5 of all 15 files equal to
  the values printed on MATLAB Online. Commit `4eb2884` (15 files, unchanged bytes), pushed to
  `claude/project-thread-cihssg`; main unchanged (`9534145`). Fetched in the cloud: all 15 MD5s equal again.
- 07:57:30: `compare_simscape_with_python.py` (locked version, MD5 `509d66d3f8ee114c9348f117c46c04eb`) on the
  committed results, Python in the cloud: 132 checks, 0 failed (`comparison_output.txt`).
- Written after the lock, for presentation and checking only, and without effect on any verdict:
  `draw_results.py` (written during the run, before any result was compared) and `independent_check.py` (written
  after the comparison).
