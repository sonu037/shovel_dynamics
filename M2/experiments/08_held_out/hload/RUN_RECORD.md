# MS02-HLOAD: run record

Spec: `M2/experiments/08_held_out/hload/SPEC.md`, draft `13a0bdc`, locked by `e828cd4`.
Approval: Suhail typed "yes" in the project chat on 2026-12-21 at 13:29:05 UTC (18:59 IST). It was his
reply to the coordinator's Phase 1 summary, which said that the P05 rev3 rerun and this experiment both
waited on his "yes to both". (The locked SPEC says "in reply to the request for 'yes to both'"; this is
the exact context, recorded here because the SPEC is not edited after the lock.)
Platform: MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2, driven through Claude in Chrome on
the laptop's Chrome. Clone `/MATLAB Drive/shovel_dynamics`. All times UTC.

## 1. Build (SPEC section 10, step 1)

- Fresh session 14:24 UTC. Diary `/MATLAB Drive/hload_logs/build_console_20261221.txt` (15,733 bytes at
  14:48; closed about 14:51).
- `git worktree add /tmp/hload_build 13a0bdc`: 14:24:44 to 14:44:18 (1,570 files; slow on MATLAB Drive);
  `git status` in the worktree clean.
- From an empty `tempname` folder: `addpath('/tmp/hload_build/M2/scripts'); build_M2_TorqueDriven_Validation_Fx`,
  14:46:02 to 14:46:30. The builder asserts every check (source MD5, block types and settings before and
  after, empty model workspace) before it writes the receipt; it wrote the receipt, so all passed.
- Builder MD5 `f038da04baf803d166306d88dd7ef350` (SPEC section 6). Source MD5
  `902455804eb0efb7f6f341e74b52bc7b`.
- Output `M2/model/M2_TorqueDriven_Validation_Fx.slx` 126,657 bytes, MD5 `914cb8650740ae769e4fadf6e2493b35`;
  receipt `M2_TorqueDriven_Validation_Fx_BUILD.txt` 606 bytes, MD5 `ad5af3d1f5fc5695e117fbceea954aac`
  ("Built: 2026-12-21 14:46:30"; the MATLAB Online clock is UTC). Worktree `git status`: only these two
  files untracked.
- Copied to `/MATLAB Drive/hload_logs/` (MD5s of the copies checked: same), downloaded with Chrome (Files
  panel, about 14:49), worktree removed with `git worktree remove --force` at 14:50:25 (rc 0).

## 2. Environment step before the smoke

- About 14:51: the 19 untracked MS02P05 rev3 outputs (stamp 20261221_140241, already committed unchanged in
  `d522434`) were moved out of the clone to
  `/MATLAB Drive/p05_rev3_logs/rev3_outputs_untracked_copy_moved_20261221/` (19 files), so that the clone is
  clean for gate A0. Same step as for the R0 outputs before MS02P05 rev3.

## 3. Lock commit (SPEC section 10, step 2), laptop

- Downloads checked on the laptop: `.slx` 126,657 bytes MD5 `914cb865...`, receipt 606 bytes MD5
  `ad5af3d1...` (match); receipt Output line names `914cb865...`.
- Branch fast-forwarded to `d522434`; files copied to `M2/model/`; SPEC.md patched (status paragraph and the
  last row of section 6 only); SPEC.md blob `1906ee5` -> `456ba3f52563a7e5187bd221ecb713d13287caa9` as
  required (the first copy of the patch lost three spaces; the hash check caught it before anything changed).
- Commit `e828cd48c7170ceece922886b922f8b039d49ce7` (parent `d522434`, tree `c70cf67d`), pushed first try
  (fast-forward). Blobs: `.slx` `6098f520`, receipt `2ae469f9`. main unchanged (`9534145`).
- Laptop review of the built model against the P08B model (block by block): only the force path differs
  (new Fx input, combined with Fy, applied to the load block and logged); no block removed; solver ode15s,
  RelTol 1e-8, AbsTol 1e-9, MaxStep 1e-3 equal. Saving in R2026b added three Solver Configuration
  parameters (CanonicalOrdering, OptimizeIntermediates, MulticoreSolverChoice), apparently R2026b defaults
  (not confirmed). Gate H1 (copy vs P08B plant, same inputs) tests whether they change any signal.
- Laptop only: its working copy of `run_MS02P08B_simscape.m` has CRLF line endings (MD5 differs from the git
  blob), so gate A1 would stop a run from the laptop clone. Not relevant to MATLAB Online (LF clone).

