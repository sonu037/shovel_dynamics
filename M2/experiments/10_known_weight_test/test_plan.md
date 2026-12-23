> **LOCKED on 23 Dec 2026, before the short trial and the run.** Approved by Suhail on 23 Dec 2026 at 08:50:20 UTC
> (decision card, "Approve the plan as written"). The text below is version 11 of the shared document, which had not
> changed when the card was answered; only the line under the title is shortened to the first name. The random shovels
> therefore start from 202612230850. `locked_files_md5.txt` lists every file the test depends on. This file is not
> edited after the lock; results go in `results.md`. All numbers below are design calculations or predictions.

# Test plan: can a right weight hide wrong digging forces?

Dec 23, 2026 · for approval by Suhail

This plan tests whether a rope shovel that is calibrated with a known weight can read that weight almost correctly and still read digging forces wrongly. It uses 16 new Simscape runs and 400 random shovels in Python. Nothing has been run in MATLAB and nothing has been pushed. All numbers below are predictions from Python or a small trial, so none of them can be quoted as results.

## 1. Why this question matters

Rasuli calibrated a rope shovel with an empty dipper and a known weight of 8,420 kg. He then used the weight reading to confirm the calibration. His thesis says: “Payload estimation is a practical way to validate the accuracy of the parameters that I identified” (p. 80).

That is a sensible check for weighing. The open question is what it says about digging forces. If a right weight does not prove right forces, then a shovel needs a second check before its force readings are used for boom fatigue, automation or digging studies.

This plan says nothing about whether Rasuli’s own calibration was good or bad. We do not have his signals.

## 2. What I expect, and why

I expect the answer to be yes, for two reasons.

**The weight hides the mistake by squaring it.** There is an exact rule for this kind of fit. If the model cannot explain 10 % of the signal of the known weight, the weight reads only 1 % low, because 0.10 × 0.10 = 0.01. The force error does not shrink this way. In our example the model misses 9.5 % of the signal, the weight reads 0.9 % low, and the force is wrong by 38 kN. The known weight is 82.6 kN.

**The fit listens almost only to the hoist.** Rasuli’s fit puts a moment equation (numbers in N·m) and a force equation (numbers in N) into one sum. On our motions the moment numbers are about 20 times larger, so they carry more than 99 % of the information about the weight. A mistake in the force along the handle is hardly noticed. In the example the fitted model is wrong by only 3 kN across the handle, but by 35 to 41 kN along it.

When the shovel really is Rasuli’s simple model, both weight and force come out right in my check. So the method itself works. The error comes from what the simple model leaves out: the size of the sheave, the rack and the offsets of the bail and the centre of mass.

![Applied force and the force read by the calibrated standard model, predicted for run 7](design/figure1_predicted_force_reading.png)

## 3. What will be run

### Part A: 16 runs in Simscape

The audited rope and rack shovel model is used without any change. The known weight is now a real mass that moves with the dipper. In the last experiment it was only a constant force.

| Run | Motion | In the dipper | Force on the dipper | Used for |
| --- | --- | --- | --- | --- |
| 1 | calibration | empty | none | the fit |
| 2 | calibration | known weight, 8,420 kg | none | the fit |
| 3 | check | empty | none | does the empty dipper read zero? |
| 4 | check | known weight, 8,420 kg | none | is the weight right on a motion the fit has not seen? |
| 5 | check | full dipper, 35,000 kg | none | is a full dipper weighed right? |
| 6 | work | empty | none | force error without a load |
| 7 | work | empty | test force at the bail | is the force right? |
| 8 | work | empty | test force at the tooth tip | the same, with the load where digging happens |

These eight runs are done twice. **Geometry only** has nearly massless drives without losses, so its result depends only on the shape of the machine. **With drives** adds motor inertia and losses, which are placeholder values. The test force is 100 kN in x and 100 kN in y, as sine waves with different periods. Each run lasts 72 s and the last 48 s are used.

### Part B: 400 random shovels in Python

One shovel proves little, so Part B repeats runs 1 to 4, 6 and 7 on 400 shovels with random sizes, payload positions and motions. Each shovel is computed with geometry only and with drives. The random numbers start from the UTC date and minute of the approval (for example 202612231015), so nobody can pick a lucky set.

