# Can the digging force still be read when the motors really drive the shovel? Results

**Question.** Which motor signals still give the digging force when the motors really drive the shovel, reach their limit, get hot, and the dipper is held back by hard ground?

**Answer by the rule fixed before the run (confirmed by 69 MATLAB runs).** Yes, if the motor signal is corrected for the heat of the motor. Two ways are enough: the torque value of a drive that corrects for heat, and the torque value together with the electric power, from which the heat is worked out. The electric power alone and the plain torque value alone are not enough.

*[Audit note 2026-12-29, findings 1 and 2: the electric power fails where hard ground pushes the crowd motor almost to a standstill; on smooth ground 955 shovels pass. The drive that corrects for heat is assumed to know the resistance of its rotor to 3 %. For our motors nobody has checked that.]*

| Way to read the force | Smooth ground, quiet / rough | Hard spots, quiet / rough | Worst case | Answer |
| --- | --- | --- | --- | --- |
| Torque value of a drive that corrects for heat | 992 / 995 | 995 / 994 | 992 | **enough** |
| Torque value and power together | 991 / 986 | 995 / 987 | 986 | **enough** |
| Electric power | 955 / 956 | 791 / 797 | 791 | **not enough** |
| Plain torque value | 438 / 422 | 492 / 482 | 422 | **not enough** |

Shovels that pass, of 1,000. A shovel passes when the average (RMS) error while it digs is at most 10 % of its largest digging force. The worst of the four cases counts: 919 or more enough, 881 to 918 undecided, 880 or fewer not enough.

**Status: Audited with limits, 29 December 2026** (before: Recorded, not audited, not quotable). Quote only section 5 of `M5/audit/motors_drive_the_shovel_audit_2026-12-29/AUDIT.md`. Plan: `test_plan.md`, approved on 28 December 2026, locked in commit `f9cc219` and public on GitHub before the first calculation of the test. Judged by the locked script `judge_answers.py`.
This is a simulation. It says which signals to ask for, not how good the reading on a real WK-20 will be.

## 1. Did the code work?

All checks of section 7 of the plan pass: 48 locked files unchanged; 1,000 different shovels in each of the five cases, none failed; every error is a number; the same shovels on both grounds. All 69 MATLAB runs pass their machine checks: rope, rack, energy (largest error 0.004 % of the swing of the stored energy), range, ground, and the model file on disk is unchanged. Python gives exactly the same errors again for the shovels that ran in MATLAB.

## 2. Which signals

![Shovels that pass for the four ways](results/figure_1_which_motor_signals.png)

Middle shovel, rough signals, in % of the largest digging force and in kN; in brackets what 90 % of the shovels stay below:

| Way | Smooth ground | Hard spots |
| --- | --- | --- |
| Torque value of a drive that corrects for heat | 4.2 %, 16 kN (6.5 %) | 4.5 %, 47 kN (6.5 %) |
| Torque value and power together | 4.4 %, 16 kN (6.9 %) | 4.6 %, 48 kN (6.7 %) |
| Electric power | 4.6 %, 17 kN (7.9 %) | 6.8 %, 71 kN (12.5 %) |
| Plain torque value | 11.1 %, 41 kN (21.5 %) | 10.3 %, 108 kN (18.3 %) |
| Exact motor forces, for comparison | 3.7 %, 14 kN (5.6 %) | 4.0 %, 41 kN (5.7 %) |

![One shovel on ground with hard spots](results/figure_2_one_shovel.png)

## 3. Why two ways fail (looked at after the run, not part of the rule)

![Why two ways fail](results/figure_5_why.png)

- **Plain torque value: the heat of the hoist motor.** With hard spots, 75 % of the shovels pass when the rotor resistance is less than 3 % away from the value in the drive, 22 % when it is 15 % away or more.
  *[Audit note 2026-12-29, finding 5: the change of the heat between the day of the calibration and the day of digging does most of the harm, not only the wrong resistance on the day of digging. With the wrong heat of the first day a wrong torque goes into the calibration.]*
