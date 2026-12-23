> **LOCKED on 23 Dec 2026, before any part of the test was computed.** Approved by Suhail on 23 Dec 2026 at 10:10:41 UTC
> (decision card, "Approve the plan as written"). The text below is version 8 of the shared document, which had not
> changed when the card was answered. The random numbers therefore start from 202612231010. `locked_files_md5.txt` lists
> every file that Parts A and C depend on. The MATLAB script of Part B is locked separately before its run. This file is
> not edited after the lock; results go in `results.md`. All numbers below are design calculations or predictions.

# Test plan: which sensors read digging forces better?

Dec 23, 2026 · for approval by Suhail

This plan compares two real ways to measure the motion of a rope shovel: sensors on the handle and encoders on the motors. It tests which one gives the better digging force, and why. Most of it runs in Python on signals we already have. Only two new Simscape runs are needed. Nothing has been run in MATLAB and nothing has been pushed. All numbers below are predictions from Python, so none of them can be quoted as results.

## 1. Why this question matters

The noise experiments so far used three speed noise levels (1, 3 and 10 mrad/s) that had no source. That level decided which filter looked best. On 22 December you chose to replace them with two real sensor cases.

Papers on digging force usually pick one sensor and tune one filter for it. If the best filter depends on where the sensor sits, that advice does not carry over from one shovel to another. For a rope shovel there is a further choice that a hydraulic excavator does not have. The motor encoders are very fine, but they sit behind a rope that stretches. The sensors on the handle see the true motion, but they are noisy.

## 2. The two sensor cases

| | Sensors on the handle | Encoders on the motors |
| --- | --- | --- |
| Handle angle | inertial sensor on the saddle block | worked out from hoist and crowd travel |
| Handle speed | gyro of the same sensor | worked out from the change of the angle |
| Crowd position | laser along the handle, 1 mm steps | encoder on the crowd motor, 0.01 mm steps |
| Main error | **speed noise, 5.5 mrad/s** | **rope stretch that the encoder does not see, about 35 mm on average and up to 58 mm** |
| Other errors | constant angle error, 0.5° (one standard deviation) | 0.05 mm steps of the hoist encoder |
| Used in the field? | yes, on a P&H 2100 in Rasuli’s thesis | common on drives, but the type on our shovels is not known |

In the main case the hoist encoder was set to zero on a slack rope, so it misses the whole stretch. This answers finding 9 of the audit of the rope model. Both cases use the same drive forces and the same shovel model, and both are read 30 times per second.

## 3. What I expect, and why

**I expect the motor encoders to win.** Their error is slow and moderate, because the rope stretch follows the load. The gyro noise is fast, and the force depends on how quickly the speed changes, so the filter has to remove it. That filter then also smooths away real changes of the force.

**I expect each sensor to need its own filter.** The noisy sensors need a slow filter. The quiet encoders allow a fast one. The motor and gear inertia makes this stronger, because the same speed noise then gives a larger force error.

![Force error against filter setting for both sensor cases](design/figure1_filter_settings.png)

**I do not expect the encoders to win always.** On the shovel with geometry only they lose if their zero is wrong by a further 0.2 to 0.3 m of rope, or if the rope is about five times softer than assumed.

![One sudden change of the force, read with both sensor cases](design/figure2_sudden_change.png)

## 4. What will be run

| Part | What | Where | Time |
| --- | --- | --- | --- |
| A. Slow load | 200 records of random sensor errors on two Simscape runs that are already saved | Python | 1 minute |
| B. Sudden changes | the same on **two new Simscape runs**, plus one short control run | MATLAB Online, then Python | about 12 minutes |
| C. Random shovels | 200 shovels with geometry only and 200 with drives, each with its own sizes, motion, load and sensor quality | Python | about 15 minutes |

**The load.** The slow load is 100 kN in x and 100 kN in y, as sine waves at the tooth tip. The new runs add six sudden changes of 50 kN in each direction. Each lasts 2 s. Three of them start and stop within 0.05 s, like hitting a rock. The other three take 0.5 s.

**The shovels.** As in the earlier tests, **geometry only** has nearly massless drives without losses. **With drives** adds motor inertia and losses, which are placeholder values.

