# M1 findings: status on 20 Dec 2026, updated 21 Dec with the R0 result (agreed 22 Dec 2026; decision at the end)

**What this is.** Master plan Phase 1, last step: a status for each finding of the 19 Nov M1 audit, judged
against what was done since (the M1 closure of 2 Dec and the R0 rerun on MATLAB R2026b: attempt 1 on 20 Dec,
attempt 2 and the comparison on 21 Dec, `reproduction/R0_2026b_M1M2/RESULTS.md`, commit `d96cd2a`).
Nothing here changes a file, a number or a claim. Each proposed status takes effect only when Suhail agrees;
then the register line gets the date and the status.

**Sources.** Register: `audit/AUDIT_REGISTER_M1_M6.md` on branch `audit/m1-m6-register` (commit `6e66b6d`,
19 Nov 2026), findings M1-01 to M1-11. Since then: `M1/M1_CLOSURE.md` (closed 2 Dec), frozen closure spec
`M1/experiments/2026-12-02_m1_closure/SPEC.md` and its log (commit `7e26eba`, all cases PASS on R2025b U5),
`M1/model/CHANGELOG.md` entry "2026-12-02 — M1 audit decisions", `M1/scripts/shovel_params.m`,
`study_notebook/PROJECT_MASTER_SYNTHESIS_AND_CURRENT_STATE.md`, and the R0 batch
`reproduction/R0_2026b_M1M2/` (SPEC sections 12 and 15; attempt 1 console of M1-CLOSE; attempt 2 outputs
`out/M1-CLOSE/` at `4733979`; RESULTS.md and `comparison/` at `d96cd2a`).

**Status words.** Open (nothing done yet), Partly closed (some of the action done; the rest named),
Closed (the action is done and the evidence is named), Accepted limitation (cannot be fixed inside M1; stated
where readers will see it, and the phase that addresses it is named).

## Summary

| ID | Severity | Proposed status | In one line |
|---|---|---|---|
| M1-01 | Critical | Open | Saddle-torque actuation vs rope/rack on the machine: not yet stated in `M1_CLOSURE.md`; fixed only by Phase 3 G1 |
| M1-02 | Critical | Accepted limitation | Machine A values only: stated in `M1_CLOSURE.md`; Phase 3 G4 and real data address it |
| M1-03 | Critical | Accepted limitation | Plant and estimator share structure: stated ("verification, not validation"); Phase 3 G1 addresses it |
| M1-04 | Major | Partly closed | eps now in `shovel_params.m`, M1C regressor matches the plant; eps across milestones still differ |
| M1-05 | Major | Closed (with M1-13) | Closure run archived from a clean commit with CHANGELOG entry; R0 reproduced all of it except one round-off-sized criterion |
| M1-06 | Major | Open | Single common-frequency excitation unchanged |
| M1-07 | Major | Accepted limitation | Gradient bias archived as closure case B; cause of the 10 s and 20 s spikes open |
| M1-08 | Minor | Open | Identification still uses the revolute equation only |
| M1-09 | Minor | Accepted limitation | No noise: stated in `M1_CLOSURE.md` |
| M1-10 | Minor | Closed | Model files and records decided and written in the CHANGELOG (2 Dec) |
| M1-11 | Minor | Open | Synthesis table still lists unsourced Machine B values and "Blind Identified M1" |
| M1-12 | Observation | Closed (R0, 21 Dec) | M1 time grid chosen by the solver: same 374 points on R2026b (difference 0 s) |
| M1-13 | Minor | New, Open (R0 attempts 1 and 2) | Closure case A tests the crowd RMSE to ±5e-15 N, below cross-platform round-off; R0 batch "Not reproduced" because of it |
| M1-14 | Minor | New (R0 attempt 1) | Closure script's own model MD5 uses Windows `certutil`: "unavailable" on Linux |

## Each finding

**M1-01 (Critical) — Open.** The model drives the saddle with a joint torque; on the shovel the hoist rope and
the crowd rack drive the handle and the field gives motor currents. Nothing since 19 Nov changes this.
`M1_CLOSURE.md` ("What M1 does NOT show") lists verification-only, planar/2-DOF and Machine A, but not the
actuation; the R0 spec (section 12) names it. Proposed: add one line to `M1_CLOSURE.md`'s limits (a document
edit for Suhail to approve), and keep it open until Phase 3 G1 (rope/rack-driven independent plant) and the
actuation map (M5) exist.

**M1-02 (Critical) — Accepted limitation.** All values are Machine A (Rasuli 2014 Table II). `M1_CLOSURE.md`
states "Machine A (Rasuli 2014) parameters, not the WK-20". The register's action ("state in every report")
is done for M1. Addressed by Phase 3 G4 (Machine B range) and, for any field claim, by WK-20 values from OEM
documents or NCL data (rule V28).

**M1-03 (Critical) — Accepted limitation for M1.** `M1_CLOSURE.md` states "Verification, not validation:
noise-free simulation with the same structure as the identified equations". Every later milestone that uses
this plant inherits it; Phase 3 G1 is the experiment that removes it.

