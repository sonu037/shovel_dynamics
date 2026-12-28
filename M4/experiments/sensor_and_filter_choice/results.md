# Which sensors and which filter for the digging force: results

**Question.** Which sensors does the shovel need, and which filter turns their signals into the digging force? The observer of Milestone 3 is one of the candidates.

**Answer by the rule fixed before the run (confirmed by 59 MATLAB runs).** The motors alone are enough, and the low-pass replaces the observer. Only rough signals with the force at once need more: a gyro on the handle.

*[Audit note 2026-12-28, findings 1 to 5: read this answer as follows. **Take the motors alone and the average that waits half a second.** At once: only with quiet signals, and there the observer stays. For rough signals at once there is no recommendation: the 929 with the gyro and the win of the low-pass hold only for scatter that is new at every reading, and the real record is not like that.]*

| Case | Sensors | Filter | Shovels that pass, of 1,000 (electric power, torque value) | Verdict (919 needed with both) |
| --- | --- | --- | --- | --- |
| Quiet signals, force at once | motors only | observer (the simplest; low-pass 958 and 988) | 964 and 989 | enough |
| Rough signals, force at once | motors only | low-pass by the rule | 878 and 903 | not enough |
| | motors only | best of the four: Kalman, steady load | 901 and 930 | undecided |
| | motors and a gyro on the handle | Kalman, steady load | 929 and 952 | enough |
| Quiet signals, half a second late | motors only | average that waits | 969 and 992 | enough |
| Rough signals, half a second late | motors only | average that waits | 970 and 990 | enough |

*[Audit note 2026-12-28, findings 1, 2 and 7: the 929 is just enough, and only for scatter that is new at every reading; it is not a recommendation. "Pass" is an average (RMS) while the shovel digs, in % of the largest digging force. Single moments can be more wrong.]*

**Status since 28 December 2026: Audited with limits. Quote only what section 5 of the audit allows (`M4/audit/sensor_and_filter_audit_2026-12-28/AUDIT.md`).** The corrections are added as dated notes. Before the audit: Recorded, not quotable. Plan: `test_plan.md`, approved on 28 December 2026, locked in commit `5e3e638` and public on GitHub before the first calculation. Judged by the locked script `judge_answers.py`.
This is a simulation. It says which sensors and which filter to take, not how good the reading on a real WK-20 will be.

## 1. Did the code work?

All checks of section 7 of the plan pass: 39 locked files unchanged, the eight saved Simscape runs are the right ones, 1,000 different shovels, none failed, all 1,120,000 errors are numbers. All 59 MATLAB runs pass their machine checks: rope, rack, energy (largest error 0.0002 % of the swing of the stored energy), range and the given digging force. The model file is unchanged.

## 2. Which sensors

![Shovels that pass with each sensor set](results/figure_2_which_sensors.png)

- **Motors only** are enough with quiet signals, and with rough ones if the force may come half a second late. They are undecided with rough signals and the force at once.
- **A gyro on the handle** makes that last case enough (929 and 952), but only with the Kalman filter that expects a steady load; with the low-pass it stays undecided (911 and 932). Half a second late it adds nothing.
  *[Audit note 2026-12-28, findings 1 and 2: only for scatter that is new at every reading, and just enough. A new draw of 1,000 shovels would reach 919 only about every second time.]*
- **Gyro and laser instead of the motor speeds** are not enough at once (852 and 900 with quiet signals, 821 and 843 with rough ones).
- **Correcting the rope stretch** with a stiffness known to 30 % (looked at only) changes the count by -2 to +22 shovels with the motors alone. Not worth a sensor or a test of its own.

## 3. Which filter

![Shovels that pass with each filter](results/figure_1_which_filter.png)

Force at once, motors only. More shovels that pass, with the 95 % range:

| Rough signals | Electric power | Torque value | Clearly better (more than 50, whole range)? |
| --- | --- | --- | --- |
| Observer to low-pass | +105 (85 to 125) | +114 (94 to 134) | **yes** |
| Observer to Kalman, steady load | +128 (107 to 149) | +141 (119 to 163) | **yes** |
| Low-pass to Kalman, steady load | +23 (13 to 33) | +27 (17 to 37) | no |
| Low-pass to Kalman, steady slope | -46 (-60 to -32) | -31 (-45 to -17) | no, worse |

