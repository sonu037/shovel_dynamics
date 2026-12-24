# Audit of the wear test (can the shovel tell its own wear from the load?)

**Accepted by Suhail on 24 December 2026, 12:50 UTC (section 6).** Tree audited: `685b605`.
No MATLAB run was made, and the locked random shovels were not drawn again.

Experiment: `M2/experiments/11_load_or_machine_condition/` (registry id LOAD-OR-CONDITION). Calculations that go beyond a recomputation are marked *diagnostic*.
They were made after the run and were not planned. They show how far a saved number can be trusted, and may not be quoted.

## Verdict

1. **The saved numbers are right.** New code gives every counted number again from the saved files. Lock, files and runs are in order.
2. **Answer 1 stands, but it is worded too strongly.** While the dipper is in the material, the two drive forces cannot tell wear from load. But the copied signals
   need about 18 kN of load on a dipper that hangs free. So the free part of a normal work cycle can give the wear away (finding 5).
3. **Answer 2 ("does not count") stands. The sentence next to it does not:** "All five changes were found in time". The cost of a worn hoist drive was calculated
   with the force of the healthy drive and came out too low. Calculated exactly it is at the limit of 10 %, not below it (finding 1).
4. **Answer 3 is not usable.** The formula counts a real daily change of the shovel as a mistake of the correction. "9 to 10 kN stays after every correction" and "for small
   changes it makes the load worse" are wrong as general statements (finding 2).
5. **A new weak point:** the daily check needs a house that stands at the same angle every day. Half a degree is enough for many false alarms (*diagnostic*, finding 4).

| Part of the experiment | Numbers reproduced? | Status |
|---|---|---|
| Question 1, wear or load while digging | Yes | **Audited with limits**, with the wording and limits of section 5 |
| Question 2, finding wear with an empty dipper | Yes | **Audited**: no answer, because of the false alarms. How often a change is named rightly may be quoted together with them |
| Cost of a hoist or crowd loss in the random shovels | Yes, but the formula is too low by about 6 to 8 % at the sizes found | **not quotable** |
| Question 3, does the correction help | Yes, but the formula answers another question | **not quotable** |

**A limit of this audit:** the same author (Claude) wrote the plan, the models, the test and this audit. It is not a second person's review.

---

## 1. Files and timeline

All times are UTC, 24 December 2026.

| Check | Result |
|---|---|
| Plan approved by Suhail (card, 05:02:01) | yes, before the lock |
| Lock `c00d1bb` (05:12:38), read back from GitHub at 05:38 | before the first calculation |
| The 29 locked files | unchanged, by checksum and by git |
| The 14 run files and nine tables of random shovels | checksums equal to `results/raw_files_md5.txt` |
| Random numbers | from the minute of the approval, as planned; 3,600 different shovels |
| Runs | random shovels once. Simscape twice: the files of the first run were lost by a mistake of Claude, nothing was judged, one repeat approved (07:04:40) |
| Seen before the approval | all predictions and a trial with other random shovels, as `results.md` says |

## 2. Recomputation

| Script (output next to it) | What it does | Result |
|---|---|---|
| `recompute_from_saved_files.py` | imports nothing from the project; lock, files, the twin, and every count and cost of the nine cases | all equal |
| `diagnostics.py` | what the answers depend on, with new random shovels; runs with the design code and with the separate check code of the test | both give the same picture; used in section 3 |
| `confirm_on_simscape_runs.py` | findings 1 and 2 on the saved Simscape runs | finding 1 confirmed |

    python M2/audit/load_or_machine_condition_audit_2026-12-24/<script> FOLDER_WITH_THE_RAW_FILES        (Python 3.13.18, numpy 2.5.3, scipy 1.18.1)

## 3. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used; **minor** = record keeping or wording.

### What decides the answers

