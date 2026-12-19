# Forensic audit M2–M6: Phases 0–2 (preservation, inventory, Git history)

Date: 2026-11-19. Auditor: Claude (Opus 5.5), working from the user's mega-prompt.
Status: **Phases 0–2 complete. Phases 3–10 not started.** No experiment was run in these phases.

Throughout, **FACT** means verified from Git objects, file contents or hashes. **UNKNOWN** means
the evidence is not available. Interpretations are labelled as such.

---

## Declarations the reader needs first

1. **Earlier work by this auditor in the same session (before the mega-prompt).** On branch
   `claude/m2-audit-findings-305062`, which is **not merged into `main`**, I made two commits:
   `6fac79a` (adds `audit/M2/`) and `0cdf5c6` (edits `claims.md`, `M2_README.md`,
   `research_log.md`, `recover_load.m`, two P06 scripts, the Test2 script and two
   `M3/m2_audit_archive` scripts). Before that, in the same session, I re-simulated 6 M2 cases with
   `Save=false` (no files written). **`main` (202ce39) contains none of this.** This forensic audit
   treats `main` at `202ce39` as the object under audit, and treats my branch commits as later
   annotations, not as evidence.
2. **One write to the original repository in this phase.** While inspecting dangling objects I ran
   `git update-ref` to create `refs/forensic/dangling-c5309ab` and deleted it in the same command.
   The net effect is zero: `git for-each-ref refs/forensic` is empty, no reflog was created under
   `.git/logs/refs`, and `git status` is unchanged. It should not have happened. Every other
   operation on the original was read-only.
