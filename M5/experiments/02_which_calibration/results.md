# Which calibration does the shovel model need: results

**Question.** What is the simplest calibration after which the digging force can be read within 10 %?

**Answer by the rule fixed before the run: number 4, a known steel weight in the dipper.** The same answer for good and for rough machine data. Our WK-20 is the rough case today, because its two sets of hoist data do not agree.

*[Audit note 2026-12-28, finding 3: read "a known weight". Steel weight and weighed full dipper are equally good; the steel weight comes first only because it is less work.]*

| Calibration | Rough data: shovels that pass, of 400 (needed: 372 with both signals) | Rough data: largest error of the Simscape shovel (limit: 10 %) | Good data: shovels that pass | Good data: largest error of the Simscape shovel | Enough? rough / good |
| --- | --- | --- | --- | --- | --- |
| 1. None | 22 and 22 | 20.8 % | 343 and 345 | 4.6 % | no / no |
| 2. Empty dipper, simple | 120 and 128 | 14.2 % | 372 and 368 | 4.2 % | no / no |
| 3. Empty dipper, full | 196 and 214 | 15.2 % | 371 and 381 | 5.7 % | no / **no, by one shovel** |
| **4. Steel weight** | **374 and 393** | 6.1 % | **376 and 394** | 5.9 % | **yes / yes** |
| 5. Full dipper | 374 and 397 | 6.5 % | 375 and 395 | 5.9 % | yes / yes |
| 6. Full dipper and a daily check | 380 and 399 | 5.7 % | 382 and 400 | 5.1 % | yes / yes |

Two numbers: read from the electric power, and from the torque value of a drive that corrects for heat.

*[Audit note 2026-12-28, finding 2: number 3 with good data is **undecided**, not "no". It misses by one shovel here and reached 372 in the earlier trial.]*

*[Audit note 2026-12-28, finding 4: "within 10 %" is an average (RMS) while the shovel digs, in % of the largest digging force. Single moments can be more wrong.]*

**What must be controlled:** the tilt of the house and the friction. The distances on the machine are not critical.

**Status since 28 December 2026: Audited with limits. Quote only what section 5 of the audit allows (`M5/audit/which_calibration_audit_2026-12-27/AUDIT.md`).** The corrections are
the dated notes in this file; nothing was deleted, and no limit was changed.

Status before the audit: Recorded, not audited, not quotable. Plan: `test_plan.md`, approved on 27 December 2026, locked in commit `5e2a893` before the first calculation. The lock is a commit and a copy with checksums
in the project folder; it was not on GitHub before the run. Everything ran once (`run_record.md`). Judged by the locked script `compare_with_predictions.py`; full output in `comparison_output.txt`.

This is a simulation. It says which calibration to do, not how good the reading on a real WK-20 will be.

## 1. Did the code work?

All six checks of section 7 of the plan pass: 21 locked files unchanged, the eight saved Simscape runs are the right ones, 400 different shovels, 0 of 44,800 calculations failed, the counts agree with the saved errors, all 112
errors of the Simscape shovel are there.

## 2. Which calibration is enough

![Shovels that pass after each calibration](results/figure_1_which_calibration_is_enough.png)

- **Without a calibration and with rough data nearly every reading is wrong:** the middle error is 33 % of the largest digging force.
- **An empty dipper is not enough with rough data.** It shows how drive force and dipper mass belong together, but not how large each one is. A known weight fixes the scale.
  With electric power, 178 shovels pass with the steel weight and fail with the empty dipper; none goes the other way.
- **Steel weight or full dipper makes no difference** (374 and 374 with rough data).
- **With good data numbers 3 and 4 are nearly equal.** Number 3 misses the limit by one shovel. The rule says no, but nobody should read much into one shovel.
- **Number 5 with the simple textbook model** (looked at, not in the list) gets 365 with rough and 371 with good data: close, but not enough. The full geometry of the shovel is worth keeping.
  *[Audit note 2026-12-28, finding 2: **undecided**. It reached 372 in the earlier trial. The gain of the full geometry is small.]*

![The Simscape shovel](results/figure_3_the_simscape_shovel.png)