| No. | Severity | Finding |
|---|---|---|
| 1 | **Critical** | **A worn hoist drive is not shown to be found in time.** A drive that loses more also has to pull harder. The random shovels leave this out: the cost of a loss is worked out with the forces of the healthy drive. In Simscape the true cost is 6.4 % higher for the hoist loss and 7.8 % higher for the crowd loss (47.9 instead of 45.0 kN, 21.3 instead of 19.7 kN); theory gives 6.9 % for the hoist. Frictions and rock are not affected. The printed cost of +5 points is 9.5 %. With the right force it is about 10.0 % (9.8 to 10.2) for the saved shovels, estimated, and 10.2 % (10.1 to 10.3) for 2,000 new ones (*diagnostic*). The limit is 10 %. So for the hoist drive the saved shovels lie on the limit, and the new ones just above it. The four other changes stay far below the limit. Even without the false alarms, a clear "yes" to question 2 would not be supported. |
| 2 | **Critical** | **The error after a correction is counted wrongly.** On the second day the friction of a healthy shovel is really a little different, and the check reads this rightly. The formula (`x - dx`) books it as an error of the correction, and leaves it out of the error before the correction. *Diagnostic*, table below, 2,000 new shovels: compared with the first day, the correction lowers the error at every size, also for a hoist loss of +1 point (9.0 to 5.4 kN; the test says 7.5 to 9.7). Compared with the true load, the errors of our shovel model come on top. Then about 16 kN stays, and small changes gain nothing. So the sizes in answer 3 depend on what is compared, and none of them may be quoted. Only for the saddle friction the "no" holds in every comparison. |
| 3 | Major | **The alarm limit is too low.** *Diagnostic*, 20,000 new healthy shovels: the limit of 7.65 gives 6.5 % false alarms (6.2 to 6.9) instead of 5 %. A limit of about 8.4 would be needed. With a true rate of 6.5 % the main case breaks its own rule in 30 of 100 tests. So the result is a limit set on too few shovels plus a common piece of bad luck, not a sign that the method fails. The eight other cases have 4.3 to 6.3 %. |

*Diagnostic* for finding 2. Middle load error while digging, before and after the correction, in kN. **Bold**: the correction halves the error, as the plan asks.

| Change | Formula of the test | Against the first day | Against the true load |
|---|---|---|---|
| None | 0 to 9.6 | 7.3 to 5.5 | 14.5 to 16.0 |
| Hoist loss, +1 point | 7.5 to 9.6 | 9.0 to 5.4 | 15.8 to 16.1 |
| Hoist loss, +3 points | **22.4 to 9.5** | **22.9 to 5.7** | 26.8 to 16.0 |
| Hoist loss, +5 points | **37.3 to 9.5** | **39.0 to 6.0** | **42.4 to 16.4** |
| Crowd loss, +8 points | **20.6 to 9.4** | **23.5 to 5.7** | 27.1 to 15.9 |
| Saddle friction, +80 kN m | 6.9 to 9.3 | 9.3 to 5.7 | 16.3 to 15.9 |
| Slide friction, +10 kN | 10.0 to 9.4 | **12.5 to 5.5** | 17.6 to 15.8 |
| Stuck rock, 2.5 t | **21.1 to 9.8** | **21.6 to 5.7** | 25.2 to 16.3 |

### How far the results carry

| No. | Severity | Finding |
|---|---|---|
| 4 | Major | **The house must stand at the same angle on every day.** The test keeps the house level, and the seven terms cannot describe a tilt. *Diagnostic*, 1,000 new shovels for each angle, handle angle measured against the house: 0.25° gives 12 % false alarms, 0.5° gives 36 % and 1° gives 91 %. They are mostly named "dead weight" or "force reading". A worn hoist drive (+5 points) is still named rightly in 89 % of the shovels at 0.5°, but only in 56 % at 1°. A shovel moves often and seldom stands exactly level. So the tilt has to be measured and put into the model. |
| 5 | Major | **"Digging alone never shows wear" goes too far.** The twin of run 14 copies the worn shovel only because it carries 17.9 kN (RMS, at most 27) while the dipper of run 9 hangs free. A real free dipper carries nothing. Nothing else gives the twin away: its load always resists the motion, and it has no sudden jump that a real load could not have (*diagnostic*). So the "no" holds for the time in which the dipper touches material. Whether the empty return of a normal cycle is enough to find wear was not tested. |
| 6 | Major | **The cost is a middle value.** Half of the shovels pay more. By the formula of the test, +5 points of hoist loss cost more than 10 % in 39 % of the 400 shovels, and one shovel in ten pays more than 12.3 %. "Found in time" is therefore true for the middle shovel only, not for a given one. The cost is also a share of the largest digging force. The average (RMS) load is about 0.8 of it, so as a share of the average load every cost is about a quarter larger. |
| 7 | Minor | **"Not found at all" with 20 % daily friction change.** At +10 points the hoist loss is named rightly in 91 % of the shovels (88 to 93), at +8 points in 68 %. The rule asks for a lower end of 90 %. Right wording: "not found reliably up to +10 points". |
| 8 | Minor | **The twin is a check of the code, not a proof from nature.** Its load was calculated with the design model, so agreement in Simscape had to come if both programs use the same physics. The "no" itself follows from counting: two signals, two unknown parts of the load. |

### Novelty (three searches on 24 December 2026, abstracts only)

