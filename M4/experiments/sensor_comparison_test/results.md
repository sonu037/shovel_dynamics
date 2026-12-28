# Sensor comparison test: results

**Question.** Which sensors read the digging force of a rope shovel better: sensors on the handle, or encoders on the hoist and
crowd motors?

**Answer by the rules fixed before the test: the encoders on the motors.** They have the lower error in all 200 records of both
Simscape shovels and on all 400 random shovels.

> *Audit note, 23 Dec 2026 (findings 1, 2 and 7).* This holds for the two sensor sets of the plan and for a force calculation with the right rope
> geometry. It does not say that the motor is the better place for a sensor. "400 random shovels" are 200 different shovels, each computed
> without and with drives. The same holds for sections 1, 2 and 4 and for figure 3.

**The answer needs clean motor speeds.** It holds for the sensor errors of the plan. If the motor speeds were as noisy as the
handle speed in the only published field record we have, the encoders would lose (section 5, seen after the test).

**Status: Audited on 23 Dec 2026, with limits.** The audit is `M4/audit/sensor_comparison_test_audit_2026-12-23/AUDIT.md`. Only its section 5
may be quoted. Its corrections are the notes marked *Audit note* below. Nothing was deleted. (Before the audit this line read: "Recorded.
Not audited yet, so no number here may be quoted in a paper.")

Plan: `test_plan.md`, approved on 23 Dec 2026,
locked in commits `15be66b` (plan and Python) and `596ecdb` (MATLAB script). Run once, no restart (`run_record.md`). Judged by the
locked script `judge_answers.py`; its full output is `results/answers_output.txt`.

This is a simulation. The estimator knows the shovel exactly, so all errors come from the sensors and the filter.

![Force error of both sensor cases with their own filters](results/figure_1_force_error.png)

## 1. The three answers

| Question of the plan | Answer | Why |
| --- | --- | --- |
| 1. Which sensors read the force better? | **Encoders on the motors** | 1.6 times better with geometry only, 2.0 times with drives; better on 200 of 200 random shovels of each type (98 to 100 %) |
| The same, first second after a sudden change | **Encoders on the motors** | 1.5 and 1.8 times better; again 200 of 200 of each type |
| 2. Does the best filter depend on the sensor? | **Yes** | exchanging the two filters raises every error, by 50 to 512 % (limit 25 %) |
| 3. Is it worth correcting the rope stretch with the measured hoist force? | **No** | with geometry only the error falls by 12 to 18 %, but with drives by only 1 to 6 % (limit 10 % on both) |

All three answers are the ones predicted in the plan, and all 108 numbers lie inside the allowed difference to the predictions.

> *Audit note, 23 Dec 2026 (findings 1, 5 and 10).*
> - Question 2: the best filter depends on the speed noise of the sensor, not on the place where the sensor sits.
> - Question 3: the "no" holds for the simple correction and loads of 100 kN. It may be a "yes" at larger digging loads.
> - The 108 numbers are not independent confirmations, because the predictions share the same choice of physics. They show that the code is right.

## 2. Did the machine and the code work?

All checks of section 8 of the plan pass.

| Check | Limit | Worst case |
| --- | --- | --- |
| Clean repository, locked files | all | 13 of 13 in MATLAB; both lists unchanged after the evaluation |
| Control run without sudden changes against the saved run | 0.001°; 0.1 mm; 50 N | no difference at all |
| New runs before the first change (26 s) against the saved runs | the same | no difference at all |
| Simscape against the Python shovel, 24 to 72 s | the same | 1.0e-5°; 0.0011 mm; 5.0 N |
| Rope always pulls; bail distance inside its travel | above 0 kN; 5.89 to 10.79 m | 136 kN; 8.41 to 10.08 m |
| Force read from exact signals without a filter | 0.1 kN | 0.023 kN |
| Random shovels that could not be used | 5 % | 0 of 400 |

## 3. Parts A and B: two shovels in Simscape

The force error is the RMS length of the error vector over 48 s, in kN. Each number is the middle of 200 records of random sensor errors.

| Shovel and load | Sensors on the handle | Encoders on the motors | How many times better |
| --- | --- | --- | --- |
| Geometry only, slow load | 7.9 | **4.0** | 2.0 |
| Geometry only, sudden changes | 11.7 | **7.2** | 1.6 |
| With drives, slow load | 11.5 | **4.3** | 2.7 |
| With drives, sudden changes | 17.6 | **8.7** | 2.0 |
| Geometry only, first second after a change | 18.8 | **12.6** | 1.5 |
| With drives, first second after a change | 27.9 | **15.8** | 1.8 |

**The filter costs more than the noise.** With perfect sensors the handle case would still have 8.3 of its 11.7 kN (with drives 15.2 of
17.6 kN), because the speed noise of the gyro forces a slow filter.

> *Audit note, 23 Dec 2026 (finding 1).* Not only the gyro: the 1 mm steps of the laser make the crowd speed noisy as well.

**Each sensor needs its own filter.**

![Error with the own filter and with the filter of the other sensor](results/figure_2_filter_exchanged.png)

**What matters for the encoders** (sudden changes, kN):

| Encoders on the motors | Geometry only | With drives |
| --- | --- | --- |
| Perfect sensors, filter only | 5.5 | 5.5 |
| Main case: whole rope stretch unseen, 4096 steps | 7.2 | 8.7 |
| 1024 steps | 7.3 | 10.0 |
| 256 steps | 8.9 | 21.0 |
| Zero of the hoist encoder another 100 mm off | 8.8 | 10.1 |
| Zero another 300 mm off | **14.7** | 15.5 |
| Rope stretch corrected | 6.2 | 8.3 |

With geometry only, a zero that is 300 mm further off makes the encoders worse than the sensors on the handle.

**Noise in the drive forces** hits both cases alike: 1 kN in both forces costs 0.7 kN with geometry only, and 0.5 (handle) or 0.7 kN (motors) with drives.

## 4. Part C: 400 random shovels

Random numbers from the minute of the approval (202612231010). Each shovel has its own sizes, motion, load and sensor quality.

![Force error of both sensor cases on 400 random shovels](results/figure_3_random_shovels.png)

| Shovels | Encoders have the lower error | Middle errors, handle and motors | How many times better: middle, smallest | Each sensor best with its own filter |
| --- | --- | --- | --- | --- |
| Geometry only | **200 of 200** (98 to 100 %) | 11.9 and 7.7 kN | 1.52, 1.05 | 200 of 200 |
| With drives | **200 of 200** (98 to 100 %) | 23.4 and 10.7 kN | 2.23, 1.42 | 191 of 200 (92 to 98 %) |

The closest case is only 5 % better. It has a soft rope, a quiet gyro and a zero that is 60 mm further off.

## 5. Seen after the test: the noise of a real shovel

This section is not part of the test and changes no answer. It was worked out after Parts A and C were known
(`seen_after_the_test/noise_of_a_real_shovel.py`).

Hu et al. 2025 (Struct Multidisc Optim 68:101) print a measured motion of a modified WK-35 with an empty dipper. Read from their
Figure 14, the handle speed scatters by about 2 mrad/s around a smooth curve, and the drive forces by about 15 to 25 kN. The paper does
not say which sensor gave which curve, and real vibration cannot be told from sensor noise. It is one motion of 14 s, read from a
printed figure.

| Sudden changes, error in kN, handle / motors | Geometry only | With drives |
| --- | --- | --- |
| Main case of the test | 11.7 / **7.2** | 17.6 / **8.7** |
| Handle speed noise 2.2 instead of 5.5 mrad/s | 9.5 / **7.2** | 15.7 / **8.7** |
| 2.2 mrad/s also in the motor speeds | **9.5** / 11.1 | **15.7** / 26.8 |
| Main case with 20 kN noise in both drive forces | 18.3 / **15.1** | 20.4 / **16.0** |

- **A quieter sensor on the handle does not change the winner.** *(Audit note, 23 Dec 2026, finding 1: do not use this sentence. It holds only
  while the crowd speed comes from the laser. With a gyro of today, the crowd motor encoder and the motor speeds for the drive inertia, the
  handle beats the encoder case of the plan. Seen after the test, not quotable.)*
- **Noisy motor speeds do.** With their fast filter the encoders lose once the motor speeds carry more than 2.4 mrad/s of
  noise (geometry only) or 1.3 mrad/s (with drives), given as handle speed. For the slow load it is 1.8 and 0.9 mrad/s. The step size of a 4096-step
  encoder alone gives 0.07 mrad/s.
- **Noise in the drive forces shrinks the gap.** With the encoders, 20 kN of it costs more than all their other errors together.

So the next thing to measure on a real shovel is the noise of the motor speed and of the drive force, not of a gyro. *(Audit note, 23 Dec 2026, finding 1: "not of a gyro" does not hold. The noise of a
gyro of today on the handle of a working shovel matters too.)*

## 6. Check with separate code

`check_numbers_with_separate_code.py` was written after the lock and does not influence the answers. For the Simscape runs it writes geometry,
balances, sensors and filters again and starts from the saved signals. It has its own random numbers.

- Slow load: 28 of 28 numbers agree. Sudden changes: 28 of 28 agree.
- Random shovels: 40 of 40 numbers agree for the first ten shovels of each type. Only the simulated signals are shared there.

> *Audit note, 23 Dec 2026 (finding 10).* This code has the same author and the same choice of physics, so it is a check of the code. The audit repeated all
> numbers with new code that simulates every random shovel again. All agree.

## 7. Limits

- **Simulation only.** Simscape and Python solve the equations separately, but the same author chose the physics of both. The
  close agreement shows that the code is right, not that a real shovel behaves like this.
- **The outcome was likely, not open.** A trial with 120 other random shovels and all predictions were seen before the approval.
- **The shovel model is known exactly.** A real calibration leaves further errors on top, for both sensor cases.
- **The encoder case is an assumption.** The number of steps, the gear ratios and the rope stiffness have no confirmed source for our machine,
  and its motor speeds carry no noise except the steps.
- **The handle case rests on a data sheet.** Vibration of a digging shovel is not included.
- **Left out:** realistic noise in the drive forces, inverter ripple, play in the gears and the rack, slow lengthening of the rope.
- **The point where the force acts is taken as known**, and the drive inertia and losses are placeholders.
- **The shares belong to the ranges in the plan**, not to the shovels that work in mines.

> *Audit note, 23 Dec 2026 (findings 2, 3, 4, 7, 8 and 9).* Further limits:
> - **Rope wheel.** The estimator must have the rope wheel in the right place and with its radius. If it treats the wheel as a point, the model
>   error can hide the difference between the sensors.
> - **With drives the handle case was treated too strictly.** Its motor speeds were worked out from the noisy gyro and laser, although a real drive
>   knows its own speed. More than half of the lead with drives comes from this choice.
> - **Loads.** 100 kN is small for digging. At larger loads the encoders keep a smaller lead.
> - **Random shovels.** The plan says "each with its own sizes". In fact the shovel with drives has the sizes, motion, load and sensors of the shovel
>   of the same number without drives.
> - **Order.** The lock of Parts A and C was committed before they ran, but it reached GitHub only afterwards.
> - **Gyro.** The plan says that this case was used in the field. Rasuli used the angle of that sensor and worked the speed out from it. Reading the
>   gyro directly is our choice.

## 8. What is known already

From two searches, abstracts only. That sensing at the motor is fine but blind to stretch is known from robots with elastic joints
and is not new. No comparison of handle sensors and motor encoders for the digging force of a rope shovel was found. A full search is
needed before a paper says more.

> *Audit note, 23 Dec 2026 (finding 11).* Rasuli's thesis (section 3.2, p. 33) already names both weak points of sensors on the motors of a rope shovel: the rope
> length changes with its tension, and the zero is lost when the power fails. The basic comparison is therefore not new.

## 9. What would make this stronger

1. An audit of this experiment, before any number is quoted. *(Done on 23 Dec 2026.)*
2. The noise of the motor speed and the drive force on a real shovel. The authors of the WK-35 paper offer their data on request.
3. A follow-up test with that noise in both sensor cases and the filters chosen for it. *(Audit note, 23 Dec 2026: with a third case, a gyro of today on the
   handle and encoders on both motors, and with real digging loads. It needs a new approved plan.)*
