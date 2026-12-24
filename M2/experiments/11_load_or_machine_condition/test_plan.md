> **LOCKED on 24 Dec 2026, before the short trial, the run and the random shovels.** Approved by Suhail on 24 Dec 2026 at
> 05:02:01 UTC (decision card, "Approve the plan"). The text below is version 6 of the shared document, unchanged since the card
> was posted. The random shovels therefore start from 202612240502. `locked_files_md5.txt` lists every file the test depends on.
> This file is not edited after the lock; results go in `results.md`. All numbers below are predictions or design calculations.
>
> Details that the plan leaves open, fixed here before anything was calculated:
> - Between the points of a load table a smooth curve is used (cubic), in Simscape and in Python. All predictions of section 6
>   stay the same to the digits shown.
> - The load error that a change "causes" is the middle value (median) of the 400 shovels. The smallest size found is the one from
>   which on every tested size is named rightly in at least 90 % of the shovels (lower end of the interval).
> - A random digging motion in which the rope would go slack or a drive would pass its stall force is drawn again and counted.
> - A prediction of Part A counts as met within 0.2 kN, and within 0.05 points for the losses, 1 kN m for the saddle, 0.25 kN for
>   the slide and 0.05 t for the rock. A missed prediction is reported and changes no answer.

# Test plan: can machine condition be told apart from the load?

Dec 23, 2026 · for approval by Suhail

**Goal: find out whether a shovel can notice its own wear, instead of reading the wear as digging force.** The plan uses 14 new Simscape runs and random shovels in Python. Nothing has been run in MATLAB for it, and all numbers below are predictions, so none may be quoted as results.

## 1. Why this question matters

Our whole idea is: measured drive force minus the shovel model gives the load and the condition of the machine. But one leftover number cannot say by itself which part is load and which part is wear. If a worn hoist drive loses more force, the calculation reports a larger digging force that is not there.

The audit of the dynamic model called this the most important open question. No test of ours has asked it so far.

## 2. What I expect, and why

**While digging: no.** Two drives give two signals, and the unknown load at the tooth tip has two parts, F\_x and F\_y. So for every worn shovel there is a healthy shovel with a slightly different load that gives exactly the same signals. No calculation that uses only these two signals can tell them apart, unless it assumes something about the load.

![Left: the hoist force of a worn shovel and of a healthy shovel lie on top of each other over 24 seconds. Right: the true loads differ, about 400 kN for the worn shovel and up to about 450 kN for the healthy one.](design/figure1_same_signals_different_loads.png)

Figure 1. A worn shovel and a healthy shovel with different loads give the same hoist force. Predicted in Python, not a result.

**When nothing touches the dipper: yes, if the change is large enough.** Then the load must be zero, and whatever is left over belongs to the machine. Friction and losses change sign when the motion turns round. Weight does not. So an empty dipper that moves up and down for about five minutes should show what has changed.

**The limit is the shovel’s normal behaviour.** Friction also changes from day to day in a healthy machine, for example with temperature. A change can only be found when it is larger than that.

## 3. What will be run

### Part A: 14 runs in Simscape

The audited rope and rack shovel is used with drives. Its model file is not changed. The shovel is healthy or has one of five changes:

| State of the shovel | Healthy | Changed |
| --- | --- | --- |
| Loss in the hoist drive | 7 % | 13 % (+6 points) |
| Loss in the crowd drive | 8 % | 16 % (+8 points) |
| Friction in the saddle bearing | 0.34 kN·m | +40 kN·m |
| Friction where the handle slides | 0.48 kN | +10 kN |
| Rock stuck in the dipper | none | 2 t |

| Runs | What moves | Used for |
| --- | --- | --- |
| 1 | healthy shovel, first check motion, empty dipper | the healthy day to compare with |
| 2 to 7 | healthy shovel and the five changes, second check motion, empty dipper | is the change named rightly? |
| 8 to 13 | the same six shovels, digging with up to 400 kN at the tooth tip | how wrong is the load? |
| 14 | the “twin”: a healthy shovel with another load, chosen to copy run 9 (worn hoist drive) | are the signals really the same? |

