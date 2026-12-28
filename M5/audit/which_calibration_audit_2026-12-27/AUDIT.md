# Audit of the calibration test (which calibration does the shovel model need?)

**Accepted by Suhail on 28 December 2026, 06:05 UTC (section 6).** Written on 27 December. Tree audited: `ee36833`.
Reading and recalculation only. No new shovel was drawn, no MATLAB run was made, no limit was changed. On GitHub since 28 December 2026, after Suhail's yes of 06:19 UTC (branch `claude/project-thread-jallkh`).

Experiment: `M5/experiments/02_which_calibration/` (registry id WHICH-CALIBRATION). Calculations that go beyond a recomputation are marked *diagnostic*.
They were made after the run and were not planned. They show how far a saved number can be trusted, and may not be quoted.

"Shovels that pass" is always the weaker of the two motor signals, unless two numbers are given: electric power / torque value of a drive that corrects for heat.

## Verdict

1. **The saved numbers are right.** New code gives all 112 counts, the answers, and every number typed in `results.md` again from the saved table.
2. **The "yes" for a known weight is firm, although 374 against 372 looks narrow.** The number 372 already contains the safety margin: 90 % would be 360 shovels. A calibration that is really only 90 % good
   reaches 372 in 2 of 100 tests. The earlier trial draw gave 389. With 21 assumptions changed one after the other (*diagnostic*) the count stays between 370 and 382. Only a weight that is 20 % wrong destroys it (32).
3. **A "no" that is close to 372 is not firm.** The same rule often says "no" to a calibration that is good enough: with a true share of 93 % in about half of all tests.
   Two of our statements are of this kind and must be called **undecided**: "the empty dipper is not enough with good machine data" (371) and "the textbook model is not enough" (371 and 365).
4. **Everything that is far below 372 stands:** no calibration, and the empty dipper alone when the machine data are rough (120 and 196).
5. **"Within 10 %" is an average while the shovel digs, not a promise for every moment.** In the shovels that pass, the largest error at one moment is about 10 % in the middle and up to 18 % in nine of ten (*diagnostic*).
6. **It is still only a computer shovel.** Random shovels and model have the same parts. The test can show that a calibration is too weak. It cannot show that it is good enough on a real machine.

| Part of the experiment | Numbers reproduced? | Status |
|---|---|---|
| Rough data: none, empty dipper simple, empty dipper full | Yes | **Audited with limits**: not enough, clear |
| Steel weight, full dipper, full dipper with a daily check | Yes | **Audited with limits**: enough. Steel weight and full dipper are equal; the order in the list decides between them |
| Good data: none, empty dipper simple | Yes | **Audited with limits**: not enough |
| Good data: empty dipper full | Yes | **Undecided**: "no" by the fixed rule, one shovel short |
| Simple textbook model | Yes | **Undecided**, and it was only looked at |
| Tilt, friction, distances | Yes | **Audited with limits**: the tilt that matters is a change between the two days (finding 5) |
| Simscape shovel | Yes | **Audited with limits**: supports the "yes", decides nothing with good data (finding 9) |

**A limit of this audit:** the same author (Claude) wrote the plan, the models, the test and this audit. It is not a second person's review.

---

## 1. Files and timeline

All times are UTC, 27 December 2026.

| Check | Result |
|---|---|
| Plan approved by Suhail (card, 14:41:04) | yes, before the lock |
| Rule, list of calibrations and limits in the approved plan and in `test_plan.md` | the same. Section 8 of the plan names what was fixed later: four heat cases instead of two, and the same shovels in every case |
| Lock `5e2a893`, 15:11:58 | 6 seconds before the first calculation (15:12:04). Not public: a local commit and a copy with checksums in the project folder |
| The 21 locked files | unchanged, by checksum and in the commit |
| Random numbers | from the minute of the approval, as planned; 400 different shovels; one set of result files |
| Seen before the lock | 440 trial shovels (start numbers 41 and 42) and the Python solution of the eight Simscape runs, as the plan says |
| The locked code gives the trial of start number 42 again | yes, first 20 shovels in all cases, difference 0 |

