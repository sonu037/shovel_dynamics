# field_data

Real-machine data. Nothing here is a simulation result.

| Folder | What | How it reached git |
|---|---|---|
| `2026-10-08_DSO-Capture/` | Single-channel oscilloscope captures from the field visit of 8-9 October 2026 (crowd, swing, propel, hoist), 103 files including its own `README.md` (source, SHA-256 of every file, issues found) | See below |

## How `2026-10-08_DSO-Capture/` reached git

- Downloaded from the lab's shared Google Drive on 3 December 2026 (see the folder's own `README.md`) into the lab-PC
  working copy of branch `claude/dynamic-modelling-milestones-772013`, but never committed there.
- The lab PC's autosave job stored it on branch `autosave-wt/dynamic-modelling-milestones-772013`,
  commit 0976287 (2026-12-03 20:00 +0530, "103 paths not yet committed"), on top of fe25cbd.
- Committed here on 19 December 2026 under master-plan decision D6 by `git checkout 0976287 -- field_data/2026-10-08_DSO-Capture`:
  every file has the same path and the same git blob as in 0976287 (`git diff 0976287 HEAD -- field_data/2026-10-08_DSO-Capture` is empty).
- The lab PC is gone; this autosave commit was the only copy in git.

## Status

Record only (registry row `FIELD-DSO-20261008`, evidence class VAL-FIELD, gap G5). What was probed is not stated
anywhere in the folder; the channels must be identified with the people who took the captures before any number from
them is used. No analysis has been run on them in this round.