The digging load always resists the motion and acts only while the handle goes up. Each run lasts 72 s, and the last 48 s are used.

### Part B: random shovels in Python

400 new random shovels for the main case, and 400 other ones for each of eight harder or easier cases. Every shovel has a healthy day, a second healthy day, and days with each change in seven or eight sizes. A day is six check motions of 48 s with noise. The random numbers start from the UTC date and minute of your approval, so nobody can pick a lucky set.

## 4. How a change is found

1. The model of the healthy shovel says which drive forces it expects for the measured motion. What is left over is fitted with seven terms: the five changes above, and an error of each of the two force readings.
2. The same is done on a healthy day. The difference between the two days counts, so mistakes in our geometry partly cancel.
3. The difference is compared with how much healthy days differ from each other. If one term stands out above a fixed alarm limit, that term is named. If none does, the shovel is called healthy.

The alarm limits were set once, on 1,000 healthy shovels per case, so that 5 % of healthy shovels give a false alarm. They are locked with the plan.

## 5. How the answer is decided

These rules are fixed now and do not change after the runs. All intervals are 95 % intervals.

**Question 1: can load and wear be told apart while digging, from the two drive forces alone?** The mathematics says no. Simscape shows it if the twin agrees with run 9 within 2 kN RMS in both drive forces, although the true loads differ by more than 20 kN RMS.

**Question 2: can wear be found with an empty dipper before it spoils the load reading?** A change is “found in time” when the smallest size that is named rightly in at least 90 % of the shovels (lower end of the interval) causes a load error of at most 10 % of the largest digging force.

| Answer to question 2 | Condition, main case |
| --- | --- |
| **Yes** | All five changes are found in time, **and** in Simscape all five are named rightly and the healthy shovel gives no alarm |
| **No** | None of the five is found in time |
| **In part** | Everything in between. The list of what is found and what is not is then the result |

The answer only counts if at most 10 % of the healthy shovels give a false alarm (upper end of the interval). A test that always raises an alarm would find everything and be worthless.

**Question 3: does it help to correct the load with the change that was read?** Yes for a change if the correction halves the middle load error or better. This is reported for every size.

The eight other cases are reported in full next to the main case, whatever they show. They do not change the answer, but the answer is always quoted together with them.

## 6. Predictions, written down before the runs

### Part A, Simscape

| Change | Named rightly? | Size read | Load error while digging, before correction | After correction |
| --- | --- | --- | --- | --- |
| Hoist loss, +6 points | yes | 6.0 points | 48.3 kN | 0.0 kN |
| Crowd loss, +8 points | yes | 8.0 points | 21.6 kN | 0.0 kN |
| Saddle friction, +40 kN·m | yes | 40 kN·m | 3.5 kN | 0.0 kN |
| Slide friction, +10 kN | yes | 10 kN | 10.0 kN | 0.0 kN |
| Stuck rock, 2 t | yes | 2.0 t | 17.1 kN | 0.0 kN |

This is for a model that knows the true geometry and has no noise, so it only shows that the method works in principle. Three wrong geometries are read from the same runs. They differ in where the standard shovel model puts the rope wheel, which it treats as one point:

| Point of the rope wheel | Changes named rightly | Load error of the healthy shovel |
| --- | --- | --- |
| At the outer edge | 5 of 5 | 20.7 kN |
| As drawn in Rasuli’s thesis, figure 43 | 5 of 5 | 17.2 kN |
| At the centre | 4 of 5, saddle friction is missed | 64.2 kN |

So a wrong geometry should hurt the load much more than it hurts the naming of a change.

**The twin:** hoist forces agree within 0.9 kN and crowd forces within 0.6 kN, although the true loads differ by 34.5 kN over the whole run and by 48.3 kN while digging.