**M1-04 (Major) — Partly closed.** Done: `shovel_params.m` now holds `P.eps3 = 0.0003` and `P.eps4 = 0.002`
(lines 64 and 65), with a note that the M1C blocks hold their own copies; gate G2 of the closure checks block
values against `shovel_params` (PASS on 2 Dec, and on R2026b on 20 Dec, attempt 1). The M1C regressor uses
the plant's tanh column (closure case C: all five parameters within 6.4e-09 relative), and case D measures what
a sign/tanh mismatch does (fv3 +3.63 %, fc3 −2.53 %). Still open: the register lists other widths in later
milestones (P08B plant 1e-3, M3 observer 3e-4); one friction law across plant, identifier and observer is a
Phase 2 (M3) audit item.

**M1-05 (Major) — Closed.** The closure run (frozen spec, clean commit `7e26eba`, R2025b U5, 2 Dec) archives
cases A to D; the CHANGELOG entry of 2 Dec records the M1C model and its MD5; `verify_m1c_clean.m` no longer
changes to a hard-coded laptop path (its header, 2 Dec). Its loose tolerance (RMSE < 300 N) no longer matters
for claims, because case C is the archived M1C validation. The R0 rerun adds M1-13.

**M1-06 (Major) — Open.** Both joints still move with one sine at π/10 rad/s. A designed excitation (multi-sine
or optimised within WK-20 limits) belongs to the identification design before any field calibration plan.

**M1-07 (Major) — Accepted limitation.** The bias is now archived as closure case B (Izz 125,803.6 kg m²,
−56.30 %; fv3 +70.4 %), so claims.md row 49 rests on a frozen run. Identification on the machine has to be
acceleration-free. Still open (registry `M1-SPIKES`): the cause of the case B residual spikes near 10 s and 20 s.
The R0 spec (section 12) rules out the solver grid as the cause by an estimate ((ω dt)²/6 ≈ 1e-4).

**M1-08 (Minor) — Open.** `validate_and_identify.m` still stacks only the revolute equation. To do when
identification is redone (P06 showed both channels condition mass and offset better).

**M1-09 (Minor) — Accepted limitation.** Stated in `M1_CLOSURE.md` (noise-free).

**M1-10 (Minor) — Closed.** CHANGELOG 2 Dec: the authoritative name `ShovelSimulatorr2025b.slx` is kept (rename
dropped, decision 2A); `ShovelSimulator.slx` is the pre-wiring v4 file; `FourDOFShovelSimulator.slx` is the
intern's file (creator and date recorded), unused by M1; the stray `scripts/ShovelSimulator_1_.slx` is listed
as kept under the no-delete policy (CHANGELOG v5). The two Stage-1 records have defined roles (decision 1A:
original record and reproduction reference). The untracked root copy named in the register was on the lab PC;
it is not in this clone, so it is not checked here.

**M1-11 (Minor) — Open.** `PROJECT_MASTER_SYNTHESIS_AND_CURRENT_STATE.md` lines 123 to 125 still list
Md ≈ 78,000 kg and Izz ≈ 640,000 kg m² for Machine B (no source; `shovel_params_wk20.m` has Md 56,500 kg) and
label c = −1.32 m "Blind Identified M1" (it is a construction value: `P.c = P.x_ref − P.L_COG`). The Figure 1b
caption was not rechecked for this note. Proposed: mark those rows superseded with a dated note.

**M1-12 (Observation, new in the R0 spec section 12).** The M1 model runs with `VariableStepAuto`, RelTol 1e-3
and no output times, so its 374 sample times are chosen by the solver; N = 365 and cases B and D depend on that
grid. On R2026b case A gave N = 365 and case C reported "grid same as A: 1". The R0 comparison of 21 Dec
(gate C3, bound 1e-9 s) found all 374 grid points identical to the archive (maximum difference 0 s; RESULTS.md
section 1). Proposed: Closed for MATLAB R2026b; the grid still depends on the solver, so any future change of
release or solver settings must check it again (the R0 comparison does this as gate C3).

**M1-13 (Minor, new, from R0 attempts 1 and 2).** Closure case A requires the crowd forward RMSE within ±5e-15 N
of 8.1639e-11 N (`run_M1_closure.m` lines 61 to 62 at `7e26eba`). On MATLAB R2026b (Linux) it is 8.2262e-11 N in
both attempts, a difference of 6.2e-13 N, 125 times the tolerance, so the script reports "A FAIL"; every other part
of case A (N, the five estimates, the revolute RMSE) passed, and cases B, C and D passed. The R0 comparison
(21 Dec) therefore fails gate C4 for M1-CLOSE only, and the batch answer is "Not reproduced" (RESULTS.md
section 1); the other five experiments reproduced. Both values are round-off: the
crowd force scale is m g = 5.3e5 N. The value 8.2262e-11 N is also the one in the 2026-07-07 Stage-1 archive
(research log, 2 Dec). This is reported as a failure of the R0 batch (gate C4), not explained away; any change
to the criterion is a new R1 experiment with its own spec.

