# Audit of the sensor comparison test

**Accepted by Suhail on 23 December 2026, 18:57 UTC (section 6).** Tree audited: `48d8a7c`. The draft (`0eea809`) changed nothing outside this folder;
the corrections of section 4 were made after the decision. No MATLAB run was made for this audit.

Experiment: `M4/experiments/sensor_comparison_test/` (registry id SENSOR-COMPARISON). Calculations that go beyond a recomputation are marked *diagnostic*.
They were made after the run and were not planned. They show how far a saved number can be trusted, and may not be quoted.

## Verdict

1. **The numbers are right.** New code gives all 144 numbers of the comparison again from the saved signals, and all random shovels again from a new simulation. Lock, files and runs are in order.
2. **The answer "encoders on the motors" is right for the two sensor sets that were tested, and only for them.** It does not say that the motor is the better place for a sensor. At the same speed noise both places are about equally good (*diagnostic*, finding 1).
3. **A better sensor set turns the answer round.** A gyro of today on the handle, together with the encoder on the crowd motor, beats the tested encoder case on all random shovels. With geometry only it is a draw once the encoders get a faster filter (*diagnostic*, finding 1). `results.md` says the opposite about a quieter gyro.
4. **The point of the rope wheel matters in one way.** Where the wheel really sits changes nothing. But if the force calculation has it in the wrong place, the model error can cover the difference between the sensors (*diagnostic*, finding 2).
5. **What stands:** the speed noise decides which filter and which sensors are best, and rope stretch costs less than the noise of the tested gyro and laser.

| Part of the experiment | Numbers reproduced? | Status |
|---|---|---|
| Question 1, which sensors read the force better | Yes | **Audited with limits**, for the two named sensor sets, with the wording and limits of section 5 |
| Question 2, the best filter depends on the sensor | Yes | **Audited with limits**, worded as "depends on the speed noise of the sensor" |
| Question 3, correcting the rope stretch is not worth it | Yes | **Audited with limits**; the "no" only for the simple correction and loads of 100 kN |
| "Encoders are better" as general advice; "a quieter sensor on the handle does not change the winner" | – | **not quotable**, not supported |

**A limit of this audit:** the same author (Claude) wrote the plan, the models, the test and this audit. It is not a second person's review.

---

## 1. Files and timeline

| Check | Result |
|---|---|
| Plan approved by Suhail (card, 23 Dec 2026, 10:10:41 UTC) | yes, before the lock |
| Lock `15be66b` (10:12:00), then Parts A and C (10:12 to 10:22); lock `596ecdb` (10:16:08), then Part B (from 11:02:20) | in the right order by the times of the commits |
| The same locks on GitHub | 10:58 UTC: before Part B, but after Parts A and C (finding 8) |
| The files of both lock lists (14 and 13) | unchanged |
| The two new signal files | MD5 equal to the log of MATLAB Online |
| Runs | one, no restart |
| Random numbers | from the minute of the approval, as planned |
| Seen before the approval | all predictions and a trial with other random shovels, as `results.md` says |

## 2. Recomputation

| Script (output next to it) | What it does | Result |
|---|---|---|
| `own_shovel.py` | own shovel, sensors and filters, written from the energies of the moving parts; imports nothing from the project | its simulation follows the Simscape signals within 5 N, 0.001 mm and 0.0001° |
| `recompute_from_signals.py` | files and locks; every number of the comparison; every random shovel simulated again | 144 of 144 numbers agree; all shovels agree, with the same winners |
| `diagnostics.py` | what the answer depends on | used in section 3 |
| `confirm_with_project_code.py` | the main findings again with the locked code of the test and the Simscape signals | same values |

    python M4/audit/sensor_comparison_test_audit_2026-12-23/<script>        (Python 3.13.18, numpy 2.5.5, scipy 1.18.1, numba 0.68.1)

## 3. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used; **minor** = record keeping or wording.
Errors are RMS force errors in kN with sudden load changes, sensors on the handle first, encoders on the motors second.

### What decides the answer