### Part B, random shovels

These numbers come from a trial that I used to design the plan. The trial is not part of the answer.

| Change | Smallest size found | Load error it causes, in % of the largest digging force | If healthy friction varies by 20 % instead of 10 % |
| --- | --- | --- | --- |
| Hoist loss | +5 points | 9.5 % | **not found**, up to +10 points |
| Crowd loss | +8 points | 5.3 % | +12 points, 7.9 % |
| Saddle friction | +40 kN·m | 0.9 % | +40 kN·m, 0.9 % |
| Slide friction | +5 kN | 1.2 % | +5 kN, 1.3 % |
| Stuck rock | 2 t | 4.2 % | 2 t, 4.2 % |

![Load error caused by the smallest change that is found, for five changes. The hoist drive is at 9.5 percent, close to the limit of 10 percent, and is not found when healthy friction varies by 20 percent. All others are below 8 percent.](design/figure2_smallest_change_found.png)

Figure 2. The smallest change that is found, and what it costs. The further left, the earlier it is found. From the trial, not a result.

False alarms: 25 of 400 healthy shovels in the main case, between 14 and 26 of 400 in the others.

**What I expect:** yes for question 2, but only just. The hoist loss is found at 9.5 % and the limit is 10 %. With the rope wheel point at its centre or as drawn, it is found only at +6 points, which costs about 11.4 %.

**The most important number is missing:** how much the friction of one healthy shovel changes from day to day. I assumed 10 % and have no source for it. With 20 % the hoist loss is no longer found. This can only be measured on a real shovel.

**Correction:** about 10 kN of error stays after a correction. So it helps for a hoist loss from about +3 points, a crowd loss from about +8 points and stuck rock from about 2.5 t. It should not help for the two frictions, because at most of the tested sizes they disturb the load by about 10 kN or less.

## 7. Checks that must pass before any result is read

1. The repository is clean and every locked file is unchanged.
2. The machine checks of the earlier experiments pass again with the same limits: rope path, rack, energy balance and logged forces. The rope always pulls and the handle stays inside its travel.
3. The digging load that Simscape applies is the one in the table that was given to it.
4. Simscape and Python agree at every sample of the last 48 s: handle angle within 0.001°, handle position within 0.1 mm, rope force within 50 N.
5. A model that knows every true value leaves less than 0.05 kN of load error for the healthy shovel.
6. Every case of Part B uses its own shovels. This is checked, because in the sensor test two cases shared the same shovels by mistake.
7. Shovels that cannot be computed, or whose rope goes slack, are counted and listed. If they are more than 5 %, Part B is not claimed.

If a check fails, I stop and report it. There is no second run without a new approval, and no limit is changed after the runs.

Sixteen checks of the formulas have already passed.

## 8. What one approval covers

1. Write the MATLAB settings and the run script in a new folder. The audited model file and its scripts are not edited. The digging load is put in only in memory, as in the sensor test.
2. Lock this plan and the scripts **before the first calculation**. Publishing the lock on GitHub needs your typed yes for exactly those commits. I ask for it once, when the lock is ready.
3. A short trial of the script, then one run of the 14 cases on MATLAB Online. The last 16 cases took about 75 minutes, so expect about 65. It runs through your browser, and MATLAB must be closed everywhere else.
4. The random shovels in Python, a few minutes.
5. Results, figures and a check of all numbers with separate code. Publishing the results needs a second typed yes.

If anything cannot be done as written here, I come back to you first.

## 9. Limits to keep in mind