**M1-14 (Minor, new, from R0 attempt 1).** `run_M1_closure.m` computes its G1 model MD5s with Windows
`certutil`; on MATLAB Online (Linux) it prints "unavailable". In the R0 batch the driver's own gate R0-G1
checks both MD5s (PASS), and the comparison treats the two MD5 strings as volatile, so the R0 result is not
affected. A future M1 script should compute the MD5 in MATLAB (as the R0 driver does with Java).

## What Suhail is asked to decide

1. Agree the proposed statuses (or change them).
2. Approve the two document edits named above: one limits line in `M1_CLOSURE.md` (M1-01), and a dated
   "superseded" note on the synthesis table rows (M1-11).
3. Note M1-13 and M1-14 as new register lines, and M1-12 as closed for R2026b.
4. M1-13: leave case A as it is (the closure stands with this R0 failure on record), or have a short R1 spec
   written that restates the case A criterion with a round-off allowance and reruns the closure once under it.
   Nothing changes until you choose.

## Decision, 22 Dec 2026

Suhail agreed on 22 Dec 2026 ("yes", 06:30:28 UTC, project chat, in reply to the question whether to mark P05 Audited with its three limits on paper wording and whether he agrees with the proposed M1 finding statuses), and chose "Leave it as a round-off miss" for M1-13 on a decision card (06:31:05 UTC). So:

1. The proposed statuses of the summary table take effect as written, dated 22 Dec 2026.
2. The two document edits are made: a limits line on the actuation in `M1/M1_CLOSURE.md` (M1-01), and a dated
   note under the parameter table of `study_notebook/PROJECT_MASTER_SYNTHESIS_AND_CURRENT_STATE.md` marking the
   Machine B values M_d ≈ 78,000 kg and I_zz ≈ 640,000 kg m² as unsourced and superseded and correcting the label
   of c (M1-11). The `.html`, `.pdf` and `.docx` copies of the synthesis are not regenerated; the `.md` is the
   source. M1-11 is therefore **Closed** for the rows it names.
3. M1-12 is Closed for MATLAB R2026b. M1-13 and M1-14 are new lines.
4. M1-13: **Accepted limitation**, by decision. Closure case A stays as it is; no R1 spec and no rerun. The R0
   batch result for M1-CLOSE stays "Not reproduced" on record (gate C4, a round-off-sized miss of the ±5e-15 N
   crowd-RMSE criterion); `M1/M1_CLOSURE.md` gets a dated note saying so. Any later rerun of case A on another
   platform or release is expected to miss the same criterion for the same reason.
5. M1-14: **Open** (not proposed above; set here): a future M1 script should compute the model MD5 in MATLAB.
   It does not affect any result.

The 19 Nov register (`audit/AUDIT_REGISTER_M1_M6.md`) is on branch `audit/m1-m6-register`, which this branch
does not change; this file is the dated status record for M1-01 to M1-14 until that register is merged.

| ID | Status from 22 Dec 2026 |
|---|---|
| M1-01 | Open (limits line added to `M1_CLOSURE.md`; fixed only by Phase 3 G1 and the actuation map) |
| M1-02 | Accepted limitation |
| M1-03 | Accepted limitation |
| M1-04 | Partly closed |
| M1-05 | Closed (with M1-13) |
| M1-06 | Open |
| M1-07 | Accepted limitation |
| M1-08 | Open |
| M1-09 | Accepted limitation |
| M1-10 | Closed |
| M1-11 | Closed (dated note in the synthesis `.md`) |
| M1-12 | Closed for R2026b |
| M1-13 | Accepted limitation (case A left as a round-off miss) |
| M1-14 | Open |

## Dated correction, 22 Dec 2026 (same day, after the laptop review of the decision commit 4a6bf27)

Two lines of the decision section above say more than Suhail agreed to. Nothing above is removed; this note
corrects them.

1. **M1-11 is Open (note added), not Closed.** The summary table that Suhail agreed to lists M1-11 as Open, and
   proposal item 2 adds the dated note to the synthesis table. The note is now there, but the decision section
   (item 2 and the table) then called M1-11 Closed, which nobody proposed or agreed. The status of M1-11 from
   22 Dec 2026 is therefore **Open (dated note added to the synthesis `.md`; the `.html`, `.pdf` and `.docx` copies
   still show the old values)**. Closing it is Suhail's decision.
2. **M1-14 Open was set by Claude, not agreed by Suhail.** The summary table lists M1-14 as "New" with no
   proposed status. "Open" in the decision section is the default for a new finding, set when the decision was
   applied; Suhail may change it.

The other twelve lines of the decision table (M1-01 to M1-10, M1-12, M1-13) match the agreed summary table, M1-13
by his card choice. Found by the laptop review of 4a6bf27 before the push of 22 Dec (branch at 9eed58a).
