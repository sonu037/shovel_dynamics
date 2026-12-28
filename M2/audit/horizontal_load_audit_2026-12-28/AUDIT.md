# Audit of the horizontal load test (can the shovel model tell a horizontal digging force from a vertical one?)

**Accepted by Suhail on 28 December 2026, 06:15 UTC (section 6).** Tree audited: `333540e` (the test) in `870bc97`.
Reading and recalculation only. No simulation was made, no limit was changed. On GitHub since 28 December 2026, after Suhail's yes of 06:19 UTC (branch `claude/project-thread-jallkh`).

Experiment: `M2/experiments/08_held_out/hload/` (registry id MS02-HLOAD). Calculations that go beyond a recomputation are marked *diagnostic*.
They were made after the run and were not planned. They show how far a saved number can be trusted, and may not be quoted.

Words used here:

| Word | Meaning | In `RESULTS.md` |
|---|---|---|
| saddle only | force read from the hoist side alone (saddle torque); it assumes that the force is vertical | S |
| two channels | force read from saddle torque and crowd force together; gives the vertical and the horizontal part | T |
| steep motion | handle at 30 to 60 degrees, 8.75 +/- 2 m | E0 |
| lifting motion | handle at -21 to -3 degrees, 7.325 +/- 0.275 m; from Rasuli's field record | E1 |
| loads V, XY, X | vertical only; both; horizontal only. Sines of 100 kN at the bail | V, XY, X |

## Verdict

1. **The saved numbers are right.** New code gives all 90 table entries (average, RMS and largest error) again. Plan, model, lock, files and the one run are in order.
2. **The two main answers stand.** With a horizontal force F_x the saddle-only reading of the vertical force is wrong by F_x times tan(handle angle), with a minus sign. The two channels together read both parts.
   This follows from the equations. The test confirms that model and code obey them; it is not a discovery and no proof for a real machine.
3. **One printed sentence is wrong:** the two-channel errors "are not smaller" than the saddle-only errors. That is true only for a wrong dipper mass and without a horizontal force.
   For a wrong centre of gravity they are smaller, and as soon as a real horizontal force acts, the two channels are usually better (finding 1).
4. **The weak side of the second channel was not tested.** The crowd friction was known exactly and was tiny. An error in the crowd force goes directly into the reading (finding 2, *diagnostic*).
5. **The big numbers (76.6 and 85.5 kN) belong to a motion that no rope shovel of this size can make.** They check the equations. For a shovel only the lifting motion may be used: 17.5 kN (finding 3).

| Part of the experiment | Numbers reproduced? | Status |
|---|---|---|
| Question 1: saddle only with a horizontal force | Yes | **Audited with limits**; for a shovel only the lifting motion |
| Question 2: two channels, right values | Yes | **Audited with limits**: a check of model and code |
| Question 3: two channels, wrong values | Yes | **Audited with limits**; the sentence "not smaller" is withdrawn |
| The model copy with a horizontal force (our main model since 22 December) | Yes | **sound**: differs from the vertical-only model in the force path only, and the energy balance closes |

**A limit of this audit:** the same author (Claude) wrote the plan, the model copy, the test and this audit. It is not a second person's review.

---

## 1. Files and timeline

Times are UTC.

| Check | Result |
|---|---|
| Suhail's typed yes | 21 December 2026, 13:29:05, before build, lock and run |
| Predictions | committed 08:37 and on GitHub 13:32:42 on 21 December, before anything was built |
| Lock `e828cd4` | on GitHub 14:55:22, by GitHub's own record. The run started at 15:11:46 |
| Plan, model, scripts and predictions after the lock | unchanged in git; all checksums equal to the plan |
| Runs | one build, one short trial (saves nothing), one run. No restart |
| Results file, log and two console files | checksums equal to the list written on MATLAB Online |
| The prediction script, run again now | gives all 180 numbers of the locked table again, difference 0 |

## 2. Recomputation

