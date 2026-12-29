# Test plan: can the digging force still be read when the motors really drive the shovel?

Approved by Suhail on 28 December 2026, 16:26 UTC. The start number of the random draw is that minute: **202612281626**. This file is the approved plan
(https://claude.ai/artifact/83bZfLihVEXQHrxe7GV9ER) together with what was fixed while the scripts were written. Everything here is locked before the first calculation of the test. Suhail allowed the scripts on public GitHub on 29 December 2026, 06:21 UTC.

## 1. Goal

Close Milestone 5, the link from the digging force to the motors, with one answer: **which motor signals still give the digging force when the motors really drive the shovel, reach their limit, get hot, and the dipper gets
stuck in hard ground?** Before, the motors only followed a motion that was given (`M5/experiments/01_which_motor_signals`, `M5/experiments/02_which_calibration`, `M4/experiments/sensor_and_filter_choice`).

**Already settled by audited tests, not repeated here:** the calibration (a known weight of 8.4 t of steel), the sensors (speeds and forces of the hoist and crowd motors alone) and the filter (the average that waits half a second).

## 2. What is new

**The motors drive the shovel** (`design/motor_driven_shovel.py`). A speed control asks each motor for a torque; the operator's wish is a random motion, and the operator corrects what lags behind. The drive gives the torque up to a limit
(1.25 to 1.5 times the rated torque, and never more than 85 to 100 % of the largest hoist force of a WK-20, 50 to 100 % for the crowd) and above the rated speed up to a power limit. The magnetic field needs time, the rotor resistance is 0.8 to 1.2
times the one that the drive uses. The motor pulls the rope, the rope stretches, and the dipper moves only as far as the ground lets it.

**The ground pushes back.** The force points against the motion of the tooth. It grows with the speed of the tooth up to the strength of the ground at that moment (71 % of it at the "yield speed").

| Ground | Yield speed | Strength |
|---|---|---|
| Smooth ground | 0.04 m/s | strokes of 200 to 600 kN with six hits, as in the sensor and filter test |
| Hard spots | 0.1 to 0.4 m/s | the same, and eight hard spots of 0.8 to 1.6 MN, each 3 to 8 s long; they may overlap. During the strokes the operator pushes the crowd out, for 80 to 100 % of the way to 9.1 m |
| Stuck for 10 seconds (looked at only) | 0.04 m/s | the same, and one spot of 3 MN for 10 s |

**Four ways to read the drive forces are judged**, each with its own calibration by the known weight:

| Way | What the drive must record | Heat of the rotor |
|---|---|---|
| Electric power | power, current, speed | not needed |
| Plain torque value | torque value | not corrected |
| Torque value of a drive that corrects for heat | torque value | the drive measures it (error 3 %) |
| Torque value and power together | torque value, field current, power, current, speed | worked out from the signals: the heat with which the torque value and the power of the same motor agree best |

**Looked at only:** exact motor forces (what the rest of the chain costs), and the last way when its field curve is wrong.

## 3. What is calculated

1. **1,000 random shovels in Python**, one time, `design/many_shovels.py 202612281626 1000 results/shovels_<case>.npz "<ground>"`:
   `smooth` (smooth ground) and `hard` (hard spots), each with quiet and rough signals. These four cases are judged. The same 1,000 shovels dig on both grounds.
2. **What if, reported but not judged:** `smooth_october` and `hard_october`, motors whose field curve would fit the October recordings (0.2 x + 0.8 x^4), once known and once not known to the calculation; `stuck`, a dipper that is stuck for up to 10 s.
3. **59 of the shovels again in MATLAB Simscape**, one time: the first 59 (numbers 0 to 58) on ground with hard spots, not picked by hand. `matlab/run_motor_driven_shovels.m` runs the audited model `M2/model/rope_rack_shovel.slx`. In memory only, the
   content of the two drive blocks is replaced by the motor with its drive (`matlab/motor_and_drive.m`), the load by the ground (`matlab/ground_pushes_back.m`) and the wanted motion gets the push of the crowd (`matlab/what_the_operator_wants.m`).
   All 59 run with plain drives, which give the signals for three of the four ways. The drive that corrects for heat is the same calculation with another number for the resistance, but its shovel moves a little differently, so it needs
   runs of its own: the first 10 shovels. Ten runs that agree speak for 74 % of such shovels, 59 for 95 % (0.05^(1/n)).

Motions with a slack rope (pull below 5 kN) or with the handle outside its travel are drawn again, because the shovel model has no slack rope. In the last trial this was 5 % of the shovels on ground with hard spots, 12 % of the stuck ones and none on smooth ground. The number is reported.

## 4. How hard the simulated motors work

Chavez Peralta et al. (2026, Figures 12 and 14) show speed and torque of the motors of a working electric rope shovel. Read from the figures: at the torque limit (96 % of it or more) for 14 % (hoist) and 27 % (crowd) of all the time, longest about
4 and 10 s. The strength and number of hard spots, the yield speed, the push and the torque limit of the crowd were adjusted on trial shovels until the middle shovel came near: hoist about 24 %, crowd about 17 %, longest about 5 and 5 s.
**What does not fit:** the loaded crowd motor of the middle simulated shovel turns below 1 Hz for almost half of its loaded time; on the real shovel, whose crowd is hydraulic, it was 2 %. That makes the test harder for the electric power.

## 5. The rule

A shovel **passes** when the RMS error of its digging force, while it digs (force above 10 % of the largest one, 24 to 72 s), is at most **10 %** of its largest digging force. A shovel whose calculation fails has not passed.

Every way has four cases: smooth ground and hard spots, each with quiet and rough signals. **The worst of the four counts.**

| Shovels that pass, of 1,000 | Answer for this way |
|---|---|
| 919 or more | enough |
| 881 to 918 | undecided |
| 880 or fewer | not enough |

- **MATLAB check:** the error in MATLAB and in Python differs by at most **1 %** of the largest digging force, in every run (59 with plain drives, 10 with drives that correct for heat), with quiet and rough signals. Otherwise the answer for this way is not confirmed.
- **Real-shovel check:** with hard spots the middle shovel is at its torque limit for between half and double the share of time in the published record: hoist 7 to 28 %, crowd 13.5 to 54 %. If not, the results say so.
- No limit is changed after the runs. A run that stops for a technical reason (lost connection, sleeping laptop) is started again without any change.

## 6. Predictions

`design/predictions.json`: for every way and case the range of shovels that pass (share of 250 trial shovels plus and minus three standard deviations; `design/trial/trial_250_shovels.txt`, start number 89).

In words: the drive that corrects for heat is enough. The torque value and the power together are enough. The plain torque value is not enough. The electric power is not enough, because of the ground with hard spots, where the motors are often at their limit and
almost stand still. The approved plan expected the electric power near the limit; since then the ground became harder and the number of shovels that pass went down. MATLAB: the largest difference is below 0.1 %.

## 7. Checks

`judge_answers.py` reads no result before all of these pass: every locked file unchanged; 1,000 different shovels in each case, with the right start number and ground; the same shovels on both grounds; every error is a number; the shovels in MATLAB are the first 59 and the first 10,
and Python gives the same errors for them again; the machine checks in MATLAB pass in every run (rope path, rack, ground, energy balance, rope pull, travel of the handle; limits of the audited experiments, in `matlab/run_motor_driven_shovels.m`).

`draw_results.py` draws the figures from the saved files; it changes no answer. `check_with_separate_code.py` (1) solves the digging run with its motors again, with another form of the equations and another solver, for the first 40 shovels on ground with hard spots, and the first 20 on the two others; allowed: 0.05 % of the largest force (RMS);
(2) calculates every error of the four judged ways again, for all 1,000 shovels and for the MATLAB runs; allowed: 0.05 % for 99 % of the errors, and at most 2 shovels that pass more or fewer.
`code_check.py` and `judge_answers.py --self-test` were run before the lock (`code_check_output.txt`, `self_test_output.txt`). `matlab/check_functions.m` compares the MATLAB functions with Python; tried in Octave before the lock (`matlab/check_functions_output.txt`). `matlab/trial_shovels_for_matlab.mat` holds three trial shovels (start number 91) for the trial in MATLAB before the lock; they are not part of the test. Three plain runs and one with heat-correcting drives passed every machine check there, and the errors differed from Python by at most 0.004 % (`matlab/trial_comparison_output.txt`).

The Python part may be judged before the MATLAB runs are finished (`--without-matlab`). It is then not confirmed.

## 8. Limits

- A calculation in both programs. They follow the same physics and have the same author, so the MATLAB runs check the calculation, not the real WK-20.
- The inner values of the motors are drawn around the nameplate, because there is no data sheet. The ground and its hard spots are assumed. The real-shovel record comes from another machine, and its values are read from printed figures.
- Losses in the motor iron, voltage limit of the drive, play in the gears, bending of the handle, swing of the house and a slack rope are not included.
- The likely answer is known from the trials. The test makes it firm with new shovels.
- Finding the rotor heat from the electric power is known in motor control (for example Ray et al. 2024). Nothing here is claimed as new.

Used start numbers, never again: 81 to 91 (trials) and 202612281626 (this test).
