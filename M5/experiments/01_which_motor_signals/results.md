# Which motor signals are enough: results

**Question.** What must be measured on the hoist and crowd motors, so that the digging force can be read from them?

**Answers by the rule fixed before the run**

| What is recorded for hoist and crowd | Shovels that pass, of 400 (needed: 372) | Largest error in the four Simulink runs (limit: 10 %) | Answer |
| --- | --- | --- | --- |
| Current of one motor cable (what we recorded in October) | 8 | 39.9 % | **not enough** |
| The same, push or pull known | 19 | 36.7 % | **not enough** |
| Torque value of the drive | 244 | 24.2 % | **not enough** |
| Torque value, corrected afterwards for heat | 362 | 6.2 % | **not enough**, close to the limit |
| Currents and voltages | 381 | 5.5 % | **enough** |
| Torque value of a drive that corrects for heat | 388 | 3.8 % | **enough** |

*[Audit note 2026-12-24, findings 1 to 4: "Currents and voltages" means the electric power of the motor, with the angle between current and voltage right to about 1 degree and sensors that work down to
1 Hz. "Torque value of the drive: not enough" holds for a drive that does not know the heat of the motor. "Corrected afterwards" fails almost only in shovels whose drive runs above its rated speed
(33 of 38), because the calculation has to guess the field current there.]*

"Enough" is about the motor part only. **When the small errors of the shovel model are added, no way reaches 372:** at best 349 of 400 shovels
stay below 10 %. Section 3 shows this.

**What must be known besides the signals:** the heat of the rotor, the loss in the gears, and clocks that are clearly less than 0.3 s apart (0.1 s is good enough). The gear
ratio, the drum radius, the number of rope parts and the factor of the current sensor can be found from a few minutes with an empty dipper.
*[Audit note 2026-12-24, finding 9: the heat of the rotor must be known only if the torque value of the drive is used. Currents and voltages do without it.]*

**Status since 24 December 2026, 13:10 UTC: Audited with limits. Quote only what section 5 of the audit allows (`M5/audit/which_motor_signals_audit_2026-12-24/AUDIT.md`).** The corrections are
dated notes in italics; nothing was deleted, and no locked file was changed.

Status before the audit: Recorded. Plan: `test_plan.md`, approved on 24 Dec 2026, locked and on
GitHub (commit `701ceb3`) before the first calculation. Everything ran once (`run_record.md`). Judged by the locked script
`compare_with_predictions.py`; its full output is `comparison_output.txt`.

This is a simulation. The inner values of the motor are invented; only its nameplate is real.

## 1. Did the model and the code work?

All 49 checks pass, so the results may be read.

| Check | Limit | Worst case |
| --- | --- | --- |
| Numbers in the Simulink model are those of the plan | equal | equal, 16 of 16 motors |
| The motor got the force and speed of the saved shovel run | 1e-9 of the rated value | 8e-15 |
| Simulink against Python: current, voltage, torque | 0.005 of the rated value | 1e-5 |
| Random shovels: different, all numbers finite | 400 | 400 |

![The Simulink model: hoist and crowd motor, each without and with heat correction](results/figure_4_the_simulink_model.png)

## 2. Which signals are enough

![Shovels that pass for the six ways to measure](results/figure_1_which_signals_are_enough.png)

Load error that the motor signals add, in % of the largest digging force:

| Way | Random shovels: pass (95 % interval) | Middle shovel | 90 % of the shovels below | Digging, cold | Digging, hot | Empty, cold | Empty, hot |
| --- | --- | --- | --- | --- | --- | --- | --- |
| One cable | 8 (1 to 4 %) | 25.0 | 43.8 | 39.9 | 27.7 | 34.3 | 32.4 |
| One cable, push or pull known | 19 (3 to 7 %) | 19.8 | 35.1 | 36.7 | 22.6 | 23.4 | 20.4 |
| Torque value of the drive | 244 (56 to 66 %) | 8.1 | 19.5 | 24.2 | 8.0 | 8.5 | 11.2 |
| Torque value, corrected afterwards | 362 (87 to 93 %) | 3.7 | 9.5 | 6.2 | 4.0 | 1.9 | 1.8 |
| Currents and voltages | 381 (93 to 97 %) | 3.7 | 7.8 | 4.6 | 5.5 | 3.6 | 3.4 |
| Torque value, drive corrects for heat | 388 (95 to 98 %) | 3.5 | 7.0 | 3.1 | 2.9 | 3.8 | 3.8 |

