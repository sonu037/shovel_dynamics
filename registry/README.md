# Registry: the single index of the project

Decision D1 of the master plan (approved 19 Dec 2026): the project is organised by an index, not by moving files.
Experiment folders stay where their frozen specs and logs say they are; this folder says what each file is,
which experiment it belongs to, whether it may be quoted, and which number in it a paper may use.

Master plan: Claude Doc "Master plan: re-audit and rerun of every milestone for Q1 papers" (19 Dec 2026).

## Files

| File | One row per | Kept by | Holds |
|---|---|---|---|
| `EXPERIMENTS.csv` | experiment or revision (plus record, input and planned rows) | hand | ID, milestone, title, status, evidence class, path prefixes, spec, spec/run/results commits, run stamp, platform, tool and operator, log, audit record, claims rows, superseded_by, planned run, where, paper |
| `RUNS.csv` | run attempt, including smokes, failed attempts and dirty reruns | hand | run ID, experiment, kind, date, commit, clean, platform, operator, log, outcome |
| `RESULTS.json` | number or flag a paper, deck or report may quote | hand | value, unit, archived file and field, tolerance, claims row, experiment |
| `ARTEFACTS.csv` | committed file | `tools/build_registry.py` | path, experiment, role, size, git blob, .mat format, commit and date that first added it |
| `FIGURES.csv` | committed figure | `tools/build_registry.py` | path, experiment, plot script, provenance, paper use |
| `BRANCHES.md` | branch or outside copy | hand | tip, what it holds, what to do with it |
| `PAPERS.md` | paper | hand | question, journals, claims and the experiments behind them |

The plan put run attempts in `EXPERIMENTS.csv`. They are in `RUNS.csv` instead, so that `EXPERIMENTS.csv` can map every
file to exactly one experiment; together the two files hold every column the plan lists.

## Status (column `status` in EXPERIMENTS.csv)

Draft spec, Frozen, Smoke passed, Run, Recorded, Audited, Superseded, Withdrawn, Model draft (from the plan), plus:
Planned (not started), Not committed (exists only on an autosave branch or outside git), Record (an audit, design or report document, not a run),
Input (models, parameter files and functions that runs use).

Only **Audited** rows may be quoted in a paper. **Recorded** means the result is committed but has not been re-audited in this round.
**Superseded** rows must not be quoted; `superseded_by` names the row that replaces them. Claims rows are annotated, never deleted.

## Evidence class

VER-MM (same equations make and estimate the data; code check only), VER-IND (independent integration, same model class),
VAL-SIM (independent plant of higher fidelity, gap G1), VAL-FIELD (real machine data). See `PAPERS.md`.

## Field paths in RESULTS.json

MATLAB names joined by `.`; struct and cell elements as `(k)`; numeric elements as `[k]`; `k` is 1-based, MATLAB order.
Example: `RES.cases(46).theta[2]` is the second element of `theta` in the 46th element of `RES.cases`.
`tools/find_value.py FILE.mat` lists every field; `tools/find_value.py FILE.mat 21.90 0.005` finds where a number is stored.

## Checking

    python3 -I registry/tools/check_registry.py          # needs numpy, scipy, h5py
    python3 -I registry/tools/check_registry.py --quick  # without the .mat reads

It fails (exit code 1) on: an unknown status, a path, spec or log that is not committed, a commit that does not exist,
a claims key with no claims.md row, an ARTEFACTS.csv that no longer matches HEAD, or any RESULTS.json number or flag
that differs from its archived file. A failing number check is a finding to report, never a value to edit.

## When to update

In the **record** step of every experiment (after its results commit), in one commit:
1. add or update its row in `EXPERIMENTS.csv` and its attempts in `RUNS.csv`;
2. add its quotable numbers to `RESULTS.json`, each found in the archived file with `find_value.py`;
3. run `tools/build_registry.py` (clean tree), then `tools/check_registry.py`; commit only on PASS.

Nothing in this folder runs an experiment, opens MATLAB or changes a file outside `registry/`.
