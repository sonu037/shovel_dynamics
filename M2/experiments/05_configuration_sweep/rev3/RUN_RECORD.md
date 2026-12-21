# MS02P05 rev3: run record

**Revision:** MS02P05 rev3, run kind R1 (corrected rerun), spec `SPEC.md` in this folder, locked at
`c5475c578a5c2d205c7353e717889922a8fc21ec` (parent `9a40ecd`, the draft chain from `acd552d`).
**Approval:** Suhail typed "yes" in the project chat at 13:29:05 UTC on 21 Dec 2026, in reply to the summary that
asked for "yes to both" (this revision and MS02-HLOAD). It covers the lock commit, the smoke and the run, with
the run following the smoke only if the smoke passes with no file changed (D3; SPEC section 13).
**Operator:** Claude (cloud session), through Claude in Chrome on Suhail's laptop Chrome (sonu_laptop), on
Suhail's MATLAB Online login (IIT KGP campus licence). Laptop steps through a Remote Control session on the same
laptop.
**Platform:** MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2. Clone `/MATLAB Drive/shovel_dynamics`.
Times are UTC unless marked IST (UTC+5:30); in these sessions `datetime('now')` and the run stamps read UTC.

## 1. Before the smoke

- After the approval (13:29:05 UTC) the laptop pushed the lock bundle; `origin/claude/project-thread-azacd6` = `cd4adae` (the lock
  commit `c5475c5` and the registry commit `cd4adae` on top of `9a40ecd`). `main` unchanged at `9534145`.
- Clone state: at `b1ce09f` (R0 amendment 1) with the untracked folder `reproduction/R0_2026b_M1M2/out/`, a
  copy of the R0 outputs that are tracked on GitHub since `4733979` (the clone had not been moved past
  `b1ce09f`). The folder was moved, unchanged, out of the clone to
  `/MATLAB Drive/r0_logs/R0_out_untracked_copy_moved_20261221` (`movefile` returned 1), so that the checkout
  could restore the tracked copy and the tree could be clean. This is an environment step; no tracked file
  was changed.
- `git fetch origin claude/project-thread-azacd6` and `git checkout --detach c5475c5`: "Updating files: 100%
  (184/184), done", "HEAD is now at c5475c5 lock(p05): MS02P05 rev3 spec locked after Suhail's typed yes";
  `git rev-parse HEAD` = `c5475c578a5c2d205c7353e717889922a8fc21ec`.
- In the same session: `git status --porcelain` returned 0 characters (exit 0); `version` =
  `26.2.0.3468271 (R2026b) Update 2`.
- `exit`; fresh session opened (empty workspace).

## 2. Fresh session: checks and PNG check (13:49:59 UTC)

- Console kept with `diary('/MATLAB Drive/p05_rev3_logs/smoke_console_20261221.txt')` (outside the repository).
- `HEAD c5475c578a5c2d205c7353e717889922a8fc21ec | status chars 0`; `version` 26.2.0.3468271 (R2026b) Update 2.
  The first `git status` of the fresh session took about 8 minutes (git on MATLAB Drive is slow when cold).
- PNG check (SPEC step 2): `exportgraphics` of an invisible figure to `tempdir` wrote `png_check.png`.

## 3. Smoke (stamp `20261221_135857`, ended 13:59:38 UTC, commit `c5475c5`)

Command (SPEC step 3): `d = tempname; mkdir(d); cd(d); addpath('/MATLAB Drive/shovel_dynamics/M2/scripts');
R = run_MS02P05_rev3('SmokeTest', true);` Run time about 41 s. A Mechanics Explorer window opened during the
Simscape runs; it was not touched.

- (a) read-back + control: **PASS**. The read-back equals the baseline run of `M2_LoadInjection` in this
  session in all 18 printed metrics ("identical"), and its signals and time base equal the baseline's bit for
  bit (reported). Baseline 1−R²: q3 7.673420e-24, d4 1.630673e-30 (the R0 MS02P02-rev2 case A values). Control
  A_q3 = 10: 1−R² q3 3.221583e-24 against 7.673420e-24, "differs" (as required); slopes −1.000000 / −1.000000.
- Report against the R2025b file `M2_100kN_0p1111Hz_sp1p50` (not a gate): two of 18 metrics differ in the
  printed digits, q3 oneMinusR2 (file 7.673389e-24, read-back 7.673420e-24) and d4 oneMinusR2 (file
  1.852886e-30, read-back 1.630673e-30); the other 16 identical.