**The model file is not changed.** The sudden changes are put into the load block in memory only, and the file on disk is checked before and after. In the control run the changes are switched off, and it must give back the saved run.

**The order.** Parts A and C can start right after the approval. Part B waits until MATLAB Online is free. The random numbers start from the UTC date and minute of the approval (for example 202612231130), so nobody can pick a lucky set.

## 5. How the force is read

The force on the dipper follows from two balances: the moment about the shaft and the force along the handle. I use the momentum form, which needs angles, speeds and drive forces, but no accelerations. The estimator knows the true shovel model. So all errors come from the sensors and the filter, and none from a wrong model.

Three filters are compared, the same three as in the audited noise experiment: a disturbance observer, a low-pass filter and a Kalman filter. A setting of 20 rad/s means the same for all three: a load that changes that fast is still passed at 71 %.

The settings were chosen on a different motion (the calibration motion) and are now fixed:

| Shovel | Sensors on the handle | Encoders on the motors |
| --- | --- | --- |
| Geometry only | Kalman, 15 rad/s | observer, 20 rad/s |
| With drives | Kalman, 7.5 rad/s | observer, 20 rad/s |

For the encoders 40 rad/s was slightly better still (5.7 instead of 7.3 kN, geometry only). I use 20 rad/s because noise in the drive forces is not in that comparison and would punish a fast filter. This choice works against the sensor that I expect to win.

The **force error** is the RMS length of the difference between the read and the true force vector over 48 s, in kN.

## 6. What counts as an answer

These limits are fixed now and do not change after the runs. Questions 1 to 3 are judged on the runs with sudden changes.

**Question 1: which sensors read the force better?** A sensor case is better on a shovel when its error is lower in at least 97.5 % of the 200 records **and** at least 1.25 times smaller in the middle record.

| Answer | Condition |
| --- | --- |
| **Encoders** | They are better on both Simscape shovels, **and** they have the lower error on at least 90 % of the random shovels of each type (lower end of the 95 % interval) |
| **Sensors on the handle** | The same, the other way round |
| **It depends** | Everything else. The result is then where the change happens |

The first second after each sudden change is judged with the same rule and reported separately.

**Question 2: does the best filter depend on the sensor?** Yes, if exchanging the two filters raises the error of **both** sensor cases by more than 25 % on both Simscape shovels. No, if it never raises an error by more than 25 %. Otherwise partly.

**Question 3: is it worth correcting the rope stretch with the measured hoist force?** Yes, if this lowers the error of the encoders by at least 10 % on both shovels, also when the assumed rope stiffness is 30 % too low or too high. Otherwise no.

**Reported without a limit:** how much each single sensor error costs, and how much noise in the drive forces costs. No source gives a noise level for the drive forces, so I report the cost per kN and do not assume a level. Your team’s 42 minutes of motor current recordings might give one later, but the files are not on Drive or GitHub.

## 7. Predictions, written down before the runs

Each number is the middle of 200 records. Simscape should agree within 3 % or 0.15 kN, whichever is larger. The rows with a 2° angle error may differ by 10 %, because they depend more on the random numbers.

### Parts A and B: the two sensor cases with their own filters

| Shovel and load | Sensors on the handle | Encoders on the motors | How many times better |
| --- | --- | --- | --- |
| Geometry only, slow load | 7.9 kN | **4.0 kN** | 2.0 |
| Geometry only, sudden changes | 11.6 kN | **7.2 kN** | 1.6 |
| With drives, slow load | 11.4 kN | **4.3 kN** | 2.7 |
| With drives, sudden changes | 17.6 kN | **8.7 kN** | 2.0 |

In the first second after a sudden change the errors are 18.7 and 12.6 kN (geometry only) and 27.9 and 15.8 kN (with drives). The encoders are better in all 200 records of every row.

### Exchanging the filters (sudden changes)

| Shovel | Handle: own, then exchanged | Motors: own, then exchanged |
| --- | --- | --- |
| Geometry only | 11.6 → 25.5 kN | 7.2 → 10.8 kN |
| With drives | 17.6 → 107 kN | 8.7 → 16.6 kN |

So I expect a yes to question 2. On the slow load alone the encoders would be better with the Kalman filter (1.9 instead of 4.0 kN, geometry only). The best filter therefore also depends on how fast the load changes.

