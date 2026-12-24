# Test plan: which motor signals are enough to read the digging force?

Approved on 24 December 2026, 08:48 UTC. The start number of the random draw is that minute: **202612240848**. This file is the approved plan
together with what was fixed while the scripts were written (section 8). Everything here is locked before the first calculation of the test.

## 1. Goal

Find out what must be measured on the hoist and crowd motors, so that the digging force can be read from them. The end product is a ranked list of
data to ask for.

**Why.** The October recordings hold the current of one motor cable. Current is not force: a part of it only makes the magnetic field, and this part
changes with the heat of the motor. One cable also does not show if the crowd motor pushes or pulls.

## 2. Ways to measure that are compared

| Way | What is recorded for hoist and crowd |
|---|---|
| 1. One cable | current of one motor cable, no direction |
| 2. One cable, push or pull known | the same, and the direction of the crowd force from somewhere else |
| 3. Torque value of the drive | the torque the drive calculates; the drive does not correct for heat |
| 4. Torque value, corrected afterwards for heat | the same, a measured rotor temperature, and the settings of the drive |
| 5. Currents and voltages | current and voltage of the motor cables |
| 6. Torque value of a drive that corrects for heat | the torque the drive calculates with a temperature sensor in the motor |

The speed is known in all ways. Way 6 was added while the scripts were written (section 8).

## 3. What is calculated

**Random shovels in Python.** 400 new shovels, each with its own size, motion, digging force (200 to 600 kN) and its own motors. The shovels, motions
and loads are those of `M2/experiments/11_load_or_machine_condition` (not edited). Script: `design/random_shovels_with_motors.py`.

| Motor value (random) | Range | Basis |
|---|---|---|
| Part of the current that makes the field | 30 to 50 % | two data sheets of 600 hp motors show 30 and 44 % |
| Slip at rated load | 0.6 to 1.5 % | the same data sheets, 0.6 and 0.83 % |
| Stator resistance, leakage | 0.8 to 2 %, 15 to 25 % | assumed, usual for this size |
| Resistance of rotor and stator against the value in the drive | 80 to 120 % | assumed, about 50 degrees C for copper |
| Force at rated torque, hoist and crowd | 1,000 to 1,430 kN, 550 to 750 kN | 2 x 600 kW and 350 kW with the gear data we have |

| What we know wrongly (one standard deviation) | |
|---|---|
| Part of the current that makes the field (data sheet) | 3 % |
| Gear ratio, drum and pinion together | 1 % |
| Factor of the current sensor, of the voltage sensor | 1 %, 0.5 % |
| Torque value of the drive | 1 % |
| Rotor temperature, as a resistance | 3 % |
| Noise of one cable (500 readings per second), of the other ways (10 per second) | 1 % of the rated current, 0.5 % of the rated torque |

**Four runs in Simulink.** Model `M5/model/motor_and_drive.slx`: hoist and crowd motor, each on a drive without and on a drive with heat correction.
The motors follow two saved runs of the audited rope and rack shovel and do not act back on it. One invented motor that fits the nameplate.

| Run | Shovel | Resistance of the motor |
|---|---|---|
| 1 digging_cold | run 8 of the wear test, digging, 400 kN at the most | 80 % |
| 2 digging_hot | the same | 120 % |
| 3 empty_cold | run 1 of the wear test, empty dipper | 80 % |
| 4 empty_hot | the same | 120 % |

In these four runs every value we know is wrong by one standard deviation upwards.

**October recordings, looked at only.** Does the level of the current and the highest frequency fit the model? No force is read from them.

**What a missing piece of data costs.** In the same 400 shovels one thing at a time is missing, the torque value of the drive being right otherwise:
gear ratio, drum radius, rope parts or pole number (wrong by up to 43 %); rotor temperature; inertia of motor and gears (up to a factor of 2); loss in
the gears (3 to 12 %, unknown); clocks 0.1 or 0.3 s apart; only one reading per second; a current sensor that reads 18 % low. Each case is also
calculated after a calibration with the empty dipper: one factor for each drive from 48 s of motion.

## 4. What is judged

The **motor part** of the load error: the forces read from the motor signals go through a shovel model that is right, and the difference from the true
digging force is taken as RMS over the digging time (force above 10 % of its largest value), in % of the largest digging force. In the empty runs it is
taken over the whole 48 s, in % of the same 400 kN. The error with a shovel model that has small errors is reported next to it.

## 5. The rule, fixed before the run

**A way to measure is enough** if both points hold:

1. In at least 90 % of the random shovels the motor part is at most 10 % of the largest digging force. The lower end of the 95 % interval counts, so at
   least **372 of 400** shovels must pass.
2. In **each of the four** Simulink runs the same error is at most 10 %, and it agrees with the Python prediction within 2 % of the largest digging force.

A way that fails point 1 is **not enough**. If it passes point 1 and fails point 2, it is **not settled**.

**A piece of data is a must** if fewer than 372 of 400 shovels pass without it, even after the calibration with the empty dipper. If the empty dipper
repairs it, it is useful, not a must.

Every case is reported, also the ones that fail. No limit is changed after the run.

## 6. Predictions

Made from twenty trial draws (start numbers 1 to 20) and the Python solution of the four runs: `design/predictions.json`. Ranges are the mean of the
trials plus and minus three standard deviations. The author has seen these trials, so the outcome will not be a surprise; the test shows if they hold.

