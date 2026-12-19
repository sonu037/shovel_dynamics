# Provenance of `forensic/`

- **What:** the forensic audit of M2-M6 of 19 November 2026 (phases 0-8): reports, inventories, Git-history tables,
  claim-number tables, result-version diffs, code-literal scan, the phase 8 reproducibility harness and its run catalogue,
  and the Python/MATLAB tools that produced them. 311 files. Each report states its own date and author.
- **Where it was written:** on the lab PC, in the working copy of branch `claude/m2-audit-findings-305062`
  (tip 0cdf5c6), and never committed there.
- **How it reached git:** the lab PC's autosave job stored it on branch `autosave-wt/m2-audit-findings-305062`,
  commit d07ff82 (2026-12-02 16:08 +0530, "311 paths not yet committed"), on top of 0cdf5c6.
  Committed here on 19 December 2026 under master-plan decision D6 by `git checkout d07ff82 -- forensic`:
  every file has the same path and git blob as in d07ff82 (`git diff d07ff82 HEAD -- forensic` shows only this file added).
- **Not here:** the phase 8 run folders and logs named in `FORENSIC_PHASE_8_TIER1_RESULTS.md`
  (under `C:\Users\IIT KGP\shovel-dynamics-repro\` on the lab PC). They were outside git and are not in this clone.

## How to read it

A dated record of 19 November, not current findings. The M2 findings of the same audit round are on branch
`claude/m2-audit-findings-305062` (`audit/M2/M2_AUDIT_FINDINGS.md`); some of those were corrected by the dated audits of
3 December (for example F4, see the MS02P08-TD row of `claims.md`). Before quoting anything here, check it against the
later dated audits in `M1/`, `M2/audit/` and `registry/EXPERIMENTS.csv`; where they disagree, the later audit governs.
Registry row: `AUD-FORENSIC-1119`.