| No. | Severity | Finding |
|---|---|---|
| 9 | Major | **The basic "no" is known theory.** To tell p faults apart next to q unknown inputs, a filter needs at least p + q measurements ([Keller 1999](https://consensus.app/papers/details/w:25e77a07-030e-4dd1-8252-aaffd852dc04/), Automatica; the same idea stands behind [Chen et al. 1996](https://consensus.app/papers/details/w:60683165-8562-4521-a73a-365e9fbfacdf/)). A shovel has two drive forces and two unknown load parts, so nothing is left for wear. Our test applies this to a rope shovel; it does not discover it. |
| 10 | Major | **Reading friction from a free motion has been done on a real mining shovel.** [Austin et al. 2007](https://consensus.app/papers/details/w:293942b6-c182-4a4a-b5f0-d3026a9e6469/) (Journal of Field Robotics) estimate the transmission friction of an electric mining shovel while the bucket moves through free space, and compare it with experiments. The plan and `results.md` do not name this paper. It must be read in full before any claim. It may also hold the number that we miss most: how much the friction of one real shovel changes. |

What still looks open, as a lead and not as a claim: how many kN of digging force a given wear is mistaken for on a rope shovel, and how small a change can be named between two days.

## 4. Lines corrected (added as dated notes after the decision, nothing deleted, locked files not edited)

| Where | Printed | Note | Finding |
|---|---|---|---|
| `results.md`, answer 2 and section 4 | "All five changes were found in time" | "four of five; the hoist loss is at the limit of 10 %, because its cost was calculated with the force of the healthy drive" | 1 |
| `results.md` section 4, tables | cost of the hoist and crowd loss | "too low by about 6 to 8 % at the sizes found" | 1 |
| `results.md`, answer 3 and "Does the correction help?" | "Yes ... from +3 points ..."; "About 9 to 10 kN of error stays after every correction"; "it makes the load worse" | "withdrawn; the formula counts a real daily change as an error of the correction" | 2 |
| `results.md` section 5 | "So 1,000 shovels were too few to set the limit safely, or this draw was unlucky" | "both" | 3 |
| `results.md` section 6 | "Digging alone never shows wear" | "while the dipper is in the material" | 5 |
| `results.md` sections 1, 6 and 8 | "not found at all" | "not found reliably up to +10 points" | 7 |
| `results.md` section 8 | limits | add findings 4 and 6, and the two papers of findings 9 and 10 | 4, 6, 9, 10 |
| `claims.md` row; `research_log.md` | "all five changes were found in time"; "Correcting the load helps for ..." | the notes above | 1, 2 |
| `test_plan.md` sections 2, 6 and 11 (locked) | costs, "about 10 kN of error stays", "I found nobody ..." | the notes stand in `results.md` | 1, 2, 10 |

## 5. What may be quoted

All in simulation, for a rope and rack shovel with assumed drive losses, a house that stands still, and one change at a time.

- A shovel whose hoist drive loses 13 % instead of 7 % and a healthy shovel with another load give the same drive forces within 0.93 kN (hoist) and 0.63 kN (crowd). Their true loads are 34.5 kN
  apart over the whole run and 48.3 kN while digging. This holds if nothing is assumed about the load; the second shovel carries about 18 kN while the first one hangs free.
- With an exact model and no noise, wear that nobody notices is read as digging force. At a largest force of 400 kN: 48.3 kN RMS for +6 points of hoist loss, 21.6 for +8 points of crowd loss,
  3.5 for +40 kN m in the saddle, 10.0 for +10 kN at the slide and 17.1 for 2 t of stuck rock.
- Daily check of five minutes with an empty dipper, 400 random shovels, 10 % daily friction change: 8.0 % false alarms (5.7 to 11.1), more than the plan allows. The changes were named rightly in 94 % (hoist loss +5 points),
  96 % (crowd loss +8 points), 94 % (saddle +40 kN m), 98 % (slide +5 kN) and 97 % (stuck rock 2 t). With 20 % daily friction change the hoist loss was not found reliably up to +10 points.
- The cost of the two frictions and of stuck rock at these sizes: 0.9, 1.3 and 4.2 % of the largest digging force (middle values).

Not quotable: every *diagnostic*, the cost of hoist and crowd losses from the random shovels, everything about the correction in the random shovels, "found in time", and any statement about a real machine.

## 6. Decision

Suhail chose "Accept the audit", with its corrections, on a card in the project thread on 24 December 2026, 12:50:03 UTC. The experiment is **Audited with limits**.
The corrections of section 4 were added on the same day. Putting them on GitHub needs a separate yes.

## 7. Follow-up (nothing starts without a plan approved by Suhail)

1. **Read Austin et al. 2007 in full**, and the shorter paper by McAree et al. 2007 on the same shovel. Both are about friction measured on a real machine.
2. **A better second test:** alarm limit from at least 20,000 healthy shovels, exact cost, the error compared with the true load, tilt of the house measured and in the model, and the empty return of a normal work
   cycle instead of a special check motion. The *diagnostics* here give its predictions.
3. **Still missing from the field:** the friction of one healthy shovel on several days, cold and warm, with the tilt of the house written down.