| Script (output next to it) | What it does | Result |
|---|---|---|
| `recompute_from_saved_signals.py` | imports nothing from the project; derives the equations of motion from the energies, solves the two channels as a 2 x 2 system; files, model file, all tables, the five predictions | all checks pass. Largest difference: stored tables 1.5e-13 kN, printed log 0.00005 kN (rounding) |
| `diagnostics.py` | what the answers depend on, with the saved signals of the six runs | section 3 |

    python -I M2/audit/horizontal_load_audit_2026-12-28/<script>        (Python 3.13.18 with numpy, scipy, h5py, sympy)

Three checks that the test itself did not make:

- **Energy.** Over 60 s the work of drives, friction and load equals the change of kinetic and potential energy within 0.0006 J. If the load acted only 0.1 m further out, 1.1 to 12.6 kJ would be missing; with the
  wrong sign of the horizontal force 284 to 569 kJ. So the force acts where, how and in the direction we say. This check does not use the equations of motion or the accelerations.
- **Against older files.** With the vertical load alone, the eight signals are equal, bit for bit, to those of the vertical-only model saved on 19 December in another session.
- **Model file.** Compared block by block with the vertical-only model: four new blocks, one changed force block, new connections of the force path. The only other change is three solver entries that MATLAB R2026b writes by itself.

## 3. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used; **minor** = record keeping or wording.

### What the numbers mean

| No. | Severity | Finding |
|---|---|---|
| 1 | **Critical** | **"Not smaller than S's" is wrong as a general sentence** (`RESULTS.md` question 3, `M2_README.md`, `research_log.md`). The table under it shows the opposite for the centre of gravity: 1.40 instead of 2.64 kN (steep) and 2.85 instead of 3.03 kN (lifting). It holds for a wrong mass: 22.67 instead of 19.13 kN and 18.59 instead of 18.13 kN; in the lifting motion that is a difference of 0.46 kN only. And it compares the two at zero horizontal force, the best case for the saddle-only reading. With the horizontal force and all three wrong values the printed tables give the table below. *Diagnostic*: with all three wrong values the two channels read the vertical force better as soon as the horizontal force has an amplitude of 9 to 44 kN in the lifting motion and 6 to 24 kN in the steep one, depending on its timing and direction. |
| 2 | Major | **The price of the second channel was not tested.** The test changes mass, inertia and centre of gravity. Friction was known exactly, and it is tiny in this model: at most 1.4 kN in the crowd, against a crowd force of up to 575 kN. A crowd force that is wrong by some kN gives a force reading that is wrong by the same kN; the saddle-only reading does not notice it. *Diagnostic*, crowd drive loss of 5 % that the model does not know: 1.9 kN vertical and 6.5 kN horizontal in the lifting motion, 15.0 and 12.4 kN in the steep one. So "two channels are better" is shown for wrong masses, not for a real crowd drive. |
| 3 | Major | **The steep motion is not a motion of a rope shovel.** This was found on 23 December, one day after `RESULTS.md` was written, and stands in `claims.md` but not in `RESULTS.md`. The rope would have to push for 44 % of the cycle. All steep numbers (85.5, 76.6, 22.67, 24.15 kN) are checks of the equations and must not be called errors of a shovel. The lifting motion is possible also with these loads: the saddle torque never falls below 1.9 MN m, so the rope always pulls (*diagnostic*). |
| 4 | Major | **"Exact" and "2e-07 N" say nothing about accuracy.** Shovel and reading use the same equations, without noise, and the reading works sample by sample. So it must be exact on every motion, whatever the controller does. The rest of 2.2e-07 N is only a rounded damping value in the model file; with the rounded value also in the reading it falls to 3.3e-10 N. Two earlier tests had already shown the same with a horizontal force and a prescribed motion (P02, second and third version). New in this test are the sizes of the errors with wrong values, and the proof that the model copy is sound. |
| 5 | Minor | **"76.6 to 85.5 kN" is not a range of two loads.** Loads XY and X have the same horizontal force, only shifted in time, and the vertical force does not matter here. The difference comes from the 60 s window. *Diagnostic*: over a long time both give 81.2 kN; in a 60 s window the time shift alone gives 75 to 87 kN. So the sentence "RMS and maximum are the robust numbers" does not hold for the RMS of the steep motion. For the lifting motion it does (17.2 to 17.9 kN). The useful form of the answer is the rule itself: 18 % of the horizontal force at 10 degrees, 38 % at 21 degrees, 100 % at 45 degrees, 173 % at 60 degrees. |
| 6 | Minor | **"A fixed offset" is too simple.** The two-channel error does not depend on the load, but it changes with the handle position. Mass +5 %: vertical 17.9 to 19.3 kN and horizontal -2.6 to -0.6 kN during the lifting motion (*diagnostic*; the printed largest values are 19.3 and 2.6 kN). |
| 7 | Minor | **One size and one sign for each wrong value.** +5 % mass and +0.05 m push the vertical force in the same direction. With opposite signs they cancel in part: 15.6 instead of 21.6 kN in the lifting motion (*diagnostic*). The sizes are assumptions, not measured errors of a machine. |

