# Test plan: which calibration does the shovel model need?

Approved on 27 December 2026, 14:41 UTC. The start number of the random draw is that minute: **202612271441**. This file is the approved plan
together with what was fixed while the scripts were written (section 8). Everything here is locked before the first calculation of the test.

## 1. Goal

Find the simplest calibration after which the digging force can be read within 10 %.

**Why.** In the motor signals test (`M5/experiments/01_which_motor_signals`) even the best motor signals were not enough once the shovel model had small errors: 333 and
349 of 400 shovels passed, 372 were needed.

## 2. Calibrations that are compared

Each is about five minutes of slow hoisting and crowding with nothing touching the ground. Least work first.

| Calibration | What the shovel does | What is corrected |
|---|---|---|
| 1. None | nothing | nothing |
| 2. Empty dipper, simple | 6 motions of 48 s, empty | one factor for each drive |
| 3. Empty dipper, full | the same | all sizes, only the dipper mass is kept |
| 4. Steel weight | 3 motions empty, 3 with 8.4 t | all sizes |
| 5. Full dipper | 3 motions empty, 3 with 30 t, weighed on the truck scale | all sizes |
| 6. Full dipper and a daily check | the same once, and 2 motions with the empty dipper on the day of digging | all sizes once, the two gear losses every day |

Number 5 is calculated a second time with the simple textbook model (no pinion radius, no offsets, the rope ends at the centre of the sheave). It is looked at, it is not in the list.

**The fit** (`design/calibration.py`). The measured drive forces are compared with the calculated ones, 480 values per motion and drive. Every size starts at the value we
know and is held there with its uncertainty, so it moves only as far as the data ask for it. With a known mass, its place and its weighing error are fitted too.

## 3. What is calculated

**Random shovels in Python**, `design/random_shovels_calibrated.py`. 400 new shovels, each with its own sizes, motors, motions and digging load (200 to 600 kN at the most). Shovels,
motions, loads and motors are drawn with the code of the earlier tests, not edited. The two motor signals are those that were enough in the motor test: electric power, and the
torque value of a drive that corrects for heat.

| What we know wrongly (one standard deviation) | Good machine data | Rough machine data |
|---|---|---|
| Sheave radius; pinion radius; length of the boom; place of the bail | 2 cm; 1 cm; 5 cm; 3 cm along and 5 cm above the handle | the same |
| Place of the mass centre; angle of the boom | 5 cm in both directions; 0.005 rad | the same |
| Mass of handle and dipper | 3 % | 15 % |
| Its inertia; inertia of the two drives | 10 % | 30 %; 50 % |
| Gear losses | 20 % | 50 % |
| Gear factor of each drive | 1 % | 1 %, and wrong by up to 43 % (evenly spread) |
| Known mass: steel weight; full dipper | 1 %, place 0.2 m; 3 %, place 0.5 m | the same |

Between the day of the calibration and the day of digging: friction and gear losses change by 10 %, the resistance of the motors is anywhere between 80 and 120 %, and the tilt of
the house is known to 0.1 degrees each time.

**What goes wrong.** The same 400 shovels again, one thing changed, with good and with rough data: the house is tilted by about 1 degree and nobody measures it; the friction changes by
20 % from day to day; the distances on the machine are measured twice as badly.

**The Simscape shovel**, `design/simscape_shovel.py`. No new MATLAB run. The audited model with a rope that stretches, which the calibration does not know.

| Used for | Saved run |
|---|---|
| Empty dipper | known-weight test, "with drives" 1, 3, 6 |
| Steel weight, 8.4 t | known-weight test, "with drives" 2, 4 |
| Full dipper, 35 t | known-weight test, "with drives" 5 |
| Daily check, empty | wear test, run 1 |
| Digging, 400 kN at the most | wear test, run 8 |

The motors are those of the motor signals test, solved step by step in Python. Everything we know is wrong by one standard deviation **upwards**, as in that test. Four cases: motors cold (80 %) or
hot (120 %) at the calibration, and cold or hot while digging.

## 4. What is judged

The **whole** error of the digging force: motor signals, shovel model, and changes between the two days. RMS over the digging time (force above 10 % of its largest value), in % of the
largest digging force.

## 5. The rule, fixed before the run

**A calibration is enough** if all three points hold:

1. In at least **372 of 400** random shovels the error is at most 10 % (lower end of the 95 % interval at 90 %).
2. Point 1 holds for **both** motor signals.
3. The Simscape shovel stays within 10 % in all four cases, with both motor signals.

**The answer** is the first calibration in the list that is enough, once for good and once for rough machine data, or "none". If points 1 and 2 hold and point 3 fails, the
calibration is "not settled".

**What must be controlled:** tilt, friction or distances, if the calibration of the answer falls below 372 of 400 because of it.

A shovel whose calculation fails counts as not passed. Every case is reported, also the ones that fail. No limit is changed after the run.

## 6. Predictions

Made from 440 trial shovels (start numbers 41 and 42) and the Python solution of the eight Simscape runs: `design/predictions.json`. Ranges: the share of the trial shovels plus and minus
three standard deviations. In brackets the error of the middle shovel. The author has seen these trials, so the outcome will not be a surprise; the test shows if they hold.