3. **Where the outputs are.** Evidence copies are in `C:\Users\IIT KGP\shovel-dynamics-forensic\20261119_forensic\`,
   outside the repository and outside MATLAB Drive. Reports and tools are in this worktree under
   `forensic/`, untracked and not committed. Neither location changes the original checkout's
   `git status`.

---

## Phase 0: Preserved state

| Item | Value (FACT) |
|---|---|
| Repository root | `C:/Users/IIT KGP/MATLAB Drive/shovel-dynamics` |
| Branch | `main` |
| HEAD | `202ce39f38dd3dfe9de2d83dcc48594a8272ea65` (2026-11-18 23:56:08 +0530) |
| Parent | `887fb8b4fb079bce4f89d4f1404efcb735a08533` |
| Tracked modified files | **none** |
| Untracked files | 3, **not created by this auditor**: `audit/AUDIT_REGISTER_M1_M6.md`, `audit/m2_checks/m2_recompute.py`, `audit/m2_checks/m2_recompute_output_20261119.txt` |
| Ignored files (excluding `.MATLABDriveTag`) | 231, of which 129 are `reference/Photos_and_Videos/` (4.4 GB). The rest include `_safety_backups/*.slx` (4 Simulink backups, including `M2_LoadInjection_modified_20261109_backup.slx` and `M2_LoadInjection_HEAD_460d872.slx`), `slprj/` caches, `*.autosave`, `*.slx.original`, `scratch/` and `stage1_results.mat/` |
| Submodules | none |
| Remote | `origin https://github.com/sonu037/shovel_dynamics.git` |
| Branches | `main`, `claude/audit-register-m1-m6-f78cf0` (6e66b6d, another audit session), `claude/m2-audit-findings-305062` (mine), `origin/main`, `origin/audit/m1-m6-register` |
| Tags | `pre-M1M2-reorg` |
| Worktrees | 2 under `.claude/worktrees/`, both with clean status |
| Commits, all refs | 108 |
| Software | MATLAB 25.2.0.3177638 R2025b Update 5; Simulink, Simscape, Simscape Multibody, Driveline and Electrical 25.2; Python 3.14.6, numpy 2.5.1, scipy 1.18.0; git 2.54.0 |

**Preservation (FACT).** All of the following are in the evidence folder:
- `repo_all_refs.bundle` (186 MB, verified with `git bundle verify`; SHA-256 in `.sha256`): the
  full history of every ref.
- `working_tree_sha256.txt`: SHA-256 of all 867 working-tree files outside `.git` and `.claude`.
- `untracked_ignored_copy/`: a copy of all 103 untracked and ignored files (213 MB). The photo
  archive is hashed only, not copied.
- Git index, status (porcelain v2), all-refs log graph, branches, tags, remotes, worktrees, and
  software versions.
- `unreachable_objects/`: the content of every unreachable Git object (see Phase 2.4). A bundle
  does not carry these.

---

## Phase 1: Inventory

Files: `forensic/phase1/phase1_inventory_all.csv` (633 rows: 530 tracked, 3 untracked,
100 ignored) and `phase1_summary.json`.

Columns: path, type, milestone, purpose, depends_on, generates, mentioned_by_scripts,
git_tracked, status, last commit and date, milestone_evidence.

How the milestone was assigned: from content (paths read or written, functions called, models
loaded, MS0x tags in code). Directory location is used only as a fallback and is then labelled
`location only`. 34 code files reference more than one milestone; they are marked
`shared(...)`, with the evidence in the row.

Limitations, stated so the inventory is not over-trusted:
- `generates` captures only literal file names in `save`, `print` and similar calls. Paths built
  at runtime (for example `recover_load.m` → `fullfile(opt.OutDir, [CaseName '.mat'])`) are
  **not** captured. The reverse column (`mentioned_by_scripts`) partly compensates. Exact
  provenance is Phase 3 work and will be traced by hand.
- `.slx` dependencies (which blocks, which workspace variables) are not parsed in Phase 1.
- `.mat` contents were inventoried in the earlier M2 audit only. M3–M6 `.mat` contents are not yet read.

Notable Phase 1 facts:
- `scratch/` is in `.gitignore`, yet 25 files under it are tracked. They include
  `scratch/m1c_canvas_tools/*.m` and `scratch/run_coulomb_verification.m`, which **modified the
  M1C Simscape model** (they open and edit `M1/model/ShovelSimulatorr2025b_M1C.slx`).
- The generator scripts for M2 P07 and P08 exist only in `M3/m2_audit_archive/`. Their headers
  give `M2/scripts/` as their location.
- Several M4 scripts have both a `.m` and a `.py` version. The `.py` versions were all added in
  `202ce39`. Which one produced the current M4 results is a Phase 3 question.

---

## Phase 2: Git history

Files:
- `forensic/phase2/phase2_per_file_summary.csv`: per file, the counts below.
- `phase2_commit_table.csv`: 730 rows, one per (file, commit), each with its change class.
- `phase2_commit_overview.csv`: one row per commit, all 108.
- `phase2_result_overwrites.txt`: every commit that **overwrote** an existing result file.
- `diffs/*.patch`: the full `git log --follow -p` for each of the 276 audited files.

Counts per file:
- all commits, and commits on the file's own path (excluding ancestors found by `--follow`);
- content changes, comment-only changes, and pure moves (no content change);
- distinct versions, and restorations (a later commit returning to an earlier blob).

**These are recorded Git modifications only.** Saves between commits, and uncommitted runs,
cannot be recovered from Git.

### 2.1 How to read the counts

`--follow` on Simulink files is misleading. Each M2 and M3 `.slx` was created as a copy of the M1
model, so Git attributes the M1 history to it. Use `n_commits_own_path`:

| File | All commits (with ancestors) | Own path | Content changes, own path |
|---|---|---|---|
| `M1/model/ShovelSimulatorr2025b_M1C.slx` | 21 | 5 | 5 |
| `M2/model/M2_LoadInjection.slx` | 16 | 9 | 9 |
| `M2/model/M2_LoadInjection_P05.slx` | 17 | 1 | 1 |
| `M2/model/M2_TorqueDriven.slx` | 17 | 1 | 1 |
| `M2/model/M2_TorqueDriven_Validation.slx` | 19 | 2 | 2 |
| `M3/model/M3_DiscreteObserver_30Hz.slx` | 18 | 2 | 2 |
| `M6/model/FourDOFShovelSimulator_M6.slx` | 5 | 3 | 3 |
| `M1/scripts/shovel_params.m` | 5 | 4 | 3 |
| `M1/scripts/shovel_params_wk20.m` | 4 | 4 | 4 |
| `M2/scripts/recover_load.m` | 6 | 6 | 6 (1 of them is mine: `0cdf5c6`) |
| `M4/scripts/run_MS04P06_HeldOutValidation.m` | 4 | 4 | 4 |
| `claims.md` | 26 | 26 | 26 (1 mine) |
| `research_log.md` | 34 | 34 | 34 (1 mine) |

No file was ever restored to an earlier version (restorations = 0 for every file). One commit
is titled "Revert" (`f718a48`), and it touches only `.gitignore`.

### 2.2 M1 physical parameter file (answers part of Phase 7 early)

**FACT.** In `M1/scripts/shovel_params.m`, the numeric values have not changed since
`67680e6` (2026-07-08): g 9.80665, m (Md) 54,300 kg, L_COG 2.82 m, x_ref 1.50 m, c = −1.32 m,
Izz 287,900 kg m², fv3 3,800, fc3 340, fv4 1,473, fc4 480. The content changes were:
- `163f76f`: a comment on Izz.
- `0727f67` (2026-11-13): Coulomb **flags** split into revolute and prismatic.
- `fc749e2` (2026-11-16): flags set true ("WIRED in M1C").

**What did change is the M1C plant model.** Prismatic Coulomb friction was added on 2026-11-11
to 11-13 (`dc33508`, `2053bd1`, `c9af369`) and revolute Coulomb on 2026-11-16 (`fc749e2`). The
comments record different tanh smoothing constants in different places: M1C `tanh(w/0.0003)`
and `tanh(v/0.002)`; P08B `eps = 0.001` on both joints; the P07 script `3e-4` and `1e-3`. So the
plant's structure changed after M1 was declared frozen, with the parameter values held fixed.
Whether this affected any M2–M6 result depends on which model each result used: Phase 3.

`shovel_params_wk20.m` (Machine B) was changed in 4 of 4 commits (2026-11-10 to 11-17). The
value changes are in `diffs/M1__scripts__shovel_params_wk20.m.patch` and go to Phase 7.

### 2.3 Commit pattern (FACT; consequences labelled)

- **64-day gap.** No commit between `460d872` (2026-09-07) and `cdb6b2e` (2026-11-10). Then
  `cdb6b2e` added or changed **124 files**: the first versions of all M3 and M4 code and results,
  the legacy M2 P05–P08 scripts and results, and both M2 torque-driven results.
  - *Consequence:* the evolution of that work before 2026-11-10 is **not recoverable** from Git.
  - *Corroborating FACT:* the P05 pilot archives (`M2_05_d4bias_*.mat`) were produced on
    2026-11-09 and record `gitCommit = 460d872` with a DIRTY flag. They were therefore run on a
    tree whose last commit was two months old, with uncommitted changes.
- **Large mixed commits.** `267acb2` (112 files, repository reorganisation), `cdb6b2e` (124),
  `fc749e2` (35, "resolve DEF-01 through DEF-07"), `202ce39` (64, "Batch 0–2, Tests 1–10, E2E").
  Each mixes code, models, results and documentation, so the commit alone cannot attribute a
  result change to a code change.
- **Result files overwritten in place.** Each version is recoverable from Git, so Phase 6 can
  compare them:

  | Result file | Overwritten by |
  |---|---|
  | `M1 scripts/stage1_results.mat` | 7 commits (2026-07-15 to 07-30) |
  | `M2_null.mat`, `M2_100kN_0p1111Hz_sp1p50.mat` | 3 commits each, all on 2026-08-25 |
  | `M2_100kN_0p1111Hz_s-1p32.mat` | 2 commits |
  | `M2_p08_torque_driven_results.mat` (+ WK20) | `fc749e2` |
  | `MS04P01_quantization_results.mat` | `d196a75`, `fc749e2`, `202ce39` |
  | `MS04P06_heldout_results.mat` | `d196a75`, `2053bd1`, `202ce39` |
  | `MS04P03` and `MS04P04` results | `ff450a4`, `202ce39` (P04 also `fc749e2`) |
  | `MS04P02`, `MS04P05`, `M3_discrete_30Hz_verification.mat` | `fc749e2` |
  | `MS05P03_observer_results.mat` | `1277cd8` |
  | `MS06P04_swing_payload_summary.mat` | `75746d3` |

  `202ce39` added Python versions of the M4 P01, P03, P04 and P06 scripts **in the same commit**
  that overwrote those M4 results. *Hypothesis to test in Phase 3/4, not a finding:* the current M4
  results may have been produced by the Python ports rather than by the MATLAB scripts that
  produced the earlier versions.
- **Every archive-recorded commit exists.** All 12 commits recorded inside result archives are
  present in the history: 5b3861b, 074fac6, cba3bcb, 9fac71c, 01c2a44, 460d872, 15d918e,
  f433c76, 887fb8b, 1afd1e3, 6f6ed82, b830d54. History was not rewritten after those runs. Author
  date equals commit date (same day) for all 108 commits.

### 2.4 Unreachable objects (lost history, now preserved)

`git fsck --unreachable` found 2 commits and 4 blobs that no ref points to:
- `c5309ab` (2026-07-23, message "v", parent `4dcf4de`) is a discarded commit with 17 files,
  including a **different `scripts/stage1_results.mat`** (an M1 result) and a `research_log.md`
  edit. It was replaced by `c9d42e1` (same timestamp).
- `66e5296` (2026-08-28) is a pre-amend version of `4fe0621` (M2 rev 24, same message). It
  differs in `LEARNING.md`.
- The blobs are a PNG, an AVIF image, an older `LEARNING.md` and an older `claims.md`.

All were exported to `unreachable_objects/` with `git archive` and `git cat-file`. Phase 6 will
compare the discarded `stage1_results.mat` with the canonical one.

---

## What could not be verified in Phases 0–2

- How many times a file was saved or run outside commits: **UNKNOWN by construction.**
- Anything that happened during 2026-09-07 → 2026-11-10 apart from the end state committed in
  `cdb6b2e`.
- What the 4 ignored `_safety_backups/*.slx` were used for. They are preserved; their contents
  are compared with the committed models in Phase 4.
- Which version of each `.slx` produced each result. Every archive records a commit hash, but a
  DIRTY flag at run time means the run may have used an uncommitted model. In the earlier M2
  audit, 6 P01–P03 cases re-simulated bit-identically with today's model, which bounds that risk
  for those cases only.

## Proposed next stage (needs your go-ahead)

**Phases 3 and 4: provenance chain and why results changed.** Read-only, with no execution:
1. For every reported result row in `claims.md` (M2–M6), trace script → model → parameters →
   raw output → metric, using the archive's own provenance fields and the code that writes it.
   Anything not traceable is marked UNKNOWN.
2. For every overwritten result file (2.3), extract each Git version and diff the stored numbers
   (MATLAB `load` only, no simulation). Then diff the producing code between the same commits to
   find the earliest change that explains each difference, or record ROOT CAUSE NOT ESTABLISHED.
3. Diff the XML inside each `.slx` version (and the 4 safety backups) to list block and parameter
   changes per commit.
4. Test2 incident (Phase 6): the four logs are recoverable, but the code behind the failing run
   was never committed. I will establish what can and cannot be reconstructed.

Reading `.mat` files needs MATLAB (`load` only, no `sim`); several are v7.3 and Python here
cannot read them without installing `h5py`, which the mega-prompt forbids.