### What limits each sensor (sudden changes)

| Sensors on the handle | Geometry only | With drives |
| --- | --- | --- |
| Perfect sensors, filter only | 8.3 kN | 15.2 kN |
| All errors (main case) | 11.6 kN | 17.6 kN |
| All, but no speed noise | 9.1 kN | 15.3 kN |
| All, but the angle error is 2° | 13.6 kN | 18.6 kN |

| Encoders on the motors | Geometry only | With drives |
| --- | --- | --- |
| Perfect sensors, filter only | 5.5 kN | 5.5 kN |
| Rope stretch and 4096 steps (main case) | 7.2 kN | 8.7 kN |
| Main case with 1024 steps | 7.3 kN | 10.0 kN |
| Main case, zero another 100 mm off | 8.8 kN | 10.1 kN |
| Main case, zero another 300 mm off | **14.7 kN** | 15.5 kN |
| Main case, stretch corrected | 6.2 kN | 8.3 kN |

Three things follow if this holds:

- **The filter costs more than the noise.** More than two thirds of the handle error is there even with perfect sensors, because the filter that the noise requires is slow.
- **The zero of the encoder matters more than its fineness.** With geometry only, a zero that is 300 mm off makes the encoders worse than the sensors on the handle.
- **I expect a no to question 3.** With geometry only the correction lowers the error by 14 %, but with drives by less than 6 %. With drives and a slow load it even raises it a little (4.3 to 4.7 kN).

Random noise of 1 kN in both drive forces costs 0.5 to 0.7 kN for either sensor case. It would change the winner only above about 25 kN, and only with drives.

### Part C: random shovels

The predictions come from a trial with 60 shovels of each type (seed 1). The trial was used to design this plan, so it is not part of the answer.

| Random shovels | Encoders have the lower error | How many times better, middle (smallest) | Each sensor is best with its own filter |
| --- | --- | --- | --- |
| Geometry only | **60 of 60** | 1.5 (1.05) | 60 of 60 |
| With drives | **60 of 60** | 2.1 (1.5) | 58 of 60 |

The closest cases have a soft rope, a quiet gyro and a zero that is 50 to 90 mm further off. With 200 shovels of each type, a share of at least 90 % is shown if the encoders win on about 95 % or more of them.

## 8. Checks that must pass before any result is read

1. The repository is clean and every locked file is unchanged.
2. The control run with the changes switched off gives back the saved run: angle within 0.001°, position within 0.1 mm, forces within 50 N.
3. The new Simscape runs agree with the Python shovel at every sample of the last 48 s, with the same limits. The rope always pulls and the handle stays inside its travel.
4. With exact signals and no filter, the read force is within 0.1 kN of the true force, apart from the delay of half a sample.
5. The three filters give the same response as in the audited noise experiment.
6. Random shovels that cannot be computed, or whose rope goes slack, are counted and listed. If they are more than 5 %, Part C is not claimed.

If a check fails, I stop and report it. There is no second run without a new approval.

All 47 checks of the Python code have already passed. They include reading the two saved Simscape runs, but no force error was computed from them.

## 9. What one approval covers

1. Write the MATLAB run script in this new folder, with code tests. The audited model and its scripts are not edited.
2. Lock this plan and the scripts, and push them to the branch `claude/project-thread-wwv8vq`. The repository is public. The main branch is not touched.
3. Parts A and C in Python, right away.
4. Part B on MATLAB Online when it is free: the control run and two runs of 72 s.
5. Results, figures, a check of all numbers with separate code, and a push of these to the same branch (about 10 MB of signals).

Your laptop does the pushing, and it asks for a typed “yes” in the thread. A tap on the card is not enough for that step. If anything cannot be done as written here, I come back to you first.

## 10. Limits to keep in mind