- **Quiet signals:** the observer stays; the four filters differ by at most 20 shovels.
- **Rough signals and both together:** the low-pass. The observer loses, although it has its own best setting here (5 rad/s). With the setting of Milestone 3 (20 rad/s) 500 and 509 shovels pass.
  *[Audit note 2026-12-28, finding 3: this order holds for the white scatter of this test. It is not a general result, and the observer is not refuted.]*
- **Low-pass against Kalman, steady load:** the Kalman filter is a little better, and surely so, but less than the 50 shovels that the plan asks for a more complicated filter.
- **Waiting half a second** is worth more than the choice between the filters at once: 970 and 990.

![One shovel, three filters](results/figure_3_one_shovel.png)

## 4. How large are the errors?

Middle shovel, motors only, electric power, in % of the largest digging force:

| Filter | Quiet: error while digging | Quiet: in the second after a hit | Quiet: largest force read | Rough: error while digging | Rough: in the second after a hit | Rough: largest force read |
| --- | --- | --- | --- | --- | --- | --- |
| Observer | 5.1 | 6.1 | 4 % too high | 8.2 | 9.6 | 5 % too high |
| Low-pass | 5.4 | 6.6 | 7 % too high | 7.8 | 9.3 | 6 % too high |
| Kalman, steady load | 5.0 | 6.1 | 6 % too high | 7.8 | 9.4 | 4 % too high |
| Kalman, steady slope | 5.8 | 7.6 | 12 % too high | 7.8 | 9.7 | 13 % too high |
| Average that waits | 3.8 | 4.2 | 1 % too high | 4.3 | 4.6 | 2 % too high |

With the true motion, no noise and hardly any smoothing the middle error is 3.3 % (torque value 2.8 %). That part comes from the motor signals and the calibration; no filter can remove it.

## 5. MATLAB Simscape

**The answer is confirmed.** Shovels 0 to 58 of the 1,000 dug again in Simscape, not picked by hand. The rule allows 1 % of the largest digging force between the two programs; the largest difference is 0.05 %.

![The same 59 shovels in both programs](results/figure_4_matlab_against_python.png)

| Case | Sensors | Filter | Largest difference of the error, 59 shovels, both motor signals (1 % allowed) | Shovels that pass, Python and MATLAB (electric power, torque value) |
| --- | --- | --- | --- | --- |
| Quiet, at once | motors only | observer | 0.005 % | 57 and 59, the same in both |
| Quiet, at once | motors only | low-pass | 0.008 % | 56 and 59, the same in both |
| Rough, at once | motors only | low-pass | 0.041 % | 56 and 55, the same in both |
| Rough, at once | motors and a gyro on the handle | Kalman, steady load | 0.039 % | 56 and 57, the same in both |
| Quiet, half a second late | motors only | average that waits | 0.002 % | 57 and 59, the same in both |
| Rough, half a second late | motors only | average that waits | 0.052 % | 57 and 59, the same in both |

- Over all sensor sets and filters, also the ones that were not chosen, the largest difference is 0.07 %, and none of the 4,720 "passes or not" changes.
- The signals themselves differ by at most 35 N in the rope force, 0.003 mm in the crowd travel and 0.00004 degrees in the handle angle.
- 59 random shovels that all agree speak for at least 95 % of all such shovels, with 95 % certainty. This is about the agreement of the two programs, not about the share of shovels that pass.
- Shovel, calibration, motors, noise and filters are the same numbers in both. Only the digging run comes from the other program.

**Saved digging run of the wear test** (calibration from Simscape too, four heat cases): the chosen filters stay within 10 %. Average that waits at most 6.0 % (quiet) and 6.3 % (rough), low-pass 6.6 and 8.2 %, observer 6.6 and 8.7 %.