- **It is a simulation.** The same author chose the physics of both programs and wrote the audits. Only field data can confirm it on a real machine.
- **The assumed values decide a lot.** The drive losses are placeholders. The sizes of wear, the 10 % healthy variation and the drift of the force readings are my assumptions. Only the noise level leans on data, a published motion of a real WK-35.
- **One change at a time.** Two kinds of wear together are not tested.
- **The house does not swing.** Swinging adds forces that our model does not have. So the check motion needs about five minutes with the house standing still.
- **Empty dipper only.** Using the empty return of every normal work cycle would be better for a mine. That is a later step.
- **Only the two drive forces are used while digging.** Assuming a smooth load, or adding a sensor, could help. That is not studied here.
- **I have seen the trial.** The sizes for Simscape were chosen after it, so the outcome is likely and not open. New random numbers, fixed limits and Simscape are the protection against fooling ourselves.
- **The shares belong to my ranges**, not to the shovels that work in mines.

## 10. Values

**Simscape motions.** Sine waves; everything repeats after 48 s.

| Motion | Handle angle | Bail distance from the shaft |
| --- | --- | --- |
| First check motion | −40° to 0°, 1 cycle | 8.50 to 10.00 m, 3 cycles |
| Second check motion | −32° to −2°, 3 cycles | 8.70 to 10.00 m, 2 cycles |
| Digging | −39° to −5°, 2 cycles | 8.55 to 9.75 m, 5 cycles |

**Random shovels.** The machine sizes have the same ranges as in the known-weight test. New are these values:

| Value | Main case | Other cases |
| --- | --- | --- |
| Friction and losses of a healthy shovel, day to day | varies by 10 % | 5 % or 20 % |
| Force readings, drift from day to day | 0.5 % | 2 % |
| Rock stuck on a healthy day | typically 0.3 t | same |
| Noise of the drive forces | 20 kN, 10 readings per second | same |
| Slow error that noise filtering does not remove | 5 kN | 12 kN |
| Our knowledge of the machine | small errors, for example 2 cm in the rope wheel and 20 % in the losses | rope wheel as a point at the centre, as drawn, or at the outer edge |
| Check motions | different every day | the same every day |
| Largest digging force | 200 to 600 kN | same |

The noise of 20 kN lies inside the scatter that we read from a published motion of a real WK-35 (15 to 25 kN for the hoist, 15 to 24 kN for the crowd). Part of that scatter may be real vibration.

## 11. What others have done

I made a few searches and read abstracts only. This is a lead, not a claim that the idea is new. A full search is needed before a paper.

- In robots, temperature and load change the friction more than wear does, and wear can still be estimated ([Bittencourt et al. 2014](https://consensus.app/papers/details/w:e911f5da-ee07-42f8-ac89-3f16ade1d938/?utm_source=claude_desktop)). This supports the worry about the healthy day-to-day change.
- Learning healthy friction from motion without a load is known in robotics ([Zhou et al. 2024](https://consensus.app/papers/details/w:cfe45baf-a7ea-41bd-ae20-9b31b5e0272b/?utm_source=claude_desktop)). So the empty check motion itself is not new.
- For a screw drive, a simulation study found that changes in the outside load make it hard to see wear in the motor current ([Hussain et al. 2017](https://consensus.app/papers/details/w:db53f5a5-7220-46ba-bba4-8096d28e05da/?utm_source=claude_desktop)).
- Payload has been read from the AC drive signals of real shovels ([Valenzuela Guzman et al. 2016](https://consensus.app/papers/details/w:d4370e2c-4c62-4442-b4a0-04a771293ae4/?utm_source=claude_desktop)).
- I found nobody who asks, for a rope shovel, how much wear is mistaken for digging force and how small a change can still be told apart.

## 12. Files

Everything is in the project folder `load_or_machine_condition/design/`. Nothing is on GitHub yet.

- `condition_model.py`: the shovel, the five changes and how they are read
- `random_shovels.py` and `alarm_limits.json`: Part B and the fixed alarm limits
- `predict_simscape_runs.py`: the predictions of Part A
- `check_formulas.py`: the 16 checks
- `trial_400_random_shovels.txt`: the trial
- `draw_figures.py`: the figures