## 4. Smoke (SPEC section 10, step 3)

- Fresh session 14:53:59. Diary `/MATLAB Drive/hload_logs/smoke_console_20261221.txt` (closed after the
  checks: 13,279 bytes, 84 non-empty lines, MD5 `eaf1450158f66a733c4c77e79d22c76b`).
- `git status --porcelain` at `c5475c5`: clean (380 s; first call in a fresh session).
- `git fetch origin claude/project-thread-azacd6` and `git checkout --detach e828cd4` (26 files updated);
  HEAD `e828cd48c7170ceece922886b922f8b039d49ce7`; status clean; `md5sum` of the seven files of section 6
  all equal to the table (source 902455..., copy 914cb8..., receipt ad5af3..., P08B script 5149809b...,
  builder f038da04..., run script 63baee14..., predict 143e4c2e...). 170 s.
- Smoke 15:06:01 to 15:06:38 UTC from `/tmp/tp4fd3f35d_f51b_445b_aace_5bd625054538` (empty `tempname`):
  `addpath('/MATLAB Drive/shovel_dynamics/M2/scripts'); Rs = run_MS02_HLOAD('SmokeTest', true)`.
  Printed: stamp 20261221_150601, commit e828cd4, clean 1 (A0); A1 PASS (source, copy = receipt, P08B
  script, builder); G0 PASS (Md 54300.0, c -1.3200, Izz 287900.0, fv3 3800, fv4 1473.0, fc3 340.0,
  fc4 480.0, g 9.80665); H0 PASS; baseline P08B smoke (E0, 2 s): its G0, G3, G4, G5 PASS, its G1 and G2
  printed FAIL and not counted in a smoke (its own rule), B0 PASS; E0_V on the copy: G1 PASS (printed,
  not counted), G2 printed FAIL (2 s; not counted), G3 PASS, G4 PASS (2.98e-12 of peak Q3), H1 PASS (grid
  same, every max relative difference 0.00e+00, max|Fx| 0); E0_XY: G1 PASS, G2 FAIL (not counted), G3 PASS,
  G4 PASS (3.90e-12 of peak Q3, 1.75e-15 of 100 kN); T identity max|Fy_T - Fy| 1.301e-07 N,
  max|Fx_T - Fx| 1.412e-07 N; S identity max|e_S + Fx tan q3| 2.833e-07 N.
  `GATES OVERALL: PASS  (smoke test: G1, G2 and predictions not evaluated)`. Saves nothing.
- `git status --porcelain` after the smoke (15:07:44): clean, HEAD e828cd4. No file changed, so D3 lets the
  full run start without a new approval.

## 5. Full run (SPEC section 10, step 4)

- `exit` and a fresh session (about 15:10). From the session's first prompt, exactly the SPEC command:
  `d = tempname; mkdir(d); cd(d); addpath('/MATLAB Drive/shovel_dynamics/M2/scripts');
  diary('/MATLAB Drive/hload_logs/MS02_HLOAD_log.txt'); R = run_MS02_HLOAD; diary off`.
- Log line 1: `MS02-HLOAD  20261221_151146 UTC  commit e828cd48c7170ceece922886b922f8b039d49ce7  clean 1  smoke 0`
  (the first `git status` of the fresh session took most of the time before 15:11:46). Results file written
  15:19; the log ends with `GATES OVERALL: PASS` and
  `Saved .../M2/experiments/08_held_out/hload/MS02_HLOAD_results.mat  (MD5 58d800bec67b8722051128591fe11614)`.
- One run; no stop, no restart.

## 6. Transfer (SPEC section 10, step 5)

- `exit` and a fresh session (15:27:45; MATLAB Drive read lag, see MS02P05 rev3 RUN_RECORD section 5).
  Diary `/MATLAB Drive/hload_logs/transfer_console_20261221.txt`. `cp` of the results file to
  `/MATLAB Drive/hload_logs/`; `md5sum`: results file in the clone and the copy both
  `58d800bec67b8722051128591fe11614` (11,541,223 bytes), equal to the MD5 the script printed; log
  `5823a1cb4c3d431ba09309c5057322d1` (11,864 bytes, 136 lines); build console `c9f1de2ca4cd31f6154e1a4695ab5b6e`
  (17,030 bytes); smoke console `eaf1450158f66a733c4c77e79d22c76b` (13,279 bytes).