## 2. Recomputation

| Script (output next to it) | What it does | Result |
|---|---|---|
| `recompute_from_saved_files.py` | imports nothing from the project; lock, files, counts, intervals, middles, answers, predictions, all typed numbers | 27 of 27 checks pass |
| `margins.py` | how firm the close calls are: earlier trial, other limits, the same shovels in pairs, what the rule does, why shovels fail | section 3, findings 1 to 3 and 6 |
| `diagnostics.py` | the same 400 shovels with the locked code, one assumption changed at a time; no new random numbers | gives the saved errors again (difference below 1e-14 %); section 3 |

    python M5/audit/which_calibration_audit_2026-12-27/<script>        (diagnostics.py also with the word "more")

## 3. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used; **minor** = record keeping or wording.

### The narrow margins

| No. | Severity | Finding |
|---|---|---|
| 1 | Major | **The "yes" for the steel weight is firmer than 374 against 372 looks.** Chance to reach 372 with a true share of 90 %: 2 %. Test and trial give 374 and 389 with rough data, 376 and 388 with good data. Together 763 of 800 pass with rough data, 95.4 % (93.7 to 96.6). *Diagnostic*: with a limit of 9.5 % instead of 10 % the count is 373, with 10.5 % it is 376. |
| 2 | **Critical** | **Two "no" are undecided.** Empty dipper with good data: 371 in the test, 377 in the trial, together 94.6 % (92.8 to 96.0). Textbook model with the full dipper: good 371 and 385, rough 365 and 381, together 94.5 and 93.2 %. By our own rule these would be "enough" in the trial. The rule protects against a wrong "yes", not against a wrong "no". The printed sentence "close, but not enough. The full geometry of the shovel is worth keeping" says too much: with rough data 10 shovels gain from the full geometry and 1 loses. |
| 3 | Major | **Clear and not clear in pairs.** Rough data, steel weight against empty dipper: 178 shovels gain and none loses (electric power), 180 and 1 (torque value). That is beyond doubt. Good data: 5 and 0, 13 and 0, a small gain. Steel weight against full dipper: 2 and 2, 1 and 5, **no difference**. So "a known weight" is the result. That it is the steel weight comes only from the order of the list. |

### What the numbers mean

| No. | Severity | Finding |
|---|---|---|
| 4 | Major | **Average, not every moment.** The error is an average (RMS) while the force is above 10 % of its largest value. *Diagnostic*, rough data, steel weight, electric power, shovels that pass: largest error at one moment 10 % in the middle, below 18 % in nine of ten, 46 % in the worst one. Against the average force instead of the largest one the error is 4.5 % in the middle. |
| 5 | Major | **Tilt: the change between the two days does the harm.** In the test the tilt of each day is drawn on its own. *Diagnostic*: a tilt of about 1 degree that nobody knows, but is **the same** at the calibration and at digging, gives 375 / 382. A different one gives 348 / 354. Tilts of 0.25 and 0.5 degrees give 374 / 391 and 372 / 383. So "no calibration survives a tilt" is too strong, and 0.1 degrees is more exact than needed; about 0.25 degrees costs nothing. |
| 6 | Major | **Why electric power fails: a hoist motor that turns too slowly.** 23 of the 26 shovels that fail have it below 1 Hz for more than a tenth of the digging time. There the power says nothing and the reading is bridged by a straight line. None of these shovels fails with the torque value. So the remaining limit is known and has a remedy: use the torque value of a drive that corrects for heat (*diagnostic*). |
| 7 | Major | **Same parts in shovel and model.** The random shovels do not bend, have no play, and their friction follows the same formula as in the model. This makes every calibration look better than it will be. The Simscape shovel adds only the stretch of the rope. |

### How far the result carries (all *diagnostic*, rough data)