- Spot (smoke: one centre, q3 0 deg, d4 7.3 m): slopes −1.000000 / −1.000000, 1−R² 2.1783e-25 / 2.5577e-30,
  err/eff 1.2e-13 / 2.55e-16, result PASS. (b) 1 of 1 centres PASS; P6 HOLDS.
- Summary: (a) PASS, (b) PASS, (c) PASS, (d) PASS; predictions P1 to P6 HOLD; "OVERALL acceptance: INCOMPLETE
  (smoke test …)", as the script prints for a smoke.
- recover_load prints `Git : unknown (unknown)` for each Simscape run, because it asks git in the working
  folder (a temporary folder). The script's own `R.commit` is the lock commit (below). The same holds for R0;
  `compare_R0.VOLATILE` lists `gitCommit` and `gitDirty`.
- After the smoke (14:01:23 UTC): `git status --porcelain` in the clone 0 characters; `R.commit`
  `c5475c578a5c2d205c7353e717889922a8fc21ec`, `R.smoke` 1, `R.dirty` 0. `diary off`.

**The smoke passes** by SPEC step 3 (no error, (a) PASS, spot PASS, PNG file written, tree clean). No file
changed, so the run followed without asking again (D3).

## 4. Run (fresh session, from 14:02:40 UTC, commit `c5475c5`)

- `exit` ended the smoke session; a fresh session was opened.
- Console kept with `diary('/MATLAB Drive/p05_rev3_logs/run_console_20261221.txt')`.
- 14:02:40 UTC: `d = tempname; mkdir(d); cd(d); addpath('/MATLAB Drive/shovel_dynamics/M2/scripts');
  R = run_MS02P05_rev3;`

- The script began with its clean-tree check (`git status`, slow on a cold session); the header line reads
  `MS02P05 rev3  20261221_140241  commit c5475c578a5c2d205c7353e717889922a8fc21ec` (no DIRTY tag). The script's
  own `diary` (its log file) took over the console from the diary started above, so
  `console/run_console_20261221.txt` holds only the start time (25 bytes); the script's log
  `MS02P05_log_20261221_140241.txt` is the console record of the run.
- Simscape runs from 14:09:19 (map1) to 14:10:22 (summary file) UTC by the file times; the session printed
  14:10:23 UTC at the end. No error, no technical stop. A Mechanics Explorer window opened; it was not touched.
- Printed result: (a) PASS, (b) 10 of 10 PASS, (c) PASS, (d) PASS, P1 to P6 HOLD, "OVERALL acceptance: PASS".
  Saved `rev3/MS02P05_20261221_140241.mat` and the log (19 files in `rev3/`, 7,603,541 bytes).

## 5. MD5s and an empty read on MATLAB Drive (21 Dec, 14:11 to 14:21 UTC)

- In the run session, the Java MD5 of the files in order (as `local_md5`) stopped at the 16th file,
  `MS02P05_map1_…png`, with "Non-scalar value was passed for a scalar argument": `fread` returned 0 bytes although
  `dir` listed 63,166 bytes. A second read gave 0 bytes for map1 to map3 and 47,743 for map4. `md5sum` from the
  shell then read map1, map2 and map4, but map3 (listed 150,000 bytes) still read as empty (the MD5 of zero bytes,
  `d41d8cd9…`) at 14:12, 14:14, 14:15 and 14:17 UTC (`stat`: size 150000, 292 blocks).
- The 15 files hashed before the stop (14 `.mat` and the log) had the same MD5 in the run session and later.
- 14:18 UTC: `exit`; new session. There all four PNGs read in full: map3 MD5 `6c7072e0…`, map1, map2 and map4 the
  same MD5 as read by `md5sum` in the run session. Taken as a read-cache delay of MATLAB Drive for files written by
  `exportgraphics` (observation; no file was rewritten or changed).
- 14:19:47 UTC (new session, console in `/MATLAB Drive/p05_rev3_logs/transfer_console_20261221.txt`, not
  committed): Java MD5 of all 19 files, each read checked against its `dir` size; `imfinfo` of the four PNGs:
  1171×805, 1176×805, 1511×1125, 1173×729. The list is `P05_REV3_TRANSFER_MD5.txt` in this folder (with the two
  console files).

## 6. Transfer (SPEC step 5)

- The 19 files and the two console files staged in `tempdir`, listed with MD5 and size in
  `P05_REV3_TRANSFER_MD5.txt`, zipped to `MS02P05_rev3_results_20261221.zip`: 5,977,596 bytes, MD5
  `0a4276a0e92819a047d1485518dea8a1`; copied to `/MATLAB Drive/p05_rev3_logs/` (same size) and downloaded with
  Chrome (Files panel, about 14:22 UTC).