![The digging force read from three motor signals](results/figure_3_digging_force_read_from_the_motor.png)

- **One cable shows false digging.** In the middle of the run nothing touches the dipper, but the reading climbs to several hundred kN. A part of the
  current only makes the magnetic field, and one cable does not show if the crowd motor pushes or pulls.
- **The torque value of the drive depends on the heat of the motor.** With a cold motor, a drive that does not know the temperature reads about 500 kN
  instead of 400 kN.
- **The hoist motor decides.** With the hoist signal alone in error, the torque value passes in 262 shovels; with the crowd signal alone in error, in 397.
- Correcting afterwards fails narrowly: it needs 372 and gets 362. It passes the limit in all four Simulink runs, but the rule asks for both.
  *[Audit note 2026-12-24, finding 2: 33 of the 38 failing shovels have a drive above its rated speed. The drive should record its field current too.]*

## 3. The shovel model adds its own error

The rule judges the motor part, with a shovel model that is right. A real model has small errors too.

| Way | Motor part only | With small errors of the shovel model |
| --- | --- | --- |
| Currents and voltages | 381 | 333 (79 to 87 %) |
| Torque value, drive corrects for heat | 388 | 349 (84 to 90 %) |
| Exact drive forces, no motor error at all | 400 | 381 (93 to 97 %) |

So good motor signals are necessary, but they do not finish the job. A total error below 10 % in nine of ten shovels also needs a better
shovel model, for example a calibration.

## 4. What a missing piece of data costs

Here the torque value of the drive is right, and one thing at a time is missing.

![What must be known besides a right torque value](results/figure_2_what_a_missing_piece_of_data_costs.png)

| Missing or wrong | Pass | After a calibration with the empty dipper | Answer |
| --- | --- | --- | --- |
| Gear ratio, drum radius, rope parts or pole number | 20 | 400 | useful, the empty dipper repairs it |
| Temperature of the rotor | 250 | 120 | **must** |
| Inertia of motor and gears | 375 | 324 | not needed, but very close; see below |
| Loss in the gears | 309 | 343 | **must** |
| Clocks 0.1 s apart | 400 | 400 | good enough |
| Clocks 0.3 s apart | 196 | 195 | **too far apart** |
| Only 1 reading per second, held | 51 | 51 | **too few** |
| Only 1 reading per second, joined by straight lines | 400 | 400 | good enough for this smooth motion |
| Factor of the current sensor, 18 % low | 0 | 400 | useful, the empty dipper repairs it |

- **The empty dipper repairs a wrong factor, nothing else.** If the temperature or the inertia is unknown, the same calibration makes the load reading worse.
- *[Audit note 2026-12-24, finding 9: "temperature of the rotor: must" belongs to the ways that use the torque value.]*
- **Inertia passes by three shovels.** Ask for it anyway: without it the calibration with the empty dipper is not safe.

## 5. The October recordings, looked at only

`look_at_october_recordings.py`, hoist motor, 9 October, 294 s. No force is read from them.

- **Level: fits.** The lowest current is 0.38 of the current in heavy pulls; the model assumes 0.30 to 0.50 of the rated current. We do not know if a heavy
  pull is the rated load, so this is weak evidence.
- **Highest frequency: fits the random shovels.** 38.5 Hz under heavy pull is 1.52 times the rated frequency; the random shovels reach 1.58. The four Simulink
  runs only reach 0.96, so they never test the fast range where the field gets weaker.
- **Falling current above 25 Hz: fits in direction, not in size.** At 30 to 35 Hz the recorded lowest current is 0.45 of its level at slow turning, the model
  says 0.78. The real drive weakens the field more than our model does. The reason is open; magnetic saturation, which the model leaves out, may be a part of it.

