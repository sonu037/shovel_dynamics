# Branches

Every branch on `origin`, read on 19 Dec 2026. No branch is deleted. "Ahead" counts commits not on `main`.
Re-read with `git fetch origin` and `git log --oneline origin/main..origin/<branch>` before acting on a row.

## The audited chain (one line of history)

Each branch below starts at the tip of the one above it, so the last one holds all of them.
Decision D2: one pull request takes `claude/m2-p08b-addendum` into `main` once its results are recorded.

| Branch | Tip | Ahead | Last commit | Holds |
|---|---|---|---|---|
| `main` | 9534145 | 0 | 1 Dec | Baseline before the December audit (WK-20 CAD v05, bib fix) |
| `claude/dynamic-modelling-milestones-772013` | fe25cbd | 30 | 3 Dec | M1 closure; MS02P01-P04 rev2, P02 rev3; P03/P04 audit and figures |
| `claude/intelligent-ardinghelli-786208` | 3079903 | 31 | 3 Dec | P06/P07/P08 audit (`M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md`, 12 findings) |
| `claude/m2-p06-rev2` | 6eeb535 | 35 | 18 Dec | MS02P06 rev2 (freeze 714e3fa, run dc7bbac, results 6eeb535) |
| `claude/m2-p07-rev2` | 029e0ff | 44 | 18 Dec | P08 Part A records fix c5e36df; MS02P07 rev2 (freeze 132aeaa, run 92c39b1, results 029e0ff) |
| `claude/m2-test2-rev2` | 43ea12d | 48 | 19 Dec | Test2 rev2 (freeze 58cb7b7, run c59236c, results 43ea12d) |
| `claude/m2-p08b-addendum` | 1f2d531 | 52 | 19 Dec | P08B addendum (freeze c4e031d, run 1f2d531); RESULTS.md pending in the M2 audit thread |
| `claude/project-thread-v4af3g` | this branch | | 19 Dec | `registry/` (this folder) on top of the chain |

## Side branches with work not on the chain

| Branch | Tip | Ahead | Date | Holds | What to do |
|---|---|---|---|---|---|
| `audit/m1-m6-register` | 6e66b6d | 1 | 19 Nov | `audit/AUDIT_REGISTER_M1_M6.md`: M1 findings (M1-01 saddle passive in the model, rope-driven on the machine; 3 critical) | Phase 1: give each finding a status in a dated record on the chain; do not merge as is |
| `claude/m2-audit-findings-305062` | 0cdf5c6 | 2 | 19 Nov | `audit/M2/M2_AUDIT_FINDINGS.md` and corrections to claims, README, log | Partly corrected on 3 Dec (e.g. F4 was wrong); bring in as a dated record with the forensic files below |

## Autosave branches (snapshots of uncommitted files)

Made by the lab PC's autosave job. Each holds one commit (or a series) of files that were never committed on a working branch.

| Branch | Tip | Base | Holds | Found elsewhere? | What to do |
|---|---|---|---|---|---|
| `autosave` | eaad28e | main 9534145 | 6 snapshots, 1-2 Dec, 426 paths: `wk20_build` and `c1_495hr_build` CAD, structural options 1b/1c, `machine_c_4100xpc`, `audit/m2_checks` | No | Triage by area; CAD is outside the papers' scope |
| `autosave-wt/dynamic-modelling-milestones-772013` | 0976287 | fe25cbd | `field_data/2026-10-08_DSO-Capture/`: 103 oscilloscope files, 82,989,285 bytes (crowd 8 Oct, hoist 9 Oct) | Committed on this branch 19 Dec (D6), blobs unchanged; `field_data/README.md` | Nothing more |
| `autosave-wt/m2-audit-findings-305062` | d07ff82 | 0cdf5c6 | `forensic/` phases 0-8 of 19 Nov, 311 files, 3,652,326 bytes | Committed on this branch 19 Dec (D6), blobs unchanged; `forensic/PROVENANCE.md` | Nothing more |
| `autosave-wt/intelligent-ardinghelli-786208` | a54ad87 | | 5 files | Yes: already an ancestor of the chain | Nothing |
| `autosave-wt/mtex-library-evaluation-318fe3` | 40404e0 | main 9534145 | 4 snapshots, 69 files under `structural/` and machine B | No | Outside the papers' scope; leave |
| `claude/mtex-library-evaluation-318fe3` | 9534145 | | Same as `main` | | Nothing |

## Copies outside git

| Copy | What | Authoritative? |
|---|---|---|
| MATLAB Drive `/MATLAB Drive/shovel_dynamics` | Clone made 19 Dec at f61dde1 for MATLAB Online runs | No; results go to git the same day |
| MATLAB Drive `/MATLAB Drive/p08b_logs/` | P08B smoke logs (smoke 2 MD5 4134a169...) and the full-run log | Full-run log committed in 1f2d531; smoke logs only there |
| USB E: `E:\shovel_dynamics_digital_twin\shovel-dynamics` | Lab-PC working copy, main 460d872 (7 Sep) with 600 dirty files; logs of audit scripts 110-113 (3 Dec) | Only for the 110-113 logs, to be committed with hashes |
| Google Drive `shovel-dynamics` | Lab-PC repository synced to 2 Dec 10:20 UTC | No |
| Laptop `C:\shovel-dynamics\shovel_dynamics` | Working clone used to commit and push | Same as origin once pushed |

Lost with the lab PC: the job 138 log (36 MS02P06 rev2 P8 values cannot be checked), full versions of the two truncated protocol files.