- Downloaded with Chrome (Files panel, 15:28-15:29): results file, log, build and smoke consoles.
- 15:29:58: the untracked results file was moved out of the clone, unchanged, to
  `/MATLAB Drive/hload_logs/results_untracked_copy_moved_20261221/` (MD5 checked), so the clone can check out
  the run commit later.
- The transfer console `/MATLAB Drive/hload_logs/transfer_console_20261221.txt` stays on MATLAB Drive (not
  committed); its MD5 lines are in `HLOAD_TRANSFER_MD5.txt`.
- The laptop and its Chrome were offline from about 15:30 UTC on 21 Dec until the morning of 22 Dec.
- Laptop (Remote Control, same approval), 22 Dec: the four downloaded files have the sizes and MD5s of
  `HLOAD_TRANSFER_MD5.txt`, in Downloads and again after copying into this folder; ten selected values of the
  prediction tables checked against the log. Branch at `e828cd4`. Commit
  `97a02b16068ccffc2764ad0683492bf92a2f1bf5` (tree `f2f4f745`, parent `e828cd4`; committed 2026-12-22 11:19:11 IST,
  05:49:11 UTC): the results file, the log, the two console files and `HLOAD_TRANSFER_MD5.txt` (5 files added,
  nothing else changed); every stored blob equals the downloaded file (no line-ending conversion). Pushed
  fast-forward, first try (GitHub push 05:49:41 UTC); `main` unchanged at `9534145`.
- The P05 rev3 records, prepared before the laptop slept on top of `e828cd4`, were rebased onto `97a02b1` in the
  cloud (`05ab65b`, `073c066`) and pushed by the laptop on 22 Dec (GitHub push 05:58:47 UTC). No HLOAD file changed.

## 7. Results and checks

- Cloud, 22 Dec, at `073c066`: `check_HLOAD_tables.py` (added after the run, not in the spec) recomputes every
  error table from the saved signals in Python; largest difference from the MATLAB tables 7.3e-14 kN. Output
  `check_HLOAD_tables_output.txt`. Answers, gates and predictions: `RESULTS.md`.

## 8. Files

| File (this folder) | Bytes | MD5 | Commit |
|---|---|---|---|
| `MS02_HLOAD_results.mat` | 11,541,223 | `58d800bec67b8722051128591fe11614` | `97a02b1` |
| `MS02_HLOAD_log.txt` | 11,864 | `5823a1cb4c3d431ba09309c5057322d1` | `97a02b1` |
| `console/build_console_20261221.txt` | 17,030 | `c9f1de2ca4cd31f6154e1a4695ab5b6e` | `97a02b1` |
| `console/smoke_console_20261221.txt` | 13,279 | `eaf1450158f66a733c4c77e79d22c76b` | `97a02b1` |
| `HLOAD_TRANSFER_MD5.txt` | 279 | (git blob `375578d9`) | `97a02b1` |
| `../../../model/M2_TorqueDriven_Validation_Fx.slx` | 126,657 | `914cb8650740ae769e4fadf6e2493b35` | `e828cd4` |
| `../../../model/M2_TorqueDriven_Validation_Fx_BUILD.txt` | 606 | `ad5af3d1f5fc5695e117fbceea954aac` | `e828cd4` |

## 9. Corrections (22 Dec 2026, from the laptop's review of this record before it pushed `2d6bfdb`)

No number of the run or of `RESULTS.md` changes. The text above is left as committed in `9afd9b1`.

1. Section 3: the laptop branch was already at `d522434` (its own commit of the P05 rev3 outputs), so nothing was
   fast-forwarded before the lock commit.
2. Section 6, laptop part: two steps were on 21 Dec at about 15:31 UTC, just before the laptop went offline: the
   first size and MD5 check of the four downloads and the check of ten values against the SPEC prediction table.
   On 22 Dec at about 05:48 UTC the laptop checked the Downloads MD5s again, copied the files into this folder and
   checked size and MD5 in place.
3. Section 6: `HLOAD_TRANSFER_MD5.txt` was written by the laptop on 22 Dec from the four MD5 lines of the transfer
   console (UTF-8, LF); its blob was checked to be `375578d9` before the commit.
4. Section 6: the P05 rev3 records push is 05:58:46 UTC in the laptop's git reflog and 05:58:47 UTC in GitHub's
   activity record (the time given above).
5. `M2_README.md`: the dated note of 22 Dec said that this run "closes audit finding 12 for P08B". Changed on
   22 Dec to "addresses": the status of a finding changes only with Suhail's agreement.