- Laptop (Remote Control, same approval): the zip has the same size and MD5; unzipped to a folder outside the
  repository: 22 files, 21 of 21 listed files the same size and MD5, no unlisted file. Branch fast-forwarded to
  `cd4adae`; the 22 files copied into this folder and checked again (21 of 21); none ignored; no line-ending
  conversion (22 of 22 stored blobs equal the files). Commit `d522434501d56fce7afac416492e8c6cf3848ca6` (tree
  `f2e907b82e37b72d6cc461f1ede91a8572062cf9`, parent `cd4adae`, 22 files added, nothing else changed; committed
  14:24:48 UTC), pushed fast-forward; `main` unchanged at `9534145`.
- The MATLAB Online clone still holds the 19 outputs as untracked files (they are now tracked on GitHub); before
  that clone is moved to another commit they are moved out unchanged, as in section 1.

## 7. Comparison (SPEC step 6)

- 14:26:30 to 14:26:33 UTC, cloud, at `d522434`: `python3 -I
  M2/experiments/05_configuration_sweep/rev3/compare_P05_rev3.py --lock c5475c578a5c2d205c7353e717889922a8fc21ec`
  (tool blob `5ff9ed85`, unchanged since the draft). Exit code 0. K0 to K4 PASS: reproduced. Report
  `comparison/summary.md`, `comparison/fields.csv` (1,338 rows). Results: `RESULTS.md`.

## 8. Files

| File | Bytes | MD5 |
|---|---|---|
| `MS02P05_20261221_140241.mat` | 606,059 | `b3a8457725fe6bda3d7872be14eb8290` |
| `MS02P05_20261221_140241_baseline.mat` | 485,952 | `9b7a0a1c194cdf7e014bcf931a468b37` |
| `MS02P05_20261221_140241_control_Aq3_10.mat` | 485,129 | `135719aff34d259f82c7e7980660b91e` |
| `MS02P05_20261221_140241_readback.mat` | 485,968 | `68c39113dfde93965dc5e854b6bf60c1` |
| `MS02P05_20261221_140241_spot_q3m10_d4_7p3.mat` | 521,832 | `19e877076a78600f6418b0ac1abd9e88` |
| `MS02P05_20261221_140241_spot_q3m20_d4_7p3.mat` | 520,987 | `3d32c8952c3fc7a35d42ed314aedfc75` |
| `MS02P05_20261221_140241_spot_q3m3_d4_7p3.mat` | 523,037 | `9a2e5e93eb71f54d2672343aa6cc8632` |
| `MS02P05_20261221_140241_spot_q3m40_d4_7p3.mat` | 518,750 | `467316ac58b186ba3c7b34ab439b22a5` |
| `MS02P05_20261221_140241_spot_q3p0_d4_4p5.mat` | 527,422 | `125f43e8ed265c5096071333c1393bc3` |
| `MS02P05_20261221_140241_spot_q3p0_d4_7p3.mat` | 523,973 | `179bfe06f07c8b73edfc69d5a19ff90c` |
| `MS02P05_20261221_140241_spot_q3p0_d4_8p5.mat` | 522,415 | `85011124d6e230842a12ca5c3cc2c53e` |
| `MS02P05_20261221_140241_spot_q3p10_d4_7p3.mat` | 521,100 | `183fa402ae7d2300133179f565025104` |
| `MS02P05_20261221_140241_spot_q3p20_d4_7p3.mat` | 519,275 | `57c4902fb0c2b7b248555c39a3ee10fb` |
| `MS02P05_20261221_140241_spot_q3p45_d4_7p3.mat` | 515,548 | `ca41207a0b3ae678e21198c08f0deb6f` |
| `MS02P05_log_20261221_140241.txt` | 24,787 | `b6022c5c78dbc58ac6eed9b14ad028ef` |
| `MS02P05_map1_20261221_140241.png` | 63,166 | `249dc88a8888f1992f49cb84bbd958dc` |
| `MS02P05_map2_20261221_140241.png` | 40,398 | `51ae1697b376a41e129d25cd638c589b` |
| `MS02P05_map3_20261221_140241.png` | 150,000 | `6c7072e09b377bbbb052a1ad0ca41572` |
| `MS02P05_map4_20261221_140241.png` | 47,743 | `d97cfacd77332de82db055135581cdd7` |
| `console/run_console_20261221.txt` | 25 | `d12afcc38db5dd4d850db8336215a0be` |
| `console/smoke_console_20261221.txt` | 12,463 | `08f5378a66b8784177f26cfdea4620a5` |