*[Audit note 2026-12-28, finding 11: these are the middle values of 20 noise draws. The largest single draw, quiet and rough: average that waits 6.5 and 7.1 %, low-pass 7.1 and 8.9 %, observer 7.1 and 9.4 %.]*

## 6. Other noise levels (300 shovels, looked at only)

Share that passes in %, motors only, weaker motor signal, settings of the rough case:

| Noise | Observer | Low-pass | Kalman, steady load | Kalman, steady slope | Average that waits |
| --- | --- | --- | --- | --- | --- |
| Half of the rough scatter | 90 | 93 | 93 | 90 | 97 |
| Rough, but a quiet hoist motor | 93 | 92 | 92 | 88 | 97 |
| Twice the rough scatter | 51 | 57 | 65 | 45 | 94 |

*[Audit note 2026-12-28, finding 10: the shares were cut off, not rounded. Right, in the same order: half of the rough scatter 90 94 93 91 97; quiet hoist motor 93 92 92 88 97; twice the rough scatter 52 58 65 45 95.]*

**The scatter of the hoist motor decides the case "rough, at once".** Nobody has published it; the test gives it the scatter of the handle, the worst case. With a quiet hoist motor the motors alone would probably do. This is the first thing to measure on the machine.

*[Audit note 2026-12-28, findings 1 and 9: not only the size of the scatter decides, also its kind. It has to be recorded while the shovel digs, as raw values, with at least 30 readings per second.]*

## 7. Against the predictions

All 40 rows of predictions hold, and all 160 errors of the saved Simscape run lie within 0.24 % of the predicted ones (allowed 1 %). In words, one point differs from the plan: it expected that with rough signals and the force at once **no** set is shown to be enough;
motors and gyro reached 929 with the Kalman filter for a steady load (predicted range 848 to 949). The MATLAB runs were expected to differ by less than 0.1 %; they differ by at most 0.052 %.

*[Audit note 2026-12-28, finding 13: "40 of 40" is no strong proof, because the ranges were made from trial shovels of the same kind.]*

## 8. Checked with separate code

`check_with_separate_code.py`, locked before the run, calculates every error at the fixed settings again with other formulas: 80,000 errors of the 1,000 shovels, largest difference 0.0000 % of the largest digging force, no count differs. The same check on the MATLAB signals (4,720 errors) gives the same result, 0.0000 %.
It shares the drawing of the shovels, the calibration and the motor signals with the test; those were checked in their own tests.

## 9. Limits

- Simulation in both programs, by the same author and with the same physics. MATLAB checks the calculation, not the real machine.
- Vibration, bending of the handle, play in the gears and the swing of the house are left out.
- Noise and hits are assumed, or read from one record of 14 seconds (WK-35, Hu et al. 2025). Our WK-20 has not been measured.
- "Within 10 %" is an average (RMS) while the shovel digs. Single moments can be more wrong, above all after a hit.
- The settings of the filters were chosen for this noise with trial shovels. Another noise needs another setting.
- The 929 for motors and gyro lies only ten shovels above the limit. 919 already holds the safety margin (90 % is 900), but the case depends on the assumed hoist scatter.
- *[Audit note 2026-12-28, finding 6: the speeds and the forces of the drives must have the same delay and the same smoothing. Many drives smooth the force before they show it. Record raw values on one clock, or write the smoothing down.]*
- *[Audit note 2026-12-28, finding 5: the average that waits also needs scatter that does not stay on one side for long (memory clearly below 0.2 s, or a swing).]*
- Nothing is claimed as new. The filters are standard.

## 10. Files

- `test_plan.md`, `locked_files_md5.txt`, `design/`, `matlab/`: plan, locked files, calculation, settings, predictions, trials. `run_record.md`: what ran when.
- `results/`: outputs with their logs, `answers.txt` (output of the judging script; `answers_python_part.txt` is the same before the MATLAB runs), `matlab_shovels_results.zip` (the 59 MATLAB runs at 30 values per second, with their logs and the checksums of the raw files) and the figures. `code_check_output.txt`, `self_test_output.txt`: checks before the lock.
- Written after the lock: `draw_results.py`. It draws figures from the saved files and changes no answer.