| Good machine data | Electric power: shovels that pass, of 400 | Torque value, drive corrects for heat | Simscape shovel, four cases, both signals | Expected |
|---|---|---|---|---|
| 1. none | 310 to 370 (5.3 %) | 320 to 377 (5.6 %) | 2.6 to 4.6 % | not enough |
| 2. empty dipper, simple | 359 to 398 (4.8 %) | 338 to 387 (5.3 %) | 3.1 to 4.2 % | not enough |
| 3. empty dipper, full | 370 to 400 (4.2 %) | 359 to 398 (4.3 %) | 1.9 to 5.7 % | too close to say, more likely enough |
| 4. steel weight | 372 to 400 (3.7 %) | 383 to 400 (3.5 %) | 2.0 to 5.9 % | enough |
| 5. full dipper | 374 to 400 (3.7 %) | 384 to 400 (3.3 %) | 2.2 to 5.9 % | enough |
| 6. full dipper and a daily check | 383 to 400 (2.9 %) | 395 to 400 (2.9 %) | 2.1 to 5.1 % | enough |
| Number 5, textbook model | 368 to 400 (4.4 %) | 384 to 400 (3.9 %) | 2.9 to 4.6 % | - |

| Rough machine data | Electric power: shovels that pass, of 400 | Torque value, drive corrects for heat | Simscape shovel, four cases, both signals | Expected |
|---|---|---|---|---|
| 1. none | 0 to 36 (38.6 %) | 0 to 33 (38.9 %) | 18.4 to 20.8 % | not enough |
| 2. empty dipper, simple | 70 to 145 (14.4 %) | 75 to 151 (14.6 %) | 13.0 to 14.2 % | not enough |
| 3. empty dipper, full | 161 to 245 (9.8 %) | 167 to 251 (9.6 %) | 9.2 to 15.2 % | not enough |
| 4. steel weight | 374 to 400 (4.0 %) | 383 to 400 (3.7 %) | 2.6 to 6.1 % | enough |
| 5. full dipper | 364 to 400 (4.4 %) | 381 to 400 (3.8 %) | 3.9 to 6.5 % | enough |
| 6. full dipper and a daily check | 377 to 400 (3.7 %) | 390 to 400 (3.3 %) | 3.4 to 5.7 % | enough |
| Number 5, textbook model | 362 to 399 (5.0 %) | 378 to 400 (4.6 %) | 2.7 to 4.3 % | - |

**Expected answer:** number 3 with good data, but this is close to the limit and can also become number 4. Number 4 with rough data.

What goes wrong, weaker of the two motor signals (shovels that pass):

| | Good data, number 3 | Good data, number 4 | Rough data, number 4 | Rough data, number 6 |
|---|---|---|---|---|
| House tilted by 1 degree | 304 to 366 | 335 to 386 | 326 to 380 | 336 to 386 |
| Friction changes by 20 % | 314 to 372 | 337 to 387 | 333 to 384 | 375 to 400 |
| Distances measured twice as badly | 359 to 398 | 371 to 400 | 368 to 400 | 375 to 400 |

Expected: the tilt must be controlled. The friction must be controlled too, and the daily check does it. The distances are not critical.

In the Simscape cases an error counts as predicted within 1 % of the largest digging force.

A missed prediction is reported and changes no answer.

## 7. Checks before any result is read

1. Every locked file has its MD5 in `locked_files_md5.txt`, and the eight saved runs have the known MD5.
2. 400 different shovels; calculations that fail are counted; the counts are made again from the saved errors.
3. All 112 errors of the Simscape shovel are there.

`compare_with_predictions.py` makes these checks and gives the answers. Its self-test must pass. `code_check.py` tested the new equations before the lock.
Afterwards `separate_check.py` calculates the good and the rough case and the Simscape shovel again with separately written equations and a standard solver. On eight trial shovels
the two differed by less than 0.07 % of the largest digging force in 95 of 100 readings.

**Looked at only, without a rule:** what could be checked on a real machine after a calibration (`results/*.npz`): the force that is left over with an empty dipper, and the reading of a second
weight of 15 t; and 16 other patterns of errors up and down for the Simscape shovel.

## 8. What was fixed while the scripts were written, before the lock

- **One set of 400 shovels for everything.** Every calibration and every case sees the same shovels, motions and noise. In the first trial the cases had shovels of their own.
- **"Distances twice as bad" means the distances only.** In the first trial the shares of good data were doubled too. The numbers in the approved plan are for rough data and are not touched by this.
- **What goes wrong is also calculated for good data.** The approved plan showed it for rough data.
- **The fit now runs until it no longer improves.** The first version stopped a little early, mostly with the textbook model. The separate check found this. In 40 trial shovels no count changed by more than 2.
- **Simscape shovel:** the plan says "wrong by one standard deviation" without a direction. All errors upwards is the convention of the motor signals test. Four heat cases instead of two.
- **The lock is a commit and a copy with checksums in the project folder.** It goes on GitHub only after a separate yes, so this time the lock is not public before the run.
- Goal, calibrations, rule, limits, number of shovels and start number are as approved.

## 9. Limits

- It is a simulation. It tells us which calibration to do, not how good a real WK-20 will be.
- The random shovels and the model have the same parts, only with other sizes. A real shovel also bends and has play. Only the Simscape part has something the model does not know, the stretch of the rope.
- In the Simscape runs the machine is the same on both days, so the daily check can only show there that it does no harm.
- The daily change of friction (10 %) and all error ranges are assumptions. We have no field numbers for them.
- The fit is told how large the errors of the known sizes usually are. On a real machine we would have to guess this.
- The digging motion is smooth, the swing of the house is left out, and the positions of the dipper are taken as exact.
- The same author wrote the model and the checks.
- No claim of something new. Calibrating with an empty run and a known weight is standard for robot arms and has been done on a rope shovel (Rasuli, 2012 and 2014).