| Way | Shovels that pass, of 400 | Middle shovel | 90 % of the shovels below | Simulink runs 1, 2, 3, 4 | Expected answer |
|---|---|---|---|---|---|
| 1. One cable | 0 to 15 | 23.8 % | 41.9 % | 39.9, 27.7, 34.3, 32.4 % | not enough |
| 2. One cable, push or pull known | 7 to 28 | 19.8 % | 33.7 % | 36.7, 22.6, 23.4, 20.4 % | not enough |
| 3. Torque value of the drive | 191 to 267 | 8.8 % | 20.3 % | 24.2, 8.0, 8.5, 11.2 % | not enough |
| 4. Torque value, corrected afterwards for heat | 344 to 389 | 3.8 % | 9.2 % | 6.2, 4.0, 1.9, 1.8 % | too close to say, more likely not enough |
| 5. Currents and voltages | 378 to 398 | 3.6 % | 6.7 % | 4.6, 5.5, 3.6, 3.4 % | enough |
| 6. Torque value of a drive that corrects for heat | 388 to 400 | 3.4 % | 6.7 % | 3.1, 2.9, 3.8, 3.8 % | enough |

With a shovel model that has small errors, and the true drive forces, 371 to 400 shovels pass (middle 3.5 %).

| Missing | Shovels that pass | Middle | After the empty dipper | Middle | Expected answer |
|---|---|---|---|---|---|
| Nothing missing | 397 to 400 | 1.5 % | 397 to 400 | 1.5 % | - |
| Gear ratio, drum radius, rope parts or pole number | 13 to 40 | 33.6 % | 397 to 400 | 1.6 % | useful, repaired by the empty dipper |
| Temperature of the rotor | 193 to 274 | 8.6 % | 88 to 156 | 14.2 % | must |
| Inertia of motor and gears | 358 to 384 | 2.9 % | 315 to 357 | 3.8 % | too close to say |
| Loss in the gears | 290 to 335 | 6.0 % | 340 to 370 | 5.0 % | must |
| Clocks 0.1 s apart | 397 to 400 | 3.9 % | 397 to 400 | 3.9 % | not needed |
| Clocks 0.3 s apart | 161 to 231 | 10.0 % | 162 to 231 | 10.0 % | must |
| Only 1 reading per second, held | 27 to 69 | 16.8 % | 28 to 69 | 16.8 % | must |
| Only 1 reading per second, straight lines | 396 to 400 | 3.1 % | 396 to 400 | 3.2 % | not needed |
| Factor of the current sensor, 18 % low | 0 to 3 | 27.9 % | 397 to 400 | 1.9 % | useful, repaired by the empty dipper |

In the four runs a load error counts as predicted within 0.5 %. A missed prediction is reported and changes no answer.

## 7. Checks before any result is read

1. Every locked file has its MD5 in `locked_files_md5.txt`; the repository is clean; the two saved shovel runs have the known MD5.
2. The numbers in the Simulink model are those of the Python scripts.
3. The motors got the force and speed of the saved shovel run (difference below 1e-9 of the rated value).
4. Currents, voltages and torques of Simulink and Python differ by at most 0.005 of the rated value at every sample. The two are written differently:
   Simulink in the frame of the standing coils, Python in the turning frame of the drive.
5. 400 different shovels, all numbers finite.

`compare_with_predictions.py` makes these checks and gives the answers. Its self-test must pass and must catch five planted mistakes.
Afterwards the errors of the random shovels are calculated again with separately written code, `separate_check.py`. On the trial draw it agrees: middle
values within 0.7 % of the largest digging force for every way, and 367, 385 and 395 shovels pass for ways 4, 5 and 6 against 365, 385 and 394.

## 8. What was fixed while the scripts were written, before the lock

- **The slow magnetic field is included.** The rotor field needs one to two seconds to follow a change. The first trial left this out. With it, way 4
  gets worse, from "clearly enough" to close to the limit.
- **Way 6 was added.** The approved plan had one way with "rotor temperature known". This can mean two things: we correct the torque value afterwards
  (way 4, as in the first trial), or the drive corrects itself (way 6). They give different answers, so both are judged by the same rule.
- **Two more cases for missing data:** clocks 0.1 s apart, and one reading per second joined by straight lines.
- **Place of the Simulink runs:** MATLAB on the laptop instead of MATLAB Online, so that the files are saved on the laptop at once.
- Goal, limits, number of shovels, start number and the four runs are as approved.

## 9. Limits

- It is a simulation. It tells us what to measure, not how good a real WK-20 is.
- The motors follow the shovel and do not act back on it. The inner values of the motor are invented.
- The two hoist motors share the load equally. Switching of the drive, iron losses, magnetic saturation and shocks are left out.
- In the random shovels the current control is taken as immediate and the speed control as perfect. The four runs contain both.
- The positions of the dipper are taken as exact. Their noise was studied in the sensor comparison test of milestone 4.
- The digging motion is smooth. Real digging has fast changes; ten readings per second is the least, not a safe number.
- Payload has been read from the drive signals of a working rope shovel before (2016). No claim of something new without a wider search.
- The same author wrote the models and the checks.