The Simscape shovel has a rope that stretches, which the calibration does not know. With the steel weight its error stays below 6.1 % in all four heat cases. With 16 other patterns of errors (looked at only) numbers 4, 5 and 6
stay below 6.3 % in all 64 cases each.

## 3. What can spoil a calibration

![What can spoil a calibration](results/figure_2_what_can_spoil_a_calibration.png)

Shovels that pass, weaker of the two motor signals. Bold: below 372.

| What goes wrong | Rough, number 4 | Rough, number 6 | Good, number 4 | Good, number 6 | Answer |
| --- | --- | --- | --- | --- | --- |
| Nothing | 374 | 380 | 376 | 382 | |
| House tilted by about 1 degree, nobody measures it | **348** | **357** | **348** | **361** | **must be controlled** |
| Friction changes by 20 % from day to day | **349** | 382 | **352** | 383 | **must be controlled** |
| Distances measured twice as badly | 375 | 379 | 375 | 379 | not critical |

- **Tilt:** no calibration survives it, the daily check neither. In the test the tilt was known to 0.1 degrees on both days. Values between 0.1 and 1 degree were not tested.
  *[Audit note 2026-12-28, finding 5: in the test the tilt of the two days differs. "No calibration survives it" holds for a tilt that changes between the calibration and the digging.]*
- **Friction:** the main case assumes a change of 10 % from day to day. There is no field number for it. If it is 20 %, only the daily check with the empty dipper (two movements, 1.5 minutes) keeps the reading good.
- The daily check was calculated together with the full dipper only. "Steel weight and a daily check" was not tested.

## 4. What limits the reading now (looked at after the answers were known)

`look_at_failing_shovels.py` gives the model the true sizes, the true friction and the true tilt of the day. Then only the error of the motor signals is left.

| Motor signal | Perfect shovel model | Number 4, rough data | Number 6, rough data |
| --- | --- | --- | --- |
| Electric power | 380 | 374 | 380 |
| Torque value of a drive that corrects for heat | 394 | 393 | 399 |

- **With electric power 20 shovels fail even with a perfect shovel model.** They are 20 of the 26 that fail with number 4. A better calibration of the shovel can hardly gain more; a better motor signal can.
  *[Audit note 2026-12-28, finding 6: the cause is a hoist motor that turns too slowly (below 1 Hz) for the electric power. Prefer the torque value of a drive that corrects for heat.]*
- With the torque value, some calibrations do better than the perfect model (399 against 394), because the fit also takes up a part of the error of the motor.

## 5. Can the calibration be checked on a real machine? (looked at only)

`look_at_checks_output.txt`. Two simple checks on the day of digging, and how well they order the shovels by their real error (rank correlation, 1 = perfectly):

| Check, after number 4, rough data | Usual reading | Rank correlation with the error of the digging force |
| --- | --- | --- |
| Force left over with the empty dipper | 8 kN | 0.39 |
| Reading of a second weight of 15 t | 4.8 % wrong | 0.07 |

- **Neither check proves that the digging force is right.** A right second weight says almost nothing: 6 of 257 readings with the weight right within 3 % still have a wrong force. That is as in the known-weight test.
- They do warn of a missing calibration: without one, the empty dipper shows 73 kN instead of 8 kN.
- So a test with a digging force that is measured directly is still needed.

## 6. Against the predictions

138 of 140 rows of predictions hold. Two are missed: number 6 with electric power passes in 382 shovels (predicted 383 to 400), and with distances twice as bad in 379 (predicted 381 to 400). Both change no answer.

- **The expected answer for good data was number 3, with the note that it can become number 4.** It became number 4.
- With electric power numbers 4 to 6 are at the low end of their ranges. The reason is the draw: 20 of its motors are read wrongly even with a perfect shovel model; in the trial draw of 400 there were 13.
- **The 28 Simscape rows are no real test of the predictions.** They were predicted from the Python solution of the same runs, and Python and Simscape differ by less than 0.001 % here. What they show is that the saved runs were read rightly.

## 7. Checked with separate code

`separate_check.py`, locked before the run, has its own equations and uses a standard solver. It calculated the good and the rough case for all 400 shovels and the Simscape shovel again.

