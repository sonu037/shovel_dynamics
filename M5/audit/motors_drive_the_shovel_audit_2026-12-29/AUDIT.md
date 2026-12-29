# Audit of the test "the motors drive the shovel" (which motor signals give the digging force?)

**Accepted by Suhail on 29 December 2026, 13:34 UTC (section 6).** Written on the same day. Tree audited: `a616463`.
Reading and recalculation only. No new shovel was drawn, no shovel dug again in Python or MATLAB, no limit was changed.

Experiment: `M5/experiments/03_motors_drive_the_shovel/` (registry id MOTORS-DRIVE-SHOVEL). Calculations that go beyond a recomputation are marked *diagnostic*.
They read the 69 saved MATLAB runs (hard spots) again with one assumption about the signals changed. They were made after the run and were not planned. They show how far a saved number can be trusted, and may not be quoted.

"Shovels that pass" is the worst of the four cases (smooth ground, hard spots; quiet, rough signals), unless a case is named. Of 59 shovels, 54 are 92 % (81 to 97 %).

## Verdict

1. **The saved numbers are right.** New code gives all counts, the answers, the comparison with MATLAB and every table of `results.md` again: 27 of 27 checks.
2. **Both "enough" are firm for the shovels of this test.** 992 and 986 of 1,000, 919 needed. With a limit of 8 % instead of 10 % they are still 963 and 953. If every shovel whose motion was drawn again had failed, they would still be 949 and 941.
3. **"Enough" hangs on conditions that the results page does not name clearly** (*diagnostic*). A drive that corrects for heat must know the resistance of the rotor well: 3 % was assumed, at 6 % the count is just at the limit, at 10 % it is not enough. The way "together" needs the power and the torque value at the same moment (0.1 s is just bearable, 0.25 s is not) and an accurate power.
4. **The electric power fails because the crowd motor stands still.** Where it is slow for less than 10 % of its loaded time, 144 of 146 shovels pass. In the only published record it was slow for 2 %. So "not enough" is right for hard ground, and it is not a verdict on every shovel.
5. **The reason given for the plain torque value was incomplete.** It fails mainly because the motor has another temperature on the day of digging than on the day of the calibration.
6. **10 % is an average.** At the worst moment the force is wrong by 28 % of the largest force for the middle shovel, and by up to 47 % for nine of ten shovels, even with exact motor forces (*diagnostic*).
7. **It is still a computer shovel.** MATLAB confirms the calculation of the digging run, not the machine.

| Part of the experiment | Numbers reproduced? | Status |
|---|---|---|
| Torque value of a drive that corrects for heat | Yes | **Audited with limits**: enough, firm, for a drive that knows the rotor resistance to 3 % (finding 1) |
| Torque value and power together | Yes | **Audited with limits**: enough, firm, with the field curve of the motor, one clock and an accurate power |
| Electric power alone | Yes | **Audited with limits**: not enough where the crowd motor is pushed almost to a standstill |
| Plain torque value alone | Yes | **Audited with limits**: not enough, firm |
| October field curve, dipper stuck | Yes | Looked at only; the counts for the stuck dipper are not firm (finding 7) |
| 69 MATLAB runs | Yes | **Audited with limits**: both programs agree within 0.030 % of the largest force, on ground with hard spots only |

**A limit of this audit:** the same author (Claude) wrote the plan, the models, the test and this audit. It is not a second person's review.

---

## 1. Files and timeline

All times are UTC.

| Check | Result |
|---|---|
| Plan approved by Suhail (card, 28 December, 16:26:59) | yes, before the lock; the start number is that minute |
| Lock `f9cc219`, commit 29 December, 06:48:36 | **public on GitHub at 06:50:16** (upload record of GitHub), first calculation 06:50:31 |
| The 48 locked files | unchanged, by checksum and in the commit; no result in the lock commit |
| Imported scripts of the earlier tests and the Simscape model | 20 files, the same today as in the lock commit. 13 of them are not in the list of checksums; the commit covers them |
| Runs that were started twice | none |
| Seen before the lock | trial shovels of the start numbers 81 to 91, and four trial runs in MATLAB, as the plan says |
| The ground was made harder on trial shovels before the lock | yes, written in the plan (section 6), with the reason: the motors should work as hard as in the published record. This turned the electric power from "near the limit" into "not enough" |