| No. | Severity | Finding |
|---|---|---|
| 1 | **Critical** | **The test compares two sensor sets, not two places.** (a) *Diagnostic*: with the same speed noise in both cases (1, 2.2 or 5.5 mrad/s) and the filter chosen again, the errors differ by at most 11 %, in both directions. (b) The gyro level comes from the [data sheet of Rasuli's old sensor](https://epan-utbm.github.io/utbm_robocar_dataset/docs/MTi-28A53G25.pdf), 0.05 °/s/√Hz. The same maker [now states 0.007](https://mtidocs.xsens.com/sensor-specifications-2), which gives 0.77 instead of 5.5 mrad/s. (c) `results.md` section 5 says that a quieter sensor on the handle does not change the winner. That is true only because the laser is the next weak part: its 1 mm steps give 12 mm/s of speed noise, so even a perfect gyro leaves 8.2 and 13.8 kN. (d) *Diagnostic*, table below: a gyro of today, the crowd position from the crowd motor encoder and the drive inertia from the motor encoders give 5.8 and 6.1 kN. This beats the encoder case of the plan on 200 of 200 random shovels of each type. Limits of (d): with geometry only the encoders draw level when they get a faster filter (5.8 / 5.7 kN), and vibration is not included. At 2.2 mrad/s, about the scatter seen on a real WK-35, this mix is no better than the encoders. |
| 2 | **Critical** for a paper | **A wrong rope wheel point can wipe out the difference.** *Diagnostic*: if the point that lies 9.21 m from the shaft is moved from the centre of the wheel to any place on its rim, in the shovel and in the calculation, the result stays the same (1.6 and 2.0 times). If only the calculation treats the wheel as a point, it depends on the point (geometry only, then with drives). At the centre both cases read badly and there is no winner: 49 / 52 and 51 / 52 kN. At the place drawn in the thesis the lead is nearly gone: 20 / 19 and 23 / 20 kN. At the outer edge the lead stays: 1.57 and 1.96 times. A calibration of this standard model with the sensors themselves does not repair it, and with geometry only the order even turns round (39 / 43 kN for the centre, 19 / 25 kN for the point as drawn). With the right structure and calibrated values the encoders keep their lead (15.7 / 7.3 and 24.4 / 8.6 kN). So the answer must always carry the words "for a force calculation with the right rope geometry". |
| 3 | Major | **More than half of the lead with drives comes from a choice of ours.** In the handle case the motor speeds are worked out from the noisy gyro and laser, and then multiplied by the large drive inertia. A real drive knows its own motor speed. *Diagnostic*: with the motor speeds taken from the motor encoders, only for the drive inertia, the handle case falls from 17.5 to 11.9 kN. The lead shrinks from 2.0 to 1.36 times, and the encoders win on 159 of 200 random shovels (73 to 85 %). By the 90 % limit of the plan the answer would then be "it depends". |

*Diagnostic* for findings 1 and 3, with the test's own code on the Simscape runs:

| Sensors on the handle | Geometry only: handle, motors | With drives: handle, motors |
|---|---|---|
| As in the plan: gyro 5.5 mrad/s and laser | 11.6, **7.2** | 17.5, **8.7** |
| The same, drive inertia from the motor encoders | 11.5, **7.2** | 11.9, **8.7** |
| Gyro 0.77 mrad/s, crowd encoder, drive inertia from the motor encoders | **5.8**, 7.2 | **6.1**, 8.7 |
| The same against encoders with a faster filter (40 rad/s) | 5.8, 5.7 | **6.1**, 8.5 |

### How far the result carries

| No. | Severity | Finding |
|---|---|---|
| 4 | Major | **At real digging loads the lead gets smaller.** The plan uses sine loads of 100 kN and changes of 50 kN. *Diagnostic*, loads that always resist digging, up to 600 kN with changes of 300 kN: the encoders still win with the filters of the plan, but 1.33 instead of 1.6 times (geometry only) and 1.73 instead of 2.0 times (with drives). With filters chosen again for these loads it is 1.17 and 1.28 times. The errors are then 31 to 62 kN. The rope stretch grows with the load, the noise of the gyro does not. |
| 5 | Major | **"No" to the stretch correction holds for the simple correction and small loads.** With drives, the true stretch would lower the error from 8.7 to 6.3 kN, so stretch does matter. The correction of the plan misses most of this, probably because part of the hoist force accelerates the motor. Taking that part out did not help either (8.9 kN with the filter of the plan). *Diagnostic*, digging loads of 600 kN: the same simple correction lowers the error by 13 to 19 %, also with a stiffness that is 30 % wrong (12 to 24 %). By the limit of the plan (10 %) that would be a "yes". |
| 6 | Minor | **The filters are a fair choice.** Choosing the filters again on the calibration motion does not help the handle case (11.7 and 17.8 kN) and helps the encoders with geometry only (5.3 instead of 7.2 kN). *Diagnostic*: the best possible linear filter, learnt on the calibration motion, gives 10.5 / 4.6 and 18.0 / 7.1 kN, and with 0.2 s of delay allowed 4.9 / 1.9 and 9.5 / 2.6 kN. So the lead is not made by the choice of the filter. |

### Wording and records

| No. | Severity | Finding |
|---|---|---|
| 7 | Major | **"400 random shovels" are 200.** Number and type start the same random numbers, so shovel 1 with drives has the same sizes, motion, load and sensors as shovel 1 without drives, and so on for all 200. The shares "200 of 200" and their intervals are right for each type. The two types are not independent of each other. Right wording: "200 random shovels, each with and without drives". |
| 8 | Minor | **The lock of Parts A and C reached GitHub after they were computed.** The commits carry the right times, and the random numbers come from the approval, but an outsider can check the order only for Part B. The plan did not ask for the push first. A next test should push the lock before the first calculation. |
| 9 | Minor | **How the thesis got its speeds.** The plan says "gyro of the same sensor" and "used in the field". Rasuli used the angle of that sensor and took the speed from its change, with a low-pass filter (thesis, section 4.9, p. 65). The sensor is his, the way of reading the speed is ours. |
| 10 | Minor | **"108 of 108" and "96 of 96" are not independent confirmations.** The predictions, both programs and the separate code share the same choice of physics. They show that the code is right. |

### Novelty

| No. | Severity | Finding |
|---|---|---|
| 11 | Major | **The basic comparison is not new.** Rasuli's thesis (section 3.2, p. 33) already names both weak points of sensors on the motors: the rope length changes with its tension, and the zero is lost when the power fails. Two literature searches are not enough for a claim. What could be new after a new test: a rule that says from the speed noise, the rope stiffness and the load which sensors to use, and that a gyro on the handle with encoders on the motors beats either set alone. This is a lead, not a novelty claim. |

## 4. Lines to correct (applied on 23 December 2026 after the decision, as dated notes; nothing deleted, locked files not edited)

| Where | Printed | Note | Finding |
|---|---|---|---|
| `results.md`, answer and section 1; `claims.md` row | "the encoders on the motors" | "for the two sensor sets of the plan and a force calculation with the right rope geometry" | 1, 2 |
| `results.md` section 5; `claims.md` row | "A quieter sensor on the handle does not change the winner" and "not of a gyro" | "only while the crowd speed comes from the laser; with a crowd encoder and a gyro of today the answer turns round" | 1 |
| `results.md` section 3 | "because the speed noise of the gyro forces a slow filter" | "because of the gyro noise and the laser steps" | 1 |
| `results.md` section 1, question 2 | "depends on the sensor" | "depends on the speed noise of the sensor" | 1 |
| `results.md` section 1, question 3 | "No" | "no for the simple correction at loads of 100 kN" | 5 |
| `results.md` answer, sections 1 and 4; `claims.md` row; `registry/RUNS.csv` part C | "400 random shovels" | "200 random shovels, each with and without drives" | 7 |
| `results.md` section 7 | limits | add findings 3 and 4 | 3, 4 |
| `results.md` section 8 | "No comparison ... was found" | add the passage of the thesis | 11 |
| `test_plan.md` sections 2 and 4 (locked) | "gyro of the same sensor ... yes"; "each with its own sizes" | the notes stand in `results.md` | 7, 9 |

## 5. What may be quoted

All in simulation, for a force calculation with the exact shovel model, sine loads of 100 kN with sudden changes of 50 kN, 30 readings per second, a WK-20 rope wheel, assumed rope stiffness and encoder data, no vibration.

- **Sensor set 1:** gyro with 5.5 mrad/s of noise and 0.5° of constant angle error on the handle, laser with 1 mm steps, Kalman filter. **Sensor set 2:** encoders with 4096 steps on hoist and crowd motors, zero set on a slack rope, no other speed noise, observer at 20 rad/s.
- The force error is 11.7 kN with set 1 and 7.2 kN with set 2 (geometry only). For the slow load alone it is 7.9 and 4.0 kN.
- Set 2 has the lower error on 200 of 200 random shovels (98 to 100 %), 1.5 times in the middle and 1.05 times in the closest case (geometry only).
- Exchanging the two filters raises the error to 25.5 kN (set 1) and 10.8 kN (set 2).
- A further zero error of 300 mm in the hoist encoder raises the error of set 2 to 14.7 kN, above that of set 1.

Not quotable: every *diagnostic*, every number with drives (placeholder sizes, and finding 3), "encoders are better" without the two sensor sets, and any statement about a real machine.

## 6. Decision

Suhail chose "Accept the audit" on the decision card in the project thread, 23 December 2026, 18:57 UTC. Question: "Accept the audit of the sensor comparison test with its
corrections?" What the option said: "I add the corrections as dated notes and mark the test as audited with limits. Nothing goes on GitHub yet."

Applied: the notes in `results.md` and `claims.md`; status **Audited** in `registry/EXPERIMENTS.csv`; the note on the random shovels in `registry/RUNS.csv`; one row in
`registry/PAPERS.md`; an entry in `research_log.md`.

## 7. Follow-up (nothing starts without a plan approved by Suhail)

1. **A better question for paper B:** which mix of sensors reads the digging force best, and from which speed noise on? A new plan would add a third case (gyro of today on the handle, encoders on both motors), real digging loads, a calibrated model and different shovels for each type. The *diagnostics* here give its predictions.
2. **Still missing from the field:** the noise of motor speed, handle speed and drive force on a working shovel. The authors of the WK-35 paper offer their data on request.