RMS error of the vertical force with all three wrong values, in kN (printed in the log, reproduced):

| Motion and load | Saddle only | Two channels |
|---|---|---|
| Lifting, vertical load only | 21.3 | 21.6 |
| Lifting, both loads | 25.5 | 21.6 |
| Lifting, horizontal load only | 29.1 | 21.6 |
| Steep, vertical load only | 21.9 | 24.2 |
| Steep, both loads | 95.6 | 24.2 |
| Steep, horizontal load only | 76.5 | 24.2 |

The saddle-only reading also says nothing about the horizontal force itself; the two channels read it with an error of 1.1 kN (lifting) and 2.2 kN (steep).

### Records

| No. | Severity | Finding |
|---|---|---|
| 8 | Minor | **The check "logged force = commanded force" checks nothing.** Both come from the same sine blocks, so the difference is exactly zero in every case. That the mechanism feels the force is shown by the check of the drive forces (gate G4) and by the energy balance above. |
| 9 | Minor | **RMS of the horizontal force:** `RESULTS.md` compares with 70.7 kN, the value for whole periods. In the window it is 71.8 kN (XY) and 69.6 kN (X). The steep error is therefore 1.19 and 1.10 times the force, the lifting error 0.24 and 0.25 times. The conclusion does not change. |
| 10 | Minor | **The five predictions could hardly fail.** Four follow from the equations or from earlier runs, and the fifth agrees within the rounding of the stored table. `RESULTS.md` section 4 already says that this is no independent test. It must stay next to the words "all predictions hold". |
| 11 | Minor | **No own row in `claims.md`.** The result stands only as notes in two rows of the older vertical-only test. |
| 12 | Minor | **Finding 12 of the audit of 3 December** ("no horizontal force in P06 to P08B") can be closed: P06 and P07 were repeated with a horizontal force on 18 December, this test does it for P08B, and P08A is only a check of old files. |

### Novelty (three searches on 28 December 2026, abstracts only)

