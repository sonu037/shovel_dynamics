# Audit of the known-weight test

**Accepted by Suhail on 23 December 2026, 16:47 UTC (section 6).** Tree audited: `5f70a41`. The draft (`f20779e`) changed nothing outside this folder; the
corrections of section 4 were made after the decision. No MATLAB run was made for this audit.

Experiment: `M2/experiments/10_known_weight_test/` (registry id KNOWN-WEIGHT). Calculations that go beyond a recomputation are marked *diagnostic*.
They were made after the run and were not planned. They explain a saved number or show how far it can be trusted, and may not be quoted.

## Verdict

1. **The numbers are right.** New code gives every number of the 400 random shovels again from the saved table, and the run, the lock and the files are in order.
2. **The answer "yes" is right for the model that was tested, but we gave that model a wrong name.** We called it "Rasuli's own form". His thesis does not say that the sheave is a point at its centre, and his drawing shows the point on the rim (finding 1).
3. **The answer depends on where that point sits.** With the point at the centre, the rule of the plan says yes. With the outer edge, which was also in the plan, the same rule says no, and it also says no for the place in the drawing (*diagnostic*, finding 2).
4. **Our explanation is only half right.** "The weight squares the mistake" holds on the calibration data. On a new motion it does not predict the weight error at all (finding 4).
5. **What stands:** a right weight does not prove that the digging forces are right. How often it misleads depends on the model, and no single percentage may be given without naming the sheave point.

| Part of the experiment | Numbers reproduced? | Status |
|---|---|---|
| Weight and force errors, one Simscape shovel and 400 random shovels | Yes | **Audited**, with the wording and limits of section 5 |
| Empty-dipper check as the remedy | Yes | **Audited** as a number; "useful" only together with finding 6 |
| Explanation by the square rule | Yes, on the calibration data only | **not quotable** as the explanation |

**A limit of this audit:** the same author (Claude) wrote the plan, the models, the prediction and this audit. It is not a second person's review.

---

## 1. Files and timeline

| Check | Result |
|---|---|
| Plan approved by Suhail (card, 23 Dec 2026, 08:50:20 UTC) | yes, before the lock |
| Lock `c041d3a` on GitHub 09:01:56 UTC, run from 09:07:24 UTC | in the right order |
| The 23 locked files | unchanged at `5f70a41` |
| The 16 signal files | MD5 equal to `run_log.txt` |
| Runs | one, no restart |
| Random numbers | from the minute of the approval, as planned |
| Seen before the plan was approved | a trial with 100 other random shovels. The check motion was also changed in the design (16° to 15°; known weight 8,257 to 8,264 kg, inside the limit both times) |

## 2. Recomputation

| Script (output next to it) | What it does | Result |
|---|---|---|
| `recompute_from_table_and_files.py` | files, lock, every count and correlation of the random shovels; imports nothing from the project | all equal to `results.md`; one end of one interval differs by 0.01, because it comes from random resampling |
| `check_numbers_with_separate_code.py` (in the experiment, made before this audit) | weights and forces of the 16 Simscape runs with separate code | equal to every printed digit |
| `diagnostics.py` | what the answer depends on, with the separate code | used in section 3 |
| `confirm_with_project_code.py` | finding 2 a second time, with the project's own code and the saved Simscape signals | same values |

    python -I M2/audit/known_weight_test_audit_2026-12-23/<script>        (diagnostics.py without -I; Python 3.13.18, numpy 2.5.5, scipy 1.18.1)

## 3. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used; **minor** = record keeping or wording.

### What was tested

| No. | Severity | Finding |
|---|---|---|
| 1 | **Critical** | **"Rasuli's own form" is not supported by the thesis.** The equations are his: undivided rows, one fit of the empty and the loaded run, two force scales (88 to 90), weighing by (96). The place of the sheave point is ours. The thesis gives only a distance from the saddle block to the sheave, 9.21 m, and a fixed boom angle of 45° (p. 70). In Figure 43 (p. 71) the corner of the triangle lies on the **rim** of the sheave, about one radius from the centre and about 60° above the horizontal (read from the picture, so not exact). The lower end of the rope is drawn at the centre of the dipper, while our model ends at the bail. Right name: **"standard model with the sheave as a point at its centre"**. The accepted audit of the rope and rack shovel has the same mistake in its finding 2, and so has the table of versions in its `SPEC.md`. |
| 2 | **Critical** | **The answer changes with the sheave point.** From the plan itself: at the outer edge the Simscape force error is 8.20 kN, just under the limit of 8.26 kN, so the rule gives "no". *Diagnostic*, all points in the table below: the rule gives "yes" for the centre, half way out and the top, and "no" from 60° down to the outer edge. So "yes" must always be written together with "sheave as a point at its centre". |
| 3 | Major | **"168 of 168" shows no link between a right weight and a wrong force.** In the main case all 400 forces are wrong, with or without a right weight. The honest sentence is: the weight check carried no information. For the outer edge the force is wrong in 57.8 % of the shovels with a right weight and in 70.4 % of the others, so there the weight check carries a little. |