- **Electric power: the crowd motor almost stands still.** Shovels whose crowd motor turns below 1 Hz for less than 10 % of its loaded time pass in 99 % of the cases (146 shovels), above 70 % of the time in 45 % (187 shovels).
- **Together:** the heat is worked out within about 3 % (crowd motor with rough signals up to 9 %). It passes at 96 to 100 % in every one of these groups, as does the drive that corrects for heat.
  *[Audit note 2026-12-29, finding 10: 9 % is what nine of ten shovels stay below. The largest value is 40 %; the crowd motor with rough signals is more than 10 % wrong in 93 of 1,000 shovels, and 84 of these still pass.]*

Tables: `results/why_output.txt`, made by `look_at_why.py`.

## 4. How hard the motors work

| | Hoist | Crowd | Published record (Chavez Peralta et al. 2026), hoist / crowd |
| --- | --- | --- | --- |
| Share of the time at the torque limit, middle shovel, hard spots | 23.5 % | 15.1 % | 14 % / 27 % |
| Allowed by the plan | 7 to 28 % | 13.5 to 54 % | |
| Longest time at the limit | 5.3 s | 4.6 s | 4 s / 10 s |
| Loaded and slow, share of the loaded time | | 48 % (below 1 Hz) | 6 % / 2 % (below 40 rpm) |

The real-shovel check passes. **The last row does not fit the record**, whose shovel has a hydraulic crowd. It makes the test harder for the electric power. Where the crowd motor rarely stands still, the electric power may be enough.

*[Audit note 2026-12-29, finding 6: the check looks at the middle shovel only. Both motors lie inside the allowed range in 173 of the 1,000 shovels; in that group the two good ways pass in about 99 % or more, the electric power in 82 %.]*

## 5. What if (reported, not judged)

![What if](results/figure_3_what_if.png)

| Way, weaker one of quiet and rough signals | October field curve, smooth ground | October field curve, hard spots | Stuck for up to 10 s |
| --- | --- | --- | --- |
| Torque value of a drive that corrects for heat | 990 | 992 | 970 |
| Torque value and power together, field curve known | 998 | 997 | 978 |
| Torque value and power together, field curve wrong | 448 | 639 | does not apply |
| Electric power | 954 | 764 | 535 |
| Plain torque value | 388 | 673 | 744 |

**The way "together" needs the field curve of the real motor.** The October recordings do not prove this other curve; it is one way to read them.

*[Audit note 2026-12-29, findings 7 and 12: the counts for the stuck dipper are only a hint, because 150 shovels got another motion. If all of them had failed, the two good ways would have 824 and 832. In the cases with the October curve the drive that corrects for heat was given the right field curve.]*

## 6. MATLAB Simscape

**All four answers are confirmed.** The first 59 of the 1,000 shovels dug again in Simscape on ground with hard spots, driven by plain drives, and the first 10 once more with drives that correct for heat; not picked by hand. The rule allows 1 % of the largest digging force between the two programs.

![The same shovels in both programs](results/figure_4_matlab_against_python.png)

| Way | Runs | Largest difference of the error, quiet / rough (1 % allowed) | Shovels that pass, quiet / rough, Python and MATLAB |
| --- | --- | --- | --- |
| Torque value of a drive that corrects for heat | 10 | 0.001 / 0.006 % | 10 / 10 of 10, the same in both |
| Torque value and power together | 59 | 0.012 / 0.030 % | 59 / 59 of 59, the same in both |
| Electric power | 59 | 0.006 / 0.024 % | 52 / 53 of 59, the same in both |
| Plain torque value | 59 | 0.004 / 0.010 % | 33 / 33 of 59, the same in both |

