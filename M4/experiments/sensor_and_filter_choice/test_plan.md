# Test plan: which sensors and which filter for the digging force?

Approved on 28 December 2026, 07:07 UTC, with 59 MATLAB runs. The start number of the random draw is that minute: **202612280707**. This file is the approved plan
(https://claude.ai/artifact/RCrN9rqxjrHBz9QTSyb1Zn) together with what was fixed while the scripts were written. Everything here is locked before the first calculation of the test.

## 1. Goal

Close Milestone 4 with one answer: which sensors does the shovel need, and which filter turns their signals into the digging force? The observer of Milestone 3 is one of the candidates and can lose.

**Already settled by audited tests, not repeated here:** the motor signals (electric power, or the torque value of a drive that corrects for heat; `M5/experiments/01_which_motor_signals`),
the calibration (a known weight; `M5/experiments/02_which_calibration`), and that no filter is the best for every sensor (`M4/experiments/sensor_comparison_test`).

**Open:** digging forces of real size with sudden hits, a shovel model that is calibrated but not perfect, every filter at its own best setting, and a filter that may wait for later readings.

## 2. What is compared

**Sensors, least work first:** (1) motors only: the speed sensors on the hoist and crowd motors; (2) motors and a gyro: the same, and a tilt sensor with a gyro on the handle; (3) gyro and laser:
angle and length measured on the handle. A fourth set, motors only with the rope stretch corrected from the hoist force and a rope stiffness known to 30 %, is looked at only.

**Filters, simplest first.** All use the same momentum balance and differ only in the smoothing.

| Filter | What it is |
|---|---|
| Observer | first-order smoothing, as in Milestone 3 (there always at 20 rad/s) |
| Low-pass | second-order Butterworth |
| Kalman, steady load | Kalman filter with momentum and load |
| Kalman, steady slope | Kalman filter with momentum, load and its slope, as in the sensor comparison test |
| Average that waits | bell-shaped average over earlier and later readings, half length 0.47 s; the force comes half a second late |

**Settings** (`design/filter_settings.json`) are fixed: the one with which most of 500 trial shovels passed (`design/trial_500_shovels.txt`, start numbers 51 and 52). The average always waits half a second.

**Noise.** *Quiet:* data sheets (gyro 0.77 mrad/s, steps of the encoders, drive force 0.5 % of the rated force). *Rough:* scatter read from the record of a WK-35 (Hu et al. 2025, Figure 14): 2.2 mrad/s for the
handle, 1.4 mm/s for the crowd, 20 kN for the drive forces. Nobody has published the scatter of a hoist motor; it gets that of the handle, the worst case.

## 3. What is calculated

1. **1,000 random shovels in Python**, `design/many_shovels.py 202612280707 1000 results/random_shovels.npz`. Sizes, motors, errors of what we know and the calibration with a steel weight are drawn with the audited
   code of the calibration test (rough machine data). New: the digging run. The largest force is 200 to 600 kN, with six hits (10 to 50 % of the smooth part, edges of 0.05 to 0.5 s, 0.3 to 2 s long). 30 readings per
   second, judged from 24 to 72 s, one full period of the motion.
2. **59 of them again in MATLAB Simscape:** the first 59, numbers 0 to 58, not picked by hand. `matlab/run_random_shovels.m` runs the audited model `M2/model/rope_rack_shovel.slx` with the sizes, motion and digging force from
   `matlab/shovels_for_matlab.mat`. Two function blocks get another text, in memory only: the load is read from a table, and the motion may start at any point. The signals are then read by the same sensors, noise,
   motors, calibration and filters as in Python (`matlab/compare_matlab_with_python.py`), so a difference can only come from the simulation of the shovel.
3. **The saved Simscape digging run** of the wear test (run 8), where the calibration also comes from Simscape runs, in four heat cases with 20 noise draws, `design/simscape_digging_run.py`.
4. **Looked at only:** the first 300 shovels with three other noise levels (`design/many_shovels.py 202612280707 300 results/other_noise.npz other noise`), the second after a hit, and the peak of the force.

## 4. Why these numbers of runs

- **59 in MATLAB:** if n random runs all agree, they speak for at least 0.05^(1/n) of all shovels with 95 % certainty: 4 runs 47 %, 10 runs 74 %, 29 runs 90 %, 59 runs 95 % (Wilks 1941; the usual choice where computer
  runs are expensive). The rule below asks for 90 %, which needs 29. Suhail chose 59. Noise and motor signals are added after the simulation, so they need no runs of their own.
- **1,000 in Python:** resampling the trial shovels, the low-pass is clearly better than the observer with rough signals in 50 % of the tests with 400 shovels, 93 % with 1,000 and 100 % with 2,000. An answer that lies right at the
  limit of 90 % stays undecided with any number.

## 5. The rule

A shovel **passes** when the RMS error of its digging force, while it digs (force above 10 % of the largest one), is at most **10 %** of its largest digging force. A shovel whose calculation fails has not passed.

| Shovels that pass, of 1,000 | Meaning |
|---|---|
| 919 or more | enough (the 95 % range lies above 90 %) |
| 881 to 918 | undecided |
| 880 or fewer | not enough |

- **Sensors:** the first set in the list that is enough with at least one filter, for both motor signals. Separate answers for quiet and rough signals, and for "at once" (the first four filters) and "half a second later" (the average).
- **Filter at once, motors only:** the simplest filter for which no other one is clearly better. Clearly better: more than 50 more of 1,000 shovels pass, with the whole 95 % range of the difference, for both motor signals.
- **MATLAB:** with the sensors and filters that the rule chooses, the error in Simscape differs from the error in Python by at most **1 %** of the largest digging force, in **all 59 runs**, for both motor signals. Otherwise the answer is
  not confirmed and Milestone 4 stays open. Where no set is enough, the motors alone are compared.
- **Saved digging run:** with the chosen filters the error stays within 10 %.
- No limit is changed after the runs. A MATLAB run that stops for a technical reason (lost connection, sleeping laptop) is started again without any change.

## 6. Predictions

`design/predictions.json`: for every sensor set, filter, noise and motor signal the range of shovels that pass (trial share plus and minus three standard deviations). `design/predicted_simscape_digging_run.json`: the errors in the saved run, each within 1 %.
MATLAB: the largest difference is below 0.1 %. (Solving the Python shovel much more finely changes the error by at most 0.03 %, eight trial shovels.)

In words: half a second later the motors alone are enough, for both kinds of signals, and a gyro adds next to nothing. At once with quiet signals the motors alone are enough. At once with rough signals no set is shown to be enough. The observer stays with quiet signals
and loses to the low-pass with rough ones.

## 7. Checks

`judge_answers.py` reads no result before all of these pass: every locked file unchanged; the eight saved runs are the right ones; 1,000 different shovels; every error is a number; the 59 shovels in MATLAB are the first 59 of the 1,000 and Python gives the same errors for them again;
the machine checks in MATLAB pass for all 59 (rope path, rack, load, energy balance; limits of the audited experiments, in `run_random_shovels.m`).

`check_with_separate_code.py` calculates every error a second time with other formulas, for all 1,000 shovels and for the 59 MATLAB runs. Shovels, calibration and motor signals are drawn with the code of the test; they were checked in their own tests.
`code_check.py` and `judge_answers.py --self-test` were run before the lock (`code_check_output.txt`, `self_test_output.txt`). `matlab/check_shovels.m` compares the MATLAB functions with Python; tried in Octave before the lock (`matlab/check_shovels_output.txt`).

The Python part may be judged before the MATLAB runs are finished (`--without-matlab`). It is then not confirmed.

## 8. Limits

- Simulation in both programs. They follow the same physics and have the same author, so the 59 runs check the calculation, not the real machine.
- Vibration, bending of the handle, play in the gears and the swing of the house are left out.
- Noise and hits are assumed, or read from one record of 14 seconds.
- The motor signals and the calibration of the 59 shovels come from Python; only the digging run comes from Simscape.
- The settings and the likely answer are known from the trial. The test makes them firm with new shovels.
- Nothing here is claimed as new.

Used start numbers, never again: 7, 51, 52, 61, 71 (trials) and 202612280707 (this test).