*Diagnostic* for finding 2. Simscape shovel: saved signals. Random shovels: worked out backwards, geometry only. Sheave point given as distance from the centre (in radii) and angle above the horizontal.

| Sheave point | Simscape: known weight | Simscape: force error | Random shovels: weight right | Of these, force wrong | Rule of the plan |
|---|---|---|---|---|---|
| centre (**main case**) | 8,264 kg | 38.3 kN | 168 | 100 % | yes |
| 0.5 at 60° | 8,352 kg | 22.2 kN | 222 | 95 % | yes |
| 1 at 90° (top) | 8,350 kg | 27.4 kN | 158 | 99 % | yes |
| 1 at 75° | 8,385 kg | 17.8 kN | 204 | 68 % | sometimes |
| **1 at 60° (about as drawn in Figure 43)** | 8,406 kg | 10.1 kN | 254 | 23 % | **no** |
| 1 at 45° | 8,417 kg | 6.4 kN | 291 | 26 % | no |
| 1 at 30° | 8,421 kg | 7.7 kN | 308 | 53 % | no |
| 1 at 0° (outer edge, the "better sheave point") | 8,415 kg | 8.2 kN | 328 | 56 % | no |

### Why it happens

| No. | Severity | Finding |
|---|---|---|
| 4 | Major | **The square rule does not explain the reading on a new motion.** It is exact on the calibration data. On the check motion, which decides the answer, the rule would predict 26 kg (middle of the 400 shovels) and the real error is 178 kg; the rank correlation between the two is 0.02. *Diagnostic*, all missing pieces made 8 times smaller together: the calibration error falls 100 times (77 to 0.8 kg, a square), the error on the check motion only 16 times (156 to 10 kg), the force error 8 times (38.4 to 4.6 kN). With small mistakes the weight error on a new motion therefore shrinks almost like the force error. What does hold on both motions is the second reason in section 4 of `results.md`: more than 99.7 % of the information for weighing comes from the moment about the shaft, so mistakes along the handle hardly count. |
| 5 | Minor | **Where the 38.3 kN come from.** The error is 37.4 kN along the handle and 8.3 kN across it, and mostly a constant offset. *Diagnostic*, one missing piece at a time: sheave 46 kN, rack 9.9, offset of the bail 9.8, height of the centre of mass 11.7, none 0.3 kN. So the main case is above all a test of the sheave point. |

### The remedy

| No. | Severity | Finding |
|---|---|---|
| 6 | Major | **The empty-dipper check is weaker than the summary suggests.** (a) "Finds 392 of 400" means little when all 400 are wrong: an alarm that always rings finds 400. (b) At 100 kN most of the force error is already there with the empty dipper, so the check and the thing it predicts are nearly the same number. *Diagnostic*, loads that resist digging with peaks of 100, 300 and 600 kN: the correlation with the force error falls from 0.77 to 0.52 and 0.41. (c) What speaks for it: at the outer edge, where right and wrong forces both occur, it ranks a wrong shovel above a right one in 82 % of all pairs, the weight check in 58 % (50 % is a coin toss). Right wording: a cheap check that is better than the weight check, not a proof of right forces. |
| 7 | Major | **"For larger digging forces the error in percent is smaller" is only true at first.** *Diagnostic*, main case, middle of the 400 shovels: 24 % of the load at 100 kN peak, 15.5 % at 300 kN and still 15.5 % at 600 kN, because one part of the error grows with the load. |

### How firm the numbers are

| No. | Severity | Finding |
|---|---|---|
| 8 | Major | **The Simscape weight was right by a small margin.** 1.85 % against the limit of 2 %. *Diagnostic*: with 300 other random sets of motions the same shovel reads the weight right in 127. If the empty reading is subtracted first, as a scale does, it is right in 300 of 300, and in 384 of 400 random shovels (399 of 400 at the outer edge). So a tared weight hides more, not less. A next plan should use the tared weight. |
| 9 | Minor | **"46 % of the known weight" needs its partner.** The same error is 38 % of the applied force (100 kN RMS). Both should be given. |
| 10 | Minor | **"132 of 132 checks" is not 132 independent confirmations** (same remark as in the audit of the rope and rack shovel). Python and Simscape share the choice of physics. |
| 11 | Minor | **Other limits do not change the main case.** With weight limits of 1, 3 or 5 % the weight is right in 82, 263 or 345 shovels, and the force is wrong in all of them. Above 20, 30 and 50 % of the known weight (weight limit 2 %) it is 93.5, 71.4 and 20.2 %. At the outer edge the share falls from 57.8 % (limit 10 %) to 4.3 % (limit 20 %), so there it hangs on the force limit. |
| 12 | Minor | **The motions differ from the field method.** Rasuli weighed during single lifts and swings of a few seconds with a recursive fit; we weigh over 48 s. Nothing here may be compared with his field accuracy. |