- **All 29 comparisons pass, and every answer stays the same.** 26 of the 28 counts are equal; two differ by one shovel (number 6 with good data and electric power: 382 here, 381 there; the textbook model: 371 and 372).
- Single shovels differ by less than 0.03 % of the largest digging force in 95 of 100 readings.
- Simscape shovel: the largest difference is 0.195 %, close to the limit of 0.2 % that the check allows. It belongs to number 3 with rough data (11.4 and 11.6 %), which fails in both. For numbers 4, 5 and 6 the difference is below 0.02 %.
- The separate code shares the random shovels and the motor signals with the main calculation. It checks the shovel equations, the calibration and the counting, not the motor part.

## 8. What to do on the machine

1. Six slow movements of 48 s, three with the empty dipper and three with a known weight: 8.4 t of steel, or a full dipper weighed on the truck scale. The movements of the saved runs:

| Movement | Handle angle (0 = level) | Bail distance from the shaft | Fastest rope, crowd |
| --- | --- | --- | --- |
| A | -40 to 0 degrees, 1 cycle | 8.50 to 10.00 m, 3 cycles | 0.4 m/s, 0.3 m/s |
| B | -32 to -2 degrees, 3 cycles | 8.70 to 10.00 m, 2 cycles | 1.0 m/s, 0.2 m/s |
| C | -39 to -5 degrees, 2 cycles | 8.55 to 9.75 m, 5 cycles | 0.8 m/s, 0.4 m/s |

2. Record torque value, electric power and speed of the hoist and the crowd drive, 10 or more values per second, not smoothed, and the position of the handle, all on one clock.
3. Measure the tilt of the house to 0.1 degrees, at the calibration and on every day of digging.
   *[Audit note 2026-12-28, finding 5: what matters is the change between the two days. Do not set the zero of the angle sensor again in between.]*
4. On every day of digging, movements A and B with the empty dipper. This is needed only if the friction changes by more than about 10 %, but nobody knows that yet, and the daily check is also the way to find out.
   *[Audit note 2026-12-28, finding 8: do it when the motors are warm.]*

The random shovels each had their own movements: 24 to 40 degrees and 1.0 to 1.5 m wide, 1 to 3 cycles of the handle and 2 to 5 of the crowd in 48 s. So the exact movement is not important.

## 9. Limits

- Simulation only. Random shovels and model have the same parts, only with other sizes. A real shovel also bends and has play.
- All error ranges and the daily change of friction are assumptions. The counts belong to them, not to real fleets.
- **The margins are small:** number 4 passes by two shovels with rough and by four with good data. A new draw could move each count by about ten shovels.
  *[Audit note 2026-12-28, findings 1 and 2: a "yes" at 374 is firm all the same, because 372 already contains the safety margin (90 % would be 360). A "no" just below 372 is not firm.]*
- The fit is told how large the errors of the known sizes usually are. On a real machine this must be guessed.
- In the Simscape runs the machine is the same on both days, so they say nothing about the use of the daily check. The full dipper weighs 35 t there and 30 t in the random shovels.
- The digging motion is smooth, the swing of the house is left out, and the position of the dipper is taken as exact.
- The limits of the motor signals test stay: inner motor values are invented, electric power must be right down to 1 Hz.
- The same author wrote model, test and checks. No claim of something new: calibrating with an empty run and a known weight is standard for robot arms and has been done on a rope shovel (Rasuli, 2012 and 2014).

## 10. Files

- `test_plan.md`, `locked_files_md5.txt`, `design/`: plan, locked files, calculation, trials and predictions. `run_record.md`: what ran when.
- `results/`: the two outputs with their logs, and the figures. `comparison_output.txt`, `separate_check_output.txt`, `code_check_output.txt`, `self_test_output.txt`: checks.
- Locked, looked at only: `look_at_checks.py`. Committed with the lock, but not one of the locked files: `draw_results.py`. Written after the answers were known: `look_at_failing_shovels.py`.
- The saved Simscape runs: six in `M2/experiments/10_known_weight_test/results`, two of the wear test in the project folder (checksums in `compare_with_predictions.py`).