- The signals themselves differ by at most 0.4 kN in the rope force, 0.013 mm in the crowd travel and 0.0002 degrees in the handle angle; the digging force by at most 0.34 kN.
- 59 random shovels that all agree speak for at least 95 % of all such shovels, 10 for at least 74 %, with 95 % certainty. This is about the agreement of the two programs, not about the share of shovels that pass.
- MATLAB ran only the ground with hard spots. The smooth ground was not repeated in MATLAB.
- *[Audit note 2026-12-29, finding 8: the worst case of the two good ways and of the plain torque value is on smooth ground. That ground was checked with separate Python code only, so "confirmed" means: on ground with hard spots, by the fixed rule. The motor with its drive follows the same equations in both programs.]*

## 7. Against the predictions

All 30 rows of predictions hold. That is no strong proof, because the ranges come from 250 trial shovels of the same kind. The approved plan had expected the electric power near the limit; the ground became harder before the lock, and the locked plan says "not enough". MATLAB was expected to differ by less than 0.1 %; it differs by at most 0.03 %.

## 8. Checked with separate code

`check_with_separate_code.py`, locked before the run (`results/separate_check_log.txt`):

- **The digging run with its motors, solved again** with another form of the equations and another solver: 40 shovels with hard spots, 20 on smooth ground, 20 stuck, each with both kinds of drive. The digging force differs by at most 0.0019 % (hard spots), less than 0.0001 % (smooth ground) and 0.0189 % (stuck) of the largest one; allowed 0.05 %.
- **Every error of the four judged ways calculated again** for all 1,000 shovels on both grounds, 16,000 errors: largest difference 0.0002 % of the largest digging force; allowed 0.05 %. No count of shovels that pass differs.
- **The errors from the MATLAB signals calculated again:** 374 errors, largest difference 0.0001 %, no count differs (`results/separate_check_matlab_log.txt`).

It shares the random numbers, the shovels and their calibration with the test.

## 9. Limits

- Simulation in both programs, by the same author and with the same physics. MATLAB checks the calculation, not the real machine.
- The hard spots are assumed and were adjusted on trial shovels until the motors worked about as hard as in one published record of another machine.
- No data sheet of our motors: the inner values are drawn around the nameplate. A drive that corrects for heat is assumed to know the rotor resistance within about 3 %.
- Left out: losses in the motor iron, voltage limit of the drive, play in the gears, bending of the handle, swing of the house, slack rope. Shovels whose rope went slack or whose handle left its travel got another motion: 1 on smooth ground, 46 with hard spots, 150 of the stuck ones.
- "Within 10 %" is an average (RMS) while the shovel digs. The first sharp peak of a hit is missed by every way, because the filter averages over a short time.
- *[Audit note 2026-12-29, findings 3, 4 and 9: torque value and electric power have to be recorded at the same moment (better than 0.1 s), raw, and the power has to be accurate. Single moments are far more wrong than the average, even with exact motor forces.]*
- Nothing is claimed as new. Finding the rotor heat from the electric power is known in motor control (for example Ray et al. 2024).

## 10. Files

- `test_plan.md`, `locked_files_md5.txt`, `design/`, `matlab/`: plan, locked files, calculation, predictions, trials. `run_record.md`: what ran when.
- `results/`: outputs with their logs, `answers.txt` (output of the judging script; `answers_python_part.txt` is the same before the MATLAB runs), `matlab_against_python.npz`, `matlab_logs/` (logs of the MATLAB runs and checksums of the 69 raw files) and the figures.
- Not in git because of its size: the 69 MATLAB runs at 60 values per second (`matlab_shovels_results.zip`, 23,333,522 bytes, MD5 6c9ebb0e1322a38575a719111d9ccf1c). It is in the project files, folder `motor_link/motors_drive_the_shovel/results/`, and on MATLAB Drive as `a_motor_driven_shovels.zip`; the raw files are in `/MATLAB Drive/motor_driven_runs`.
- Written after the lock: `look_at_why.py`. It explains the result and changes no answer.