What it means: these recordings are one cable of one motor. By this test they cannot give the digging force, also not with a better calculation.

## 6. Against the predictions

All 30 rows of predictions hold. This is no surprise: the author had seen twenty trial draws before the lock. Two passing counts are at the low end of
their range: 381 (378 to 398) and 388 (388 to 400).

## 7. Checked with separate code

`separate_check.py` was written separately and locked before the run. Same random numbers, motor and readings written again, no measuring noise, all 400 shovels:
8, 19, 244, 362, 381, 388 shovels pass in the main calculation; 5, 14, 249, 364, 383, 389 in the separate one. The middle errors agree within 0.7 % of the largest
digging force. All six answers stay the same.

## 8. What to ask for

In this order. The first three decide.

1. From the drives of hoist and crowd: torque value, speed, current and voltage, ten or more readings per second, during digging cycles.
2. Does each motor have a temperature sensor, and does the drive use it to correct the torque value? The hoist motor matters most.
3. One clock for all signals, less than 0.1 s apart, also with the position of the dipper.
4. The settings file of the drives, with the motor data in it.
5. Five minutes of hoisting and crowding with an empty dipper, recorded in the same way.
6. Gear ratio, loss in the gears, inertia, drum radius, number of rope parts.
7. For the October recordings: which cable, and how many of the parallel cables went through each sensor.

If the drive does not correct for heat, currents and voltages are the way out: they also pass, without a temperature sensor.

*[Audit note 2026-12-24, findings 1, 2, 3 and 5. Ask also for: the electric power of each motor (`r0082` in a Siemens SINAMICS drive); the two parts of the motor current, along and across the
field; the setting that corrects for heat (`p0620`) and the temperature sensor it uses; all values as they are, not the smoothed display values (`r0080` for the torque). Sizes of current and voltage alone,
ten times per second, are not enough. The number names come from the manual of the G130, a drive of the same family.]*

## 9. Limits

- Simulation only. It says what to measure, not how good the reading on a real WK-20 will be.
- The motors follow the shovel and do not act back on it. The two hoist motors share the load equally.
- Switching of the drive, iron losses, magnetic saturation and shocks are left out. Section 5 shows that the real field behaves differently above 25 Hz.
- Below 1 Hz currents and voltages cannot give the torque. The calculation bridges such gaps with a straight line. A dipper that is stuck under full load for a
  longer time would not be read rightly this way.
- The digging motion is smooth. Real digging has fast changes, so ten readings per second is the least, not a safe number. For the same reason "one reading per
  second with straight lines" must not be used as advice.
- Resistance range (80 to 120 %), errors of the known values and noise are assumptions. The passing counts belong to our ranges, not to real fleets.
- The same author wrote the models and the checks. No claim of something new without a wider literature search: payload has been read from the drive
  signals of a working rope shovel before (2016).
- *[Audit note 2026-12-24, findings 7, 10, 12 to 14: all errors in the Simulink runs had the same sign; other choices change no answer. 10 % of the largest digging force is about 12.5 % of the average
  (RMS) force. Magnetic saturation can change the size and the direction of the heat error. That heat spoils the torque value is known and measured (Nguyen Phuc et al. 2019), and motor signals of shovels have been
  used before (Patnayak et al. 2005, Slob 2007, Chavez Peralta et al. 2026).]*

## 10. Files

- `test_plan.md`, `locked_files_md5.txt`, `design/`: plan, locked files, calculation and predictions. `run_record.md`: what ran when.
- `comparison_output.txt`: judged by the locked script. `separate_check_output.txt`: the separate check.
- `results/`: logs, random shovels, figures. Model: `M5/model/motor_and_drive.slx`, built by `M5/scripts/which_motor_signals/`.
- **Raw data, 67 MB, not on GitHub because of its size limits:** the four run files are kept in the project folder, "M5 - Which motor signals are enough".
  `results/raw_files_md5.txt` has their checksums. Put them into `results/` to run the scripts again. The two saved shovel runs belong to
  `M2/experiments/11_load_or_machine_condition`.
- Written after the lock: `draw_results.py`, `look_at_october_recordings.py`. The older motor work of M5 was not used or changed.