## 2. Recomputation

| Script (output next to it) | What it does | Result |
|---|---|---|
| `recompute_from_saved_files.py` | imports nothing from the project; lock, files, counts, ranges, rule, middle errors, work of the motors, MATLAB, tables of `results.md` | 27 of 27 checks pass |
| `margins.py` | how firm the answers are: trial draw, other limits, motions drawn again, groups by how hard the motors work | findings 1, 2, 3, 6, 7, 8 |
| `heat_on_both_days.py` | the heat on the day of the calibration, drawn again from the start number (the saved heat of the day of digging comes out exactly) | finding 5 |
| `read_saved_runs_again.py` | *diagnostic*: the saved MATLAB runs, read with the locked code, one assumption changed at a time | gives the 610 saved errors again without any difference; findings 1, 3, 4, 9 |

`recompute_from_saved_files.py` and `read_saved_runs_again.py` read `matlab_shovels_60_per_second.mat` (23 MB, not in the repository; in the project files and on MATLAB Drive).

## 3. Findings

Severity: **critical** = a published statement would be wrong or mislead; **major** = changes how a result may be used; **minor** = record keeping or wording.

| No. | Severity | Finding |
|---|---|---|
| 1 | Major | **How well must the drive correct for heat?** The test assumes that the drive knows the resistance of the rotor to 3 % (one standard deviation). *Diagnostic*, shovels that pass of 59, rough signals: 3 % 58, 6 % 54, 10 % **44**, 15 % **34**. So a drive that corrects badly is no better than a plain one. For a copper rotor 6 % of the resistance is about 15 to 20 degrees of temperature, 10 % about 25 to 30 degrees. Published drives reach a torque error below 1.5 % over a range of 80 degrees ([Qi et al. 2017](https://consensus.app/papers/details/w:85ef099b-dc3b-4c22-ba21-6c4c16429cc9/?utm_source=claude_desktop), measured), so the assumption is possible. For our motors nobody has checked it. |
| 2 | Major | **"Electric power is not enough" is an answer about hard ground, not about every shovel.** With hard spots 791 of 1,000 pass, on smooth ground 955. Where the crowd motor is below 1 Hz for less than 10 % of its loaded time, 144 of 146 shovels pass; above 70 % of the time, 84 of 187. The middle shovel of the test is slow for 48 % of the time, the published record (hydraulic crowd) for 2 %. The limits section says so, but the headline and the first table do not. |
| 3 | Major | **The way "together" needs all signals at the same moment.** *Diagnostic*, of 59 shovels, rough signals: power 0.03 s later than the torque value 59, 0.1 s later 55, 0.25 s later **39**. The electric power alone suffers in the same way (53, 48, 17). A drive that smooths its power but not its torque value does exactly this. |
| 4 | Major | **The way "together" needs an accurate power.** *Diagnostic*: voltage and current three times as wrong as assumed (1.5 and 3 % instead of 0.5 and 1 %) bring it from 59 to 51 of 59. It hardly minds loss in the motor iron (1 and 2 % of the rated power: 59), a stator that is warm when the rotor is cold (59), a field current that is 10 % wrong (57), or a magnetising current that is 5 % wrong in our calculation (59). |
| 5 | Major | **Why the plain torque value fails.** The page says: because the rotor resistance is not the one in the drive. That is only half of it. On the day of the calibration the wrong torque goes into the calibration factor, and on the day of digging the motor has another temperature. The change between the two days goes together with the error more closely (rank correlation 0.54 and 0.56) than the wrong resistance on the day of digging (0.40 and 0.48). When the hoist rotor is right to 5 % on both days, 56 of 62 (smooth) and 57 of 62 (hard spots) pass. Calibrating with a warm motor alone does not save it: with the same wrong heat on both days 51 and 61 of 97 pass. |
| 6 | Major | **The hard ground is a guess that fits the record only roughly.** The check asks for the middle shovel: at the torque limit 23.5 % of the time for the hoist (record 14 %) and 15.1 % for the crowd (record 27 %, lower end of the allowed range 13.5 %). Only 173 of the 1,000 shovels lie inside the allowed range with both motors. In that group the two good ways pass in about 99 % or more, the electric power in 82 %. So the two "enough" do not hang on the guess, the "not enough" of the electric power partly does. |
| 7 | Major | **Shovels that were drawn again.** A motion with a slack rope or a handle at its end was replaced: 1 on smooth ground, 46 with hard spots, 150 with the stuck dipper. If all of them had failed, the two good ways would still be enough in the judged cases (949 and 941). For the stuck dipper they would fall from 970 and 978 to 824 and 832. So "both good ways still pass" when the dipper is stuck is a hint, not a result. |
| 8 | Major | **What MATLAB adds.** In MATLAB the digging run is a calculation of its own (Simscape). The motor and its drive follow the same equations, and calibration, noise and reading are the same code. MATLAB ran only on ground with hard spots, but the worst case of the two good ways (992 and 986) and of the plain torque value (422) is on smooth ground. The smooth ground was checked with separate Python code (20 runs), not with MATLAB. "MATLAB confirms all four answers" is right by the fixed rule and says a little too much. |
| 9 | Major | **Average, not every moment.** *Diagnostic*, 59 runs, rough signals, error at the worst moment while digging: middle shovel 28 %, nine of ten below 47 % (both good ways, and 29 and 47 % with exact motor forces). So this comes from the filter that averages over a short time, not from the motors. The largest force itself is read 3 to 4 % too low for the middle shovel, and less than 14 % too low for nine of ten. |
| 10 | Minor | **The heat was found "within about 3 % (up to 9 %)".** 9 % is what nine of ten shovels stay below, not a largest value. The crowd motor with rough signals is more than 10 % wrong in 93 of 1,000 shovels, at most 40 %. 84 of these 93 still pass. |
| 11 | Minor | **The heat is worked out from the whole recording of 74 s**, and it stays the same during that time. This is a reading afterwards, not one during the dig. The heat of a large rotor changes over many minutes, so a value from the last minutes would do; that was not tested. |
| 12 | Minor | **October field curve and the drive that corrects for heat.** In that extra case the drive was given the right field curve, and the page does not say so. *Diagnostic*, hard spots: it does not matter much (the drive knows the curve 57, does not know it 56 of 59). The sentence on the page may stay with this addition. |
| 13 | Minor | **"All 30 rows of predictions hold"** is no strong proof, as `results.md` says itself. The trial draw gives the same shares (99.6, 97.6, 76.8 and 38.8 % against 99.2, 98.6, 79.1 and 42.2 %). |
| 14 | Minor | **The rule is strict for "enough".** Four cases have to pass. A way that really passes in 92 % of the shovels would get "enough" in 11 to 58 % of such tests. This does not touch the four answers, which lie far from the limits. |

### Novelty (two searches on 29 December 2026, abstracts only)

| No. | Severity | Finding |
|---|---|---|
| 15 | Minor | **Nothing here is new as a method.** Rotor resistance from the electric power: [Ray et al. 2024](https://consensus.app/papers/details/w:45542202-80ce-4b50-8ae3-e220a0258269/?utm_source=claude_desktop) and [2025](https://consensus.app/papers/details/w:4e319da7-7700-4986-b704-3662a27b12f2/?utm_source=claude_desktop), both measured on a small motor. Payload of an AC rope shovel from its drive signals, tried on a working shovel: [Valenzuela Guzman et al. 2016](https://consensus.app/papers/details/w:d4370e2c-4c62-4442-b4a0-04a771293ae4/?utm_source=claude_desktop). The searches found no paper that asks how the heat of the motors and a stalled crowd motor spoil the digging force of a rope shovel. That is a lead, not a claim. |

## 4. Lines corrected (added as dated notes after the decision, nothing deleted, locked files not edited)

| Where | Printed | Note | Finding |
|---|---|---|---|
| `results.md`, answer and first table | "enough" for the drive that corrects for heat | "for a drive that knows the rotor resistance to 3 %; this is assumed, not checked for our motors" | 1 |
| `results.md`, answer; results page, "The answer" | "The electric power alone is not enough" | "where hard ground pushes the crowd motor almost to a standstill; on smooth ground 955 pass" | 2 |
| `results.md` section 3; results page, "Why do two ways fail?" | "fails because of heat" | "the heat is another one on the day of digging than on the day of the calibration" | 5 |
| the same places | "within about 3 % (up to 9 %)" | "nine of ten shovels stay below 9 %; the largest is 40 %" | 10 |
| results page, "What if?" | "Both good ways still pass (970 and 978)" | "150 shovels got an easier motion; without them it is not certain" | 7 |
| results page, "Does MATLAB agree?" | "MATLAB confirms all four answers" | "on ground with hard spots" | 8 |
| results page, "For the mine" | record the signals "at the same time, as raw values" | add: the rotor temperature or resistance that the drive uses; nothing smoothed; one clock to better than 0.1 s | 1, 3 |
| `results.md` section 9; results page, "Limits" | average while digging | single moments | 9 |
| `claims.md`, `research_log.md`, registry | not audited | status, and the notes above | |

## 5. What may be quoted

All in simulation, for 1,000 random rope and rack shovels of about the size of a WK-20 whose motors really drive them, calibrated with a known weight, read half a second late. "Pass" means that the average (RMS) error of the digging force while digging is at most 10 % of the largest digging force.
"Enough" was fixed before the run: at least 919 of 1,000 in every one of four cases (smooth ground and hard spots, quiet and rough signals).

- **The torque value of a drive that corrects for the heat of the rotor is enough:** 992 to 995 of 1,000 shovels pass. The drive is assumed to know the rotor resistance to 3 %.
- **The torque value and the electric power together are enough:** 986 to 995 pass. The field curve of the motor has to be known, and all signals have to be recorded at the same moment.
- **The electric power alone** is good on smooth ground (955) and not enough where hard ground pushes the crowd motor almost to a standstill (791).
- **The plain torque value alone is not enough:** 422 to 492 pass.
- 69 runs in MATLAB Simscape on ground with hard spots give the same errors within 0.030 % of the largest digging force.

**Not quotable:**

- every *diagnostic*, the trial draw, and the counts for the stuck dipper
- "the electric power is not enough" without the hard ground
- "the digging force is within 10 %" without the words average and largest force
- "30 of 30 predictions hold" as a proof
- any statement about a real WK-20, and any claim of a new method

**In one sentence:** in simulation, the digging force can be read from the motors that drive the shovel if the torque value is corrected for the heat of the motor, either by the drive itself or with the electric power.

**Choice for the next milestones:** ask for the torque value of a drive that corrects for heat, and record the electric power and the field current as well. Then both ways are open.

## 6. Decision

Suhail chose "Yes, accept and close" on a card in the project thread on 29 December 2026, 13:34:39 UTC ("Accept the audit with its corrections and close Milestone 5?"). The experiment is **Audited with limits**, and **Milestone 5 is closed as a calculation result**.
The corrections of section 4 were added on the same day. The motor data sheet and the gear drawings, which Suhail named on 18 November as a condition for the milestone, are still missing. They stay on the list for the mine.

## 7. Follow-up (nothing starts without Suhail)

1. **First questions to the mine:** does the drive correct its torque value for the heat of the rotor, and which rotor temperature or resistance does it use? A common drive family calculates and shows the rotor temperature ([Siemens G130 list manual](https://www.manualslib.com/manual/1313634/Siemens-G130.html?page=243), parameter r0633).
2. **First thing to record on the machine:** speed, torque value, field current, electric power and current of both motors while the shovel digs, raw, on one clock.
3. **How often does our crowd motor stand still?** One recorded shift would answer it, and with it the question whether the electric power alone would do.

Searches: [first](https://consensus.app/quick/?q=electric+rope+shovel+digging+force+or+payload+estimation+from+motor+torque%2C+speed+and+power+signals+under+stall&utm_source=claude_desktop), [second](https://consensus.app/quick/?q=induction+motor+drive+torque+estimation+accuracy+rotor+resistance+thermal+variation+correction+using+active+power%2C+low+speed+limits&utm_source=claude_desktop).