## 4. How weight and force are read

Three versions of the simple model are fitted to runs 1 and 2 of the same shovel.

| Version | What it is | Role |
| --- | --- | --- |
| Rasuli’s own form | his equations 88 to 90, with the sheave as a point at its centre | **main case** |
| Better sheave point | the same, with the point at the outer edge of the sheave | shows that good and bad models can weigh equally well |
| Balanced equations | the moment equation is first divided by the distance from shaft to bail | shows how much the unequal units matter |

**Weight:** Rasuli’s equation 96, a least-squares fit of the payload to the left-over signal. This is the main reading. The plain mean of the vertical force is reported next to it, because it gives a different answer (section 6).

**Force:** the left-over signal is turned into F\_x and F\_y at the bail. The error is the RMS length of the difference between the read and the true force vector, in kN.

**The remedy to be tested:** move the empty dipper and read the left-over signal as a force. It should be zero. This force check needs no known weight.

## 5. What counts as right and wrong, and how the answer is decided

These limits are fixed now and do not change after the runs.

- **The weight is right** when, on the check motion, the known weight is read within 2 % (168 kg) and the empty dipper within 168 kg of zero. Rasuli states a good accuracy of 2 % for his method.
- **The force is wrong** when the force error on the work motion is more than 10 % of the known weight (8.26 kN). That is five times the limit for the weight. The share above 20 % is reported too.

| Answer | Condition (Rasuli’s own form, geometry only) |
| --- | --- |
| **Yes** | In Simscape the weight is right and the force is wrong, **and** among the random shovels with a right weight at least 90 % have a wrong force (lower end of the 95 % interval) |
| **No** | In Simscape the force is right, **or** fewer than 50 % of these shovels have a wrong force (upper end of the interval) |
| **Sometimes** | Everything in between. The share is then the result |

If the weight is not right in Simscape, this is reported as not shown in Simscape, and the answer is at best “sometimes”, whatever the random shovels say.

**Second question, the remedy.** The force check with the empty dipper is called useful if it orders the 400 shovels by their force error with a rank correlation of at least 0.5 (lower end of the 95 % interval), and if it flags at least 90 % of the shovels with a wrong force. A shovel is flagged when the empty dipper reads more than 8.26 kN on the check motion. This is judged on the main case, and the same two numbers are reported for the weight check. False alarms can only be judged on the better sheave point, because in the main case nearly every force is wrong (trial: 2 false alarms in 41). Intervals are exact binomial for shares and from 10,000 resamples for correlations.

## 6. Predictions, written down before the runs

### Part A, Simscape

Allowed difference between Simscape and these Python numbers: 10 kg for weights and 0.2 kN for forces.

| Shovel and version | Empty dipper reads (run 3) | Known weight, 8,420 kg, reads (run 4) | Full dipper, 35,000 kg, reads (run 5) | Force error at the bail (run 7) | In % of the known weight |
| --- | --- | --- | --- | --- | --- |
| Geometry only, **Rasuli’s own form** | 12 kg | **8,264 kg (−1.9 %)** | 34,315 kg (−2.0 %) | **38.3 kN** | **46 %** |
| Geometry only, better sheave point | 15 kg | 8,415 kg (−0.1 %) | 34,931 kg (−0.2 %) | 8.2 kN | 10 % |
| Geometry only, balanced equations | 349 kg | 7,523 kg (−11 %) | 30,168 kg (−14 %) | 21.9 kN | 26 % |
| With drives, Rasuli’s own form | 27 kg | 8,013 kg (−4.8 %) | 33,230 kg (−5.1 %) | 72.9 kN | 88 % |
| With drives, better sheave point | 64 kg | 8,119 kg (−3.6 %) | 33,554 kg (−4.1 %) | 65.8 kN | 80 % |
| With drives, balanced equations | 1,466 kg | 6,481 kg (−23 %) | 22,316 kg (−36 %) | 68.3 kN | 83 % |

What this table says, if it holds:

- The first two rows both pass the weight check, but their force errors differ by a factor of almost five. The second row is just inside the force limit (8.20 against 8.26 kN).
- **With drives the weight check does notice** (4.8 % low). So a right weight hides mistakes in the geometry. It does not hide drive terms as large as our placeholders.
- The good reading depends on equation 96. The plain mean of the vertical force reads 9,367 kg (+11 %) in run 4 of the first row and would raise an alarm.
- Not all of the force error grows with the load. In the first row 35.3 kN is there even without a load (run 6), and about 12 kN is added for a load of 100 kN. For large digging forces the error in percent is therefore smaller.
- With the load at the tooth tip (run 8), the force error of the first row is 38.3 kN if the tip position is known. It is 43.9 kN if the load is assumed at the bail.

### Part B, random shovels

The predictions come from a trial with 100 shovels (seed 1). The trial was used to design this plan, so it is not part of the answer.

| Shovels and version | Weight is right | Of these, force is wrong | Middle force error of these |
| --- | --- | --- | --- |
| Geometry only, **Rasuli’s own form** | 46 of 100 | **46 of 46** | 28 kN (34 %) |
| Geometry only, better sheave point | 84 of 100 | 47 of 84 | 9 kN (10 %) |
| Geometry only, balanced equations | 12 of 100 | 12 of 12 | 16 kN (19 %) |
| With drives, Rasuli’s own form | 2 of 100 | 2 of 2 | 21 kN (26 %) |

For Rasuli’s own form with geometry only, the size of the weight error says nothing about the force error (rank correlation 0.01). The force check with the empty dipper does (0.76), and it flags 99 of the 100 shovels. It is weaker near the limit: for the better sheave point it finds only 22 of 59 wrong forces.

![Error of the known weight against force error for the 100 shovels of the trial](design/figure2_trial_random_shovels.png)

With 400 shovels, about 180 should have a right weight. That is enough to show a share of at least 90 % if about 95 % or more of them have a wrong force.

## 7. Checks that must pass before any result is read

1. The repository is clean and every locked file is unchanged.
2. The machine checks of the last experiment pass again with the same limits: rope path, rack, energy balance and logged forces. The rope always pulls and the handle stays inside its travel.
3. Simscape and Python agree at every sample of the last 48 s: handle angle within 0.001°, handle position within 0.1 mm, rope force within 50 N.
4. A model that knows every true value, payload included, leaves less than 0.05 kN of force error. This shows that the payload was put in correctly.
5. The exact rule of section 2 holds within 1 kg on the Simscape data. This checks the fit code.
6. Shovels in Part B that cannot be computed, or whose rope goes slack, are counted and listed. If they are more than 5 %, Part B is not claimed.

If a check fails, I stop and report it. There is no second run without a new approval, and no limit is changed after the runs.

Twenty checks of the formulas have already passed, including a comparison with the separately written audit code.

## 8. What one approval covers

1. Write the MATLAB settings and run script in a new folder, with code tests. The audited model and its scripts are not edited.
2. Lock this plan and the scripts, and push them to the branch `claude/project-thread-6m6tr7`. The repository is public. The main branch is not touched.
3. A 12 s trial of the script, then one full run of the 16 cases on MATLAB Online. The last 13 cases took 57 minutes, so expect about 70. It runs through your browser, and MATLAB must be closed everywhere else.
4. The 400 random shovels in Python, about 5 minutes.
5. Results, figures, a check of all numbers with separate code, and a push of these to the same branch (about 65 MB of signals).

If anything cannot be done as written here, I come back to you first.

## 9. Limits to keep in mind

- **It is a simulation.** Simscape has its own solver and its own rope geometry, but the same author chose the physics of both programs. Only field data can confirm the effect on a real machine.
- **It is not Rasuli’s machine.** Sheave, pinion, offsets and tooth tip come from the WK-20, and the drive terms are placeholders. The masses and friction were found by Rasuli with the simple model, so they are not measured values.
- **The shares belong to my ranges** in section 10, not to the shovels that work in mines.
- **I have seen the trial.** The outcome of Part B is therefore likely, not open. The new random numbers, the fixed limits and Simscape are the protection against fooling ourselves.
- **Run 4 is close to the limit:** 1.9 % is predicted and 2.0 % is allowed. The check motion was changed once, from 16° to 15° half swing, to keep the rope below 1 m/s. That moved the predicted reading from 8,257 to 8,264 kg.
- **Not included:** sensor noise, play in the rack, rope weight and swing of the house.