| No. | Severity | Assumption changed | Shovels that pass (before: 374 / 393) |
|---|---|---|---|
| 8 | Major | Steel weight **and** daily check, the case that was not tested: friction changes by 10 %; by 20 % | 380 / 398; 382 / 398 |
| | Minor | Friction changes by 15 %, no daily check | **370** / 384 |
| | Minor | Daily check with cold motors, as the page for the mine asks ("before work"), full dipper: friction 10 %; 20 % | 377 / 399; 379 / 399. Still enough, but the usual error is 4.3 % instead of 3.4 % |
| | Minor | Hoist factor wrong by 2 or 1/2 on top of the 43 %. Our WK-20 data leave open whether the rope has one or two parts, and 43 % does not cover this | 375 / 392 |
| | Minor | Steel weight 3 % heavier than believed; 5 %; 20 % | 374 / 391; 374 / 389; **32 / 29** |
| | Minor | Zero of the handle angle wrong by 0.25, 0.5, 1 degree, the same on both days; zero of the bail distance by 5 cm | 375 / 393, 374 / 395, 374 / 394; 374 / 394 |
| | Minor | Clocks of motor and handle 0.1 s apart | 374 / 391 |
| | Minor | The fit is told half or twice the true error sizes | 373 / 391; 375 / 393 |
| | Minor | Rope and rack speed from the calibrated model. The test used the true speeds, which nobody knows on a real machine | 375 / 393 |
| | Minor | Steel weight and daily check with many of these errors at once (tilt 0.25 degrees, cold motors, clocks, zero of the angle, own speeds) | 372 / 398 |

### Records

| No. | Severity | Finding |
|---|---|---|
| 9 | Minor | **The Simscape part cannot tell the calibrations apart with good data:** even without a calibration its error is only 4.6 %. With rough data it can: 20.8, 14.2 and 15.2 % for numbers 1 to 3, about 6 % for 4 to 6. |
| 10 | Minor | **"138 of 140 predictions hold"** is no strong proof. The author had seen 440 trial shovels, and the 28 Simscape rows were predicted from the same runs. `results.md` says so. For the random shovels alone it is 110 of 112. |
| 11 | Minor | **The lock is not public.** The proof is the commit, the copy with checksums and the time of the checklist in the project thread. For a paper the lock should be public before the run. |

### Novelty (two searches on 27 December 2026, abstracts only)