| No. | Severity | Finding |
|---|---|---|
| 13 | Major | **Reading both parts of the digging force from the drive forces is known.** For excavators: [Hu et al. 2013](https://consensus.app/papers/details/w:1ae437e7-a799-415e-bf73-83138fcf377b/?utm_source=claude_desktop) (both parts of the digging resistance from two cylinder forces), [Palomba et al. 2019](https://consensus.app/papers/details/w:ab6d5415-7f27-46f5-b299-e3e934ac7bda/?utm_source=claude_desktop) (digging force and payload, with model errors, in simulation), [Werner et al. 2025](https://consensus.app/papers/details/w:36031db6-b061-4817-9e63-0640e42722a3/?utm_source=claude_desktop) (force in two directions on a real 25 t machine). For a wheel loader: [Madau et al. 2021](https://consensus.app/papers/details/w:355618ca-a03b-469c-bfaa-a7ea75f759bb/?utm_source=claude_desktop) (vertical and horizontal). That wrong model values go straight into the force is stated for robot arms by [Pyrhönen et al. 2024](https://consensus.app/papers/details/w:36167be7-7095-4b15-b027-b4dd8b28a5a8/?utm_source=claude_desktop). That one signal cannot give two unknown forces is plain algebra. So this test is a supporting check for paper A, not a contribution of its own. The searches found no paper that gives these error sizes for a rope shovel; that is a lead, not a claim. |

## 4. Lines corrected (added as dated notes after the decision, nothing deleted, the locked plan is not edited)

| Where | Printed | Note | Finding |
|---|---|---|---|
| `RESULTS.md` question 3; `M2_README.md`; `research_log.md` | "they are not smaller than S's" | "larger only for a wrong mass; smaller for a wrong centre of gravity; compared without a horizontal force. With a horizontal force and all three wrong values the two channels are better in all four runs" | 1 |
| `RESULTS.md` questions 1 and 3 | numbers of E0 | "E0 cannot be driven by a rope; check of the equations only" | 3 |
| `RESULTS.md` question 1 | "RMS and maximum are the robust numbers"; "76.6 to 85.5 kN" | "same force, shifted in time; the RMS of E0 depends on the window" | 5 |
| `RESULTS.md` question 1 | "70.7 kN" | "71.8 and 69.6 kN in the window" | 9 |
| `RESULTS.md`, "What this says" | "a fixed offset" | "does not depend on the load, but changes with the handle position" | 6 |
| `RESULTS.md` section 6 | limits | add: crowd friction known exactly and tiny; one sign for each wrong value; the gate on the logged force; known in the literature | 2, 7, 8, 13 |
| `claims.md` | no own row | new row with section 5; the two old notes stay | 11 |
| Registry (`EXPERIMENTS.csv`, `PAPERS.md`) | "Recorded, not audited" | "Audited" with the limits of section 5 | |
| Audit of 3 December, finding 12 | open | closed | 12 |
| Milestone summary (Claude Doc) | "not audited, do not quote" | the lines of section 5 | |

## 5. What may be quoted

All in simulation, for the simplified shovel of Rasuli's machine (two drives act directly on saddle and slide, no rope, no rack), without noise, with the same equations in shovel and reading, slow motions, and sine forces of 100 kN at the bail.

- **If only the hoist side is read, a horizontal force F_x makes the vertical force wrong by -F_x tan(handle angle).** In the lifting motion (-21 to -3 degrees) a horizontal sine of 100 kN gives an error of 17.5 kN RMS and 38 kN at most.
- **If hoist and crowd are read together, both parts of the force come out**, because there are two equations for two unknowns.
- **Wrong model values still go into the reading, and the error does not depend on the load.** Lifting motion, two channels, average error: mass 5 % too high +18.6 kN vertical and -1.7 kN horizontal;
  centre of gravity 0.05 m wrong +2.9 and +0.6 kN; inertia 10 % too high less than 0.02 kN; all three +21.6 and -1.1 kN.
- For a wrong mass alone and no horizontal force, the second channel does not help: 18.6 against 18.1 kN. With all three wrong values and a horizontal force it does: 21.6 against 25.5 and 29.1 kN (RMS, vertical part).
- So mass and centre of gravity must be calibrated before either reading is used.
- The numbers of the steep motion only as a check of the equations, together with the words "not a motion of a real shovel".

**Not quotable:**

- every *diagnostic*
- "the two-channel errors are not smaller"
- 2e-07 N, or "exact", as an accuracy
- "all predictions hold" as a proof
- "two channels are better" for a real machine, because the crowd drive was not tested
- any use of the word validation, and any claim of a new method

**In one sentence:** in simulation, the hoist side alone mistakes a horizontal digging force for a vertical one, by the horizontal force times the tangent of the handle angle; hoist and crowd together read both, but a wrong dipper mass still spoils the reading.

## 6. Decision

Suhail chose "Yes, accept it", with the corrections, on a card in the project thread on 28 December 2026, 06:15:41 UTC. The experiment is **Audited with limits**.
The corrections of section 4 were added on the same day. On GitHub since 28 December 2026, after Suhail's yes of 06:19 UTC (branch `claude/project-thread-jallkh`).

## 7. Follow-up (nothing starts without a plan approved by Suhail)

1. **No new run is needed to close this test.** The missing part, a crowd drive with friction and losses, is already in the rope and rack model and in the calibration test (both audited with limits).
2. **Draft of paper 1** (`papers/paper1_identifiability_gmo/paper1_tmech.tex`, "External Load Jacobian Mapping") still takes a vertical digging force only, and the sign of its load equation does not follow from the line above it. To be corrected when the paper is rebuilt.