## 10. Values

**Motions** (sine waves, everything repeats after 48 s)

| Motion | Handle angle q3 | Bail distance from the shaft |
| --- | --- | --- |
| Calibration | −40° to 0°, 1 cycle | 8.50 to 10.00 m, 3 cycles |
| Check | −32° to −2°, 3 cycles | 8.70 to 10.00 m, 2 cycles |
| Work | −39° to −5°, 2 cycles | 8.55 to 9.75 m, 5 cycles |

**Machine.** Part A uses the values of the audited experiment ([09\_rope\_rack\_plant, section 6](https://github.com/sonu037/shovel_dynamics/blob/claude/project-thread-cihssg/M2/experiments/09_rope_rack_plant/rev1/SPEC.md)). Part B draws from the ranges below. I chose them around the Part A values. They are not statistics of real machines.

| Value | Part A | Part B, lowest to highest |
| --- | --- | --- |
| Sheave radius | 1.085 m | 0.70 to 1.20 m |
| Pinion radius | 0.340 m | 0.25 to 0.45 m |
| Bail above the line through the shaft | 0.639 m | 0.30 to 0.90 m |
| Centre of mass above that line | 0.304 m | 0 to 0.50 m |
| Mass of handle and dipper | 54.3 t | 46 to 62 t |
| Centre of mass along the handle, from d4 | −1.32 m | −1.80 to −0.90 m |
| Inertia of handle and dipper | 287,900 kg m² | 150,000 to 600,000 kg m² |
| Rope stiffness EA | 271 MN | 140 to 540 MN |
| Payload centre from the bail | at the bail | 0 to 0.5 m ahead, 0 to 1.0 m below |
| Hoist drive mass (with drives) | 57.3 t | 5.7 to 570 t |
| Crowd drive mass (with drives) | 302 t | 100 to 450 t |
| Drive losses (with drives) | 7 % and 8 % | 3 to 12 % |

Random motions stay between −40° and 0° and between 8.5 and 10.0 m, with rope speed up to 1.0 m/s and crowd speed up to 0.7 m/s. Inertia, rope stiffness and drive masses are drawn evenly on a logarithmic scale, all other values evenly. Boom length, boom angle and joint friction are the same for all shovels.

## 11. What others have done

I read abstracts only, so this is a lead and not yet a claim that the idea is new. A full search is needed before a paper.

- Calibrating a machine with a known payload is standard in robotics ([Gautier and Briot](https://consensus.app/papers/details/w:50e3f2bb-96e0-40e7-8cba-456660f07e71/?utm_source=claude_desktop)). Checking the left-over torque is standard there too, so the force check itself is not new.
- Werner et al. 2025 check payload **and** force separately on hydraulic excavators ([paper](https://consensus.app/papers/details/w:36031db6-b061-4817-9e63-0640e42722a3/?utm_source=claude_desktop)).
- That a wrong model can be calibrated to look right is known in statistics ([Kennedy and O’Hagan 2001](https://consensus.app/papers/details/w:cbe500c5-de4f-4364-9c4d-c680e2ecb2e8/?utm_source=claude_desktop)).
- I found nobody who shows what a known-weight calibration hides about digging forces, or the exact rule of section 2 for a shovel.

## 12. Files

Everything is in one folder, `M2/experiments/10_known_weight_test/`:

- `design/known_weight_model.py`: the model, the fit and the weighing
- `design/check_formulas.py`: the 20 checks
- `design/predict_known_weight_test.py`: the predictions of Part A
- `design/random_shovels.py` and `design/summarise_random_shovels.py`: Part B
- `design/trial_100_random_shovels.csv`: the trial
- `design/draw_figures.py`: the figures

Sources: M. Rasuli, thesis, University of British Columbia, 2012, equations 88 to 96 and pp. 67 to 88. Paper search: Consensus.