| No. | Severity | Finding |
|---|---|---|
| 12 | Minor | **Nothing here is new as a method.** An empty run and a run with a known weight to fix the drive factors: [Gautier et al. 2012](https://consensus.app/papers/details/w:4cb280c2-8da8-43ae-b7cb-2a7b952a07e4/?utm_source=claude_desktop) for robot arms, [Werner et al. 2025](https://consensus.app/papers/details/w:36031db6-b061-4817-9e63-0640e42722a3/?utm_source=claude_desktop) for an excavator, Rasuli 2012 and 2014 for a rope shovel. Not named in this test yet: [Slob 2007](https://consensus.app/papers/details/w:7cd009df-d022-426d-9584-d0c6c23f56b8/?utm_source=claude_desktop), payload of an electric mining shovel, where friction limits the reading from motor currents, and [Bi et al. 2019](https://consensus.app/papers/details/w:ba67ad77-2a70-4692-b0df-bbe41a1d9e49/?utm_source=claude_desktop), payload of a cable shovel on a small model. The two searches found no paper that compares how much calibration a rope shovel needs for its **digging force**. That is a lead, not a claim. |

## 4. Lines corrected (added as dated notes after the decision, nothing deleted, locked files not edited)

| Where | Printed | Note | Finding |
|---|---|---|---|
| `results.md`, answer and first table | "number 4, a known steel weight" | "a known weight; steel weight and weighed full dipper are equal, the steel weight comes first only because it is less work" | 3 |
| `results.md`, first table; `claims.md` | good data, number 3: "no, by one shovel"; "371 not enough" | "undecided" | 2 |
| `results.md` section 2 | textbook model: "close, but not enough. The full geometry of the shovel is worth keeping" | "undecided; the gain of the full geometry is small" | 2 |
| `results.md` sections 3 and 8 | "no calibration survives it"; "to 0.1 degrees" | "this holds for a tilt that changes by about 1 degree between the two days" | 5 |
| `results.md` section 4 | electric power fails in 20 shovels | the cause: hoist motor below 1 Hz | 6 |
| `results.md` section 9 | "The margins are small" | "a yes at 374 is firm, a no at 371 is not"; the error is an average, single moments are larger | 1, 2, 4 |
| `claims.md`, `research_log.md`, registry | not audited | status, and the notes above | |
| Results page | "within 10 %"; small margin; tilt | the same notes, and the status | 1, 2, 4, 5 |
| Page for the mine | daily check "before work" | "when the motors are warm"; do not set the zero of the angle sensor again between calibration and digging | 5, 8 |

## 5. What may be quoted

All in simulation, for a rope and rack shovel whose sizes we know only roughly (gear factors wrong by up to 43 %, dipper mass by 15 %), with friction that changes by 10 % from day to day and a tilt known to 0.1 degrees.
"Pass" means that the average (RMS) error of the digging force while digging is at most 10 % of the largest digging force.

- **After slow movements with an empty dipper and with a known weight, at least 374 of 400 random shovels pass, with either of the two motor signals.** The known weight is 8.4 t of steel or a weighed full dipper of about 30 t. Both do equally well.
- Without a calibration 22 pass. With an empty dipper alone 120 to 214 pass, depending on the fit and on the motor signal. So with roughly known sizes **an empty dipper is not enough, a known weight is needed.**
- If the sizes are known well, 343 pass without a calibration and 376 with the steel weight.
- In the Simscape shovel, whose rope stretches, the error with a known weight is at most 6.5 %.
- If the tilt of the house differs by about 1 degree between the two days and nobody measures it, 348 pass with the steel weight. If friction changes by 20 % from day to day, 349 pass.
  With a full dipper and a daily check of 1.5 minutes, 382 pass although friction changes by 20 %.
- A second weight that is read right does not show that the digging force is right: rank correlation 0.07.

**Not quotable:**

- every *diagnostic*, and the trial draw
- "the empty dipper is not enough with good machine data" and "the textbook model is not enough" (undecided)
- "the steel weight is better than a full dipper"
- "the digging force is within 10 %" without the words average and largest force
- "138 of 140 predictions hold" as a proof
- any statement about a real WK-20, and any claim of a new method

**In one sentence:** in simulation, a shovel whose sizes are only roughly known needs a known weight, not only an empty dipper, before its digging force can be read from the motors within 10 % of the largest force on average.

## 6. Decision

Suhail chose "Yes, accept it", with the corrections, on a card in the project thread on 28 December 2026, 06:05:29 UTC. The experiment is **Audited with limits**.
The corrections of section 4 were added on the same day. On GitHub since 28 December 2026, after Suhail's yes of 06:19 UTC (branch `claude/project-thread-jallkh`).

## 7. Follow-up (nothing starts without Suhail)

1. **Page for the mine:** two small changes (section 4). The steel weight with the daily check can be offered there too; it looks as good as the full dipper (*diagnostic*).
2. **A test with a digging force that is measured** is the only way to show that the reading is right on a real machine.
3. **For a paper:** a new draw with the lock made public before the run, a larger number of shovels so that no answer hangs on one shovel, and a shovel that bends and has play.

Searches: [first](https://consensus.app/quick/?q=dynamic+parameter+identification+with+known+payload+mass+to+calibrate+drive+gains%2C+base+inclination+error+and+friction+variation%2C+excavator+or+robot+load+estimation&utm_source=claude_desktop), [second](https://consensus.app/quick/?q=rope+shovel+payload+or+digging+force+estimation+calibration+with+known+weight+field+test&utm_source=claude_desktop).
