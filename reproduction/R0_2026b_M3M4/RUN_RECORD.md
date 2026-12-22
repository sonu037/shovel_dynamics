# R0-M3M4-26b: run record

**Batch:** R0-M3M4-26b (spec `SPEC.md`, locked at `eb8019e`; approved by Suhail, typed, 22 Dec 2026, 08:42:33 UTC, SPEC section 12).
**Operator:** Claude (cloud session), through Claude in Chrome on Suhail's laptop Chrome, on Suhail's MATLAB Online login.
**Platform:** MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2, GLNXA64, git 2.53.0, `tempdir` `/tmp/`. Clone `/MATLAB Drive/shovel_dynamics`.
All times are UTC on 22 Dec 2026 (session clock and file system clock agree). IST is UTC + 5:30.

## 1. Before the smoke

- 09:30:21: branch pushed from the laptop up to `8cb8267` (time from the laptop's git reflog; approved by Suhail's card answer at 09:28:47).
- 09:32:43 to 09:42:29: fresh session. Clone at `e828cd4` (the MS02-HLOAD lock), `git status` empty, `git fetch` of `claude/project-thread-n7ihiq` (tip `8a5c405`).
  The HLOAD outputs had already been moved out of the clone on 21 Dec. Two git-ignored Simulink cache items in `M2/scripts/` were left where they are; the driver
  works in separate worktrees and does not use them.
- 09:45:43 to 09:47:04: `git checkout --detach eb8019e`; HEAD `eb8019e7ef94536d9851cb4d5e37afdb8c1f32ec`, `git status` empty.

## 2. Smoke (09:48:03 to 09:55:31, stamp `20261222_094803`, commit `eb8019e`)

**Overall: PASS.** All ten R0-G0 items PASS; the invisible figure was exported in 7.2 s (1488 x 461 px, 29,263 bytes); for each experiment the worktree was clean at its run
commit, every R0-G1 MD5 PASS, the inputs opened, the script resolved to the worktree, the dummy file was copied and verified, the worktree removed.
No file changed, so the run followed (D3). Log: `logs/R0_batch_smoke_log.txt`, console `logs/smoke_console_20261222.txt`.

## 3. Run, first part (from 09:59:59, stamp `20261222_100000`, commit `eb8019e`): technical stop during MS03-IND1

- Fresh session (09:59). R0-G0 all PASS.
- **MS03-SUITE** (header 10:08:29): R0-G1 PASS, PASS in 17.4 s, 4 files copied and verified, worktree removed.
- **MS03-IND1** (header 10:09:56): R0-G1 PASS; the script started at 10:11:00 and printed everything up to its validity line (`VALIDITY (G1 and G2): PASS`, P1 to P3 HOLD).
  It then stopped in `exportgraphics` (script line 193) with MATLAB's warning "Graphics timeout occurred".
- **Cause:** the laptop went offline between 10:00 and 10:08 (the browser tab received nothing after the first three lines of the log). MATLAB Online draws figures in the connected
  browser; without one the export waits. The computation does not need the browser. The smoke had passed the same step with the browser connected.
- 10:15: the operator found the browser unreachable and asked Suhail to wake the laptop (10:16). 10:34: Suhail answered "done".
- 10:35 to 10:38: nothing had been written since 10:11, so this is a technical stop by SPEC section 9 (no output for 15 minutes). 10:38: the operator interrupted the command
  (Ctrl+C). MATLAB confirmed the place: `matlab.graphics.internal.export.exportTo`, called from line 193 of the script.
- 10:40: the partial output was kept, by hand as section 9 provides: `out/MS03-IND1` renamed to `out/MS03-IND1_STOPPED_20261222_100000`, and the script's own log
  `MS03_IND1_log_20261222_101100.txt` copied into it from the worktree. The script had not yet written its `.mat` file.

## 4. Restart at MS03-IND1 (from 10:41:41, stamp `20261222_104142`, commit `eb8019e`)

The one restart that SPEC section 9 allows: fresh session, `run_R0_M3M4('run', 'MS03-IND1')`, nothing changed.

- R0-G0 all PASS.
- **MS03-IND1** (header 10:49:47): R0-G1 PASS, PASS in 33.2 s, 3 files copied and verified (`.mat`, figure, log; stamp `20261222_105058`), worktree removed.
- **MS04-IND1** (header 10:51:35): R0-G1 PASS, PASS in 31.4 s, 3 files copied and verified (stamp `20261222_105239`), worktree removed.
- 10:53:15: end of the batch, **Overall: PASS**.

The restarted driver ran only MS03-IND1 and MS04-IND1; MS03-SUITE comes from the first part (section 3). `out/R0_batch_run_log.txt` holds both parts.

## 5. Transfer (10:54 to 11:01)

- Fresh session: `out/`, the consoles and the smoke log packed with a list of MD5s (`R0_TRANSFER_MD5.txt`, 23 files) into `R0_M3M4_26b_results_20261222.zip`: 1,415,992 bytes,
  MD5 `b31a124fab58eb784d2ba19afc684867`. Copy in `/MATLAB Drive/r0_m3m4_logs/`. Downloaded with Chrome.
- Laptop: size and MD5 of the zip as above; all 23 files match the list, no other file; `out/MANIFEST.csv` agrees with the files. Commit `9f870ca42bdee1fb5a57d59d91b21eda80a6857b`
  (24 files added, nothing else, parent `8a5c405`), pushed fast-forward; `main` unchanged at `9534145`. The committed files have the same MD5s.
- Cloud: fetched, all 23 MD5s checked again.
- The two `.slx` files store the names of their creator and last editor in their properties, as the public models on `main` already do. The text files hold nothing private.
- 11:00: `out/` moved out of the MATLAB Online clone to `/MATLAB Drive/r0_m3m4_logs/out_moved_20261222`, so that the clone is clean for the next experiment.

**One extra file:** `out/MS03-SUITE/unexpected/M3/model/M3_DiscreteObserver_30Hz.slx.r2025b`. Simulink R2026b makes it by itself when it saves a model from an older release. It is
byte-identical to the input `M2/model/M2_TorqueDriven.slx` (MD5 `c1319750...`). The driver listed it as unexpected and kept it, as designed.

## 6. Comparison (11:02)

`/tmp/aenv/bin/python -I reproduction/R0_2026b_M3M4/compare_R0_M3M4.py` (Python 3.13.18, numpy 2.5.5, scipy 1.18.1, h5py 3.16.0) from `9f870ca`, clean tree, exit code 0. Report:
`comparison/`. Result: `RESULTS.md`.

## 7. Deviations from the spec

- The technical stop and the one restart (sections 3 and 4). SPEC section 9 allows it. No file, setting or bound was changed.
- The partial output of MS03-IND1 was moved by hand, because the driver was stopped inside the script. SPEC section 9 provides for this.
- **Lesson for later runs:** the laptop must stay awake with the MATLAB window open while a script exports figures, not only at the start.

## 8. Correction to this record

- 22 Dec 2026, before the first push of this file: section 1 gave the time of the branch push as "About 09:20". That was an estimate and it was wrong. The laptop's git reflog gives 09:30:21, after the approval at
  09:28:47. The other times were not affected; 10:16 in section 3 was checked against the message itself (10:16:03).