- **It is a simulation, and the shovel model is known exactly.** A real calibration leaves further errors. They come on top for both sensor cases.
- **Simscape will hardly surprise us.** On the saved runs both programs agree within about 1 N. The same author chose the physics of both. Parts A and B mainly guard against coding mistakes. The open question is Part C and, later, a real machine.
- **I have seen the trial and the predictions.** The new random numbers and the fixed limits protect against choosing a convenient result.
- **The handle case is on the kind side.** The gyro noise comes from a data sheet. Vibration of a digging shovel would make it larger.
- **The encoder case is an assumption.** The number of steps and the gear ratios are not confirmed for our machine, and the rope stiffness has no source. That is why Part C varies the steps and the stiffness, and the gear ratios only change the step size.
- **Not included:** vibration, noise in the drive forces at a realistic level, inverter ripple, play in the gears and the rack, and a rope that gets longer over months.
- **The place where the force acts is taken as known.** The rope model showed that a wrong contact point costs several kN, whatever the sensor.
- **The shares belong to my ranges** in section 11, not to the shovels that work in mines.

## 11. Values and where they come from

| Value | Main case | Random shovels | Source |
| --- | --- | --- | --- |
| Speed noise of the inertial sensor | 5.5 mrad/s | 3.4 to 6.9 mrad/s | worked out from the [Xsens MTi data sheet](https://epan-utbm.github.io/utbm_robocar_dataset/docs/MTi-28A53G25.pdf); sensor type from Rasuli’s thesis, Table 4 |
| Constant angle error | 0.5° | 0.5° | same data sheet (still); 2° when moving is the worst case |
| Laser steps | 1 mm | 1 mm | [Acuity AR4000 data sheet](https://infosys.ars.usda.gov/svn/code/spare_parts/linear_rail/LaserScanner/Documentation/AR4000.pdf) |
| Encoder steps per turn | 4096 | 1024, 2048, 4096 or 8192 | assumed; 12 bit as in our literature review |
| Gear ratios, hoist and crowd | 32.4 and 48.6 | the same | our WK-20 parameter file, **not confirmed** |
| Zero of the hoist encoder | slack rope | slack rope, up to 100 mm further off either way | assumed |
| Rope stiffness EA | 271 MN (11.4 kN per mm of rope) | 140 to 540 MN | assumed, no source |
| Size of a sudden change | 50 kN in x and y | 25 to 100 kN | assumed |
| Readings per second | 30 | 30 | Rasuli’s field test |

All other sizes of the shovel, their ranges and the random motions are those of the known-weight test. The main motion is the check motion of the audited rope model.

## 12. What others have done

I read abstracts only, so this is a lead and not yet a claim that the idea is new.

- The same choice is known from robots with elastic joints. Yamada et al. show that estimating the load torque from the motor side or through the elastic part has different weak points, and they combine the two ([paper](https://consensus.app/papers/details/w:b4f8a52b-8ef3-4104-928b-93150836b583/?utm_source=claude_desktop)). Yokoyama et al. use accelerometers when no encoder fits on the load side ([paper](https://consensus.app/papers/details/w:b5796d3c-a00f-49c6-8a9c-9d554bf267ec/?utm_source=claude_desktop)).
- For hydraulic excavators, Palomba et al. estimate digging and payload forces with state observers ([paper](https://consensus.app/papers/details/w:ab6d5415-7f27-46f5-b299-e3e934ac7bda/?utm_source=claude_desktop)), and Werner et al. check payload and force separately ([paper](https://consensus.app/papers/details/w:36031db6-b061-4817-9e63-0640e42722a3/?utm_source=claude_desktop)).
- In two searches I found no comparison of handle sensors and motor encoders for the digging force of a rope shovel.

If the answer holds, the new part is the shovel: a rope that stretches under the load to be measured, sensor errors with a source, and a rule for choosing the filter. That motor-side sensing is fine but blind to stretch is not new. A full search is needed before the paper says more.

## 13. Files

The folder is `M4/experiments/sensor_comparison_test/`. File names say what is inside.

| File | What it is |
| --- | --- |
| `test_plan.md` | this plan |
| `design/sensor_models_and_filters.py` | the two sensor cases, the estimator and the three filters |
| `design/choose_filter_settings.py` | how the settings in section 5 were found |
| `design/compare_sensors.py` | the comparison, for the predictions now and for the test later |
| `design/random_shovels.py` | Part C |
| `design/find_where_encoders_lose.py` | how wrong the zero and how soft the rope may be |
| `design/check_sensors_and_filters.py` | the 47 checks |
| `design/draw_figures.py` | the two figures |

Each script has its printed output next to it.