### Novelty

| No. | Severity | Finding |
|---|---|---|
| 13 | Major | **Partly known, as `results.md` says.** The numbers quoted there from Werner et al. 2025 were read once more in a text extraction of arXiv 2510.11574 and agree (5.7 kg mean error as payload; 6,183 N read for 5,690 N as force). With finding 4, the sentence "the square explanation" can no longer be listed as something new. What still looks new: the statement for digging machines, that the answer depends on the sheave point, and the comparison of the two checks. |

## 4. Lines to correct (applied on 23 December 2026 after the decision, as dated notes; nothing deleted, locked files not edited)

| Where | Printed | Note | Finding |
|---|---|---|---|
| `results.md` answer, sections 2 and 3, both figures; `claims.md` row | "Rasuli's own form", "calibrated standard model" | "standard model with the sheave as a point at its centre; the thesis does not fix this point" | 1 |
| `results.md` answer; `claims.md` row | "yes" | "yes for the sheave point at the centre; no by the same rule for the outer edge" | 2 |
| `results.md` section 3 | "168 (98 to 100 %)" | add "all 400 are wrong, so the weight check carried no information" next to the number | 3 |
| `results.md` section 4 | "The weight squares the mistake" | "on the calibration data only" | 4 |
| `results.md` section 3, "useful" | 392 of 400 | add finding 6 | 6 |
| `results.md` section 2 | "for larger digging forces the error in percent is therefore smaller" | "only at first" | 7 |
| `results.md` section 6 | "the square explanation" as not found so far | take back | 13 |
| `test_plan.md` section 4 (locked) | "his equations 88 to 90, with the sheave as a point at its centre" | the note stands in `results.md` | 1 |
| Audit of the rope and rack shovel, finding 2; `RESULTS.md` there, question 3 | sheave at its centre "is what Rasuli's equations use" | dated note: not supported by the thesis | 1 |

## 5. What may be quoted

All in simulation, geometry mistakes only, no sensor noise, loads of 100 kN RMS, sheave, pinion and offsets of another machine (WK-20), shares only for the ranges of the plan.

- A standard model **with the sheave as a point at its centre**, calibrated with an empty dipper and 8,420 kg, reads the known weight as 8,264 kg (−1.9 %) on a motion it has not seen. Its force error is 38.3 kN RMS, which is 46 % of the known weight and 38 % of the applied force.
- Among 400 random shovels this model reads the weight right in 168. The force is wrong by more than 10 % of the known weight in all 400. The weight check therefore says nothing about the force.
- **With the sheave as a point at its outer edge** the weight is right in 329 of 400, and in 190 of these (58 %, 95 % interval 52 to 63 %) the force is wrong.
- Force left over with the empty dipper against the force error: rank correlation 0.76 (0.71 to 0.81) for the centre and 0.67 (0.61 to 0.73, worked out in this audit from the saved table) for the outer edge, where it finds 99 of 240 wrong forces with 13 false alarms among 160 right ones.

Not quotable: every *diagnostic*, every number with drives (placeholder sizes), the square rule as the explanation, the name "Rasuli's own form", and any statement about Rasuli's field calibration or a real machine.

## 6. Decision

Suhail chose "Accept with the corrections" on the card "Accept the audit of the known-weight test?", 23 December 2026, 16:47:58 UTC. The option read: "I add
the corrections as dated notes and mark the test Audited. Nothing goes public until you say so separately."

Applied: the notes in `results.md` and `claims.md`; the corrected sentence in the audit and the `RESULTS.md` of the rope and rack shovel; status **Audited** in
`registry/EXPERIMENTS.csv`; an entry in `research_log.md`. The wrong name stays inside the locked files, in the outputs and in the footer of figure 1; the note at
the top of `results.md` covers them. A figure for a paper has to be drawn again with the right name.

## 7. Follow-up (nothing starts without a plan approved by Suhail)

1. **Find out where the point really is.** A drawing of the P&H 2100BL boom, or a word from the author of the thesis, would show whether 9.21 m reaches the centre or the rim of the sheave.
2. **If this becomes part of a paper:** one new planned run with the sheave point as a variable, the tared weight, digging-like loads and a second type of machine. The *diagnostics* here show what to expect, so its predictions can be written down first.
