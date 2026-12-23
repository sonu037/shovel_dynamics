# Known-weight test: results

**Question.** Can a rope shovel that is calibrated with a known weight read that weight almost correctly and still read
digging forces wrongly?

**Answer by the rule fixed before the run: yes.**

- **In Simscape** the calibrated standard model reads the known weight of 8,420 kg as 8,264 kg. That is 1.9 % low and
  inside the limit of 2 %. The same model reads the digging force wrong by 38.3 kN RMS, which is 46 % of the known weight.
- **Among 400 random shovels** 168 read the weight right. All 168 read the force wrong (95 % interval: 98 to 100 %).

> *Audit note, 23 Dec 2026 (findings 1 and 2).* **This "yes" holds for a standard model with the sheave as a point at its centre.** For
> a point at the outer edge of the sheave the same rule gives "no" (8.20 kN, limit 8.26 kN). The name **"Rasuli's own form" is wrong** wherever it
> stands in this folder, also in the plan, the scripts and the figures. The equations are Rasuli's, but the thesis does not say that the point is the centre
> of the sheave, and its Figure 43 draws the point on the rim. Read it as "standard model with the sheave as a point at its centre".

**Status: Audited on 23 Dec 2026 with limits.** Accepted by Suhail. Only section 5 of
`M2/audit/known_weight_test_audit_2026-12-23/AUDIT.md` may be quoted. Its corrections are the notes marked *Audit note*. Nothing was deleted. (Before
the audit this line read: "Recorded. Not audited yet, so no number here may be quoted in a paper.")

Plan: `test_plan.md`, approved on
23 Dec 2026, locked in commit `c041d3a`. Run: once, 23 Dec 2026, 09:07 to 10:22 UTC, no restart (`run_record.md`). Judged by the
locked script `compare_with_predictions.py`; its full output is `comparison_output.txt`.

This is a simulation. It says nothing about Rasuli's own field calibration, because we do not have his signals.

![Applied force and the force read by the calibrated standard model](results/figure_1_force_reading_after_calibration.png)

## 1. Did the machine and the code work?

All 132 checks pass, so the results may be read.

| Check | Limit | Worst case |
| --- | --- | --- |
| Rope: drum travel; direction of the pull | 0.1 mm; 0.001° | 1.5e-10 mm; 5.2e-7° |
| Energy balance | 1e-4 of the swing of stored energy | 4.8e-7 |
| Rope always pulls; bail distance inside its travel | above 0 kN; 5.89 to 10.79 m | 162 kN; 8.49 to 10.01 m |
| Simscape against Python: handle angle; handle position; rope force | 0.001°; 0.1 mm; 50 N | 2.4e-6°; 4.5e-5 mm; 1.03 N |
| Force error of a model that knows every true value | 0.05 kN | 0.0005 kN |
| Exact rule (section 4) on the Simscape data | 1 kg | 4e-11 kg |
| Random shovels that could not be used | 5 % | 0 of 800 |

> *Audit note, 23 Dec 2026 (finding 10).* These are not 132 independent confirmations. Python and Simscape share the choice of physics.

## 2. Part A: one shovel in Simscape

Force errors are the RMS length of the error vector. The known weight is 82.6 kN. All six rows agree with the predictions
within 10 kg and 0.2 kN.

| Shovel and version of the simple model | Known weight, 8,420 kg, reads | Full dipper, 35,000 kg, reads | Force error at the bail | In % of the known weight |
| --- | --- | --- | --- | --- |
| Geometry only, **Rasuli's own form (main case)** | **8,264 kg (-1.9 %)** | 34,315 kg (-2.0 %) | **38.3 kN** | **46 %** |
| Geometry only, better sheave point | 8,415 kg (-0.1 %) | 34,931 kg (-0.2 %) | 8.2 kN | 9.9 % |
| Geometry only, balanced equations | 7,523 kg (-11 %) | 30,168 kg (-14 %) | 21.9 kN | 26 % |
| With drives, Rasuli's own form | 8,013 kg (-4.8 %) | 33,230 kg (-5.1 %) | 72.9 kN | 88 % |
| With drives, better sheave point | 8,119 kg (-3.6 %) | 33,554 kg (-4.1 %) | 65.8 kN | 80 % |
| With drives, balanced equations | 6,481 kg (-23 %) | 22,316 kg (-36 %) | 68.3 kN | 83 % |

- The first two rows both pass the weight check. Their force errors differ by a factor of almost five.
- **With drives the weight check does notice.** A right weight hides mistakes in the geometry. It does not hide drive terms
  as large as our placeholders.
- The good weight depends on the way it is read. The plain mean of the vertical force reads 9,367 kg (+11 %) in the first
  row and would raise an alarm.
- Most of the force error of the first row does not come from the load: 35.3 kN is there with the empty dipper and no
  force at all. For larger digging forces the error in percent is therefore smaller.

  > *Audit note, 23 Dec 2026 (findings 5, 7 and 9).* Smaller only at first, because one part of the error grows with the load. The same 38.3 kN are 38 % of
  > the applied force (100 kN RMS); give both percentages. Most of the error comes from the sheave point, so this is above all a test of that point.

- With the force at the tooth tip, the error of the first row is 38.3 kN if the tip position is known and 43.9 kN if the
  force is assumed at the bail.

## 3. Part B: 400 random shovels

Random numbers from the minute of the approval (202612230850).

![Weight error and left-over force with the empty dipper, each against the force error](results/figure_2_random_shovels.png)

| Shovels and version | Weight right | Of these, force wrong | Middle force error of these |
| --- | --- | --- | --- |
| Geometry only, **Rasuli's own form (main case)** | 168 of 400 | **168 (98 to 100 %)** | 30.2 kN (37 %) |
| Geometry only, better sheave point | 329 of 400 | 190, or 58 % (52 to 63 %) | 8.9 kN (11 %) |
| Geometry only, balanced equations | 23 of 400 | 23 (85 to 100 %) | 17.0 kN (21 %) |
| With drives, Rasuli's own form | 15 of 400 | 15 (78 to 100 %) | 36.0 kN (44 %) |
| With drives, better sheave point | 21 of 400 | 21 (84 to 100 %) | 25.8 kN (31 %) |
| With drives, balanced equations | 0 of 400 | none | none |

In the main case 157 of the 168 are wrong by more than 20 % of the known weight. All 400 forces are wrong in the main
case, with or without a right weight. So the right weight does not cause the wrong force. It just does not reveal it.

> *Audit note, 23 Dec 2026 (findings 3 and 8).* Always give "all 400 forces are wrong" together with "168 of 168", because the second number alone looks
> like a link that is not there. The weight check carried no information. For the point at the outer edge the force is wrong in 57.8 % of the shovels
> with a right weight and in 70.4 % of the others. If the empty reading is subtracted first, as a scale does, the weight is right in 384 of 400 (main case).

**The remedy: move the empty dipper and read the left-over signal as a force. It should be zero.**

| Main case, 400 shovels | Weight check | Force check with the empty dipper |
| --- | --- | --- |
| Rank correlation with the force error (95 % interval) | 0.06 (-0.04 to 0.16) | **0.76 (0.71 to 0.81)** |
| Wrong forces found | 232 of 400 | **392 of 400 (98 %)** |

By the rule of the plan the force check is **useful** (correlation at least 0.5, at least 90 % found). It has two limits:

- **False alarms cannot be judged in the main case**, because there is no shovel with a right force. A check that always
  raises the flag would find 400 of 400. The correlation is the stronger evidence.
- **It is weak near the limit.** For the better sheave point it finds only 99 of 240 wrong forces, with 13 false alarms among
  160 right ones. The weight check finds 50, with 21 false alarms.

> *Audit note, 23 Dec 2026 (finding 6).* "Useful" means better than the weight check, not a proof of right forces. An alarm that always rings would also
> find 400 of 400. At 100 kN most of the force error is already there with the empty dipper, so the check and the error are nearly the same number. With
> larger digging forces the link gets weaker.

## 4. Why it happens

**The weight squares the mistake, the force does not.** For this kind of fit there is an exact rule on the calibration data:
if the model cannot explain a share r of the signal of the known weight, the weight reads low by r × r. The Simscape data
follow it (75.95 kg low in run 2, rule 75.95 kg). A miss of 9.5 % costs only 0.9 % of the weight. The force error grows with
r itself.

> *Audit note, 23 Dec 2026 (finding 4).* **The square rule holds on the calibration data only and must not be used as the explanation.** On the check motion,
> which decides the answer, it would predict 26 kg (middle of the 400 shovels) and the real error is 178 kg, with a rank correlation of 0.02 between the
> two. The next paragraph holds on both motions.

**The fit listens almost only to the hoist.** Moments in N·m and forces in N go into one sum, and here the moment numbers are
about 20 times larger. A mistake in the force along the handle is hardly noticed.

## 5. Check with separate code

`check_numbers_with_separate_code.py` was written after the lock, uses the equations written for the audit of the rope and
rack shovel, and has no influence on the answer. Full output: `separate_check_output.txt`.

1. **Simscape runs:** the same weights and forces to every printed digit.
2. **Random shovels worked out backwards, without a simulation:** the main case is the same (168 right weights, all 168 with a
   wrong force, correlations 0.06 and 0.76, 392 of 400 found). Single shovels differ, by 0.8 kg and 0.2 kN in the middle and by up to
   45 kg and 8.5 kN. In the other cases the counts move a little: 183 of 328 instead of 190 of 329 for the better sheave point,
   and 21 and 30 right weights instead of 15 and 21 with drives. Counts near a limit are therefore not exact.
3. **Every 20th shovel, same signals, separate calibration and force code:** equal within 2e-7 kg and 1e-8 kN. So the
   differences in point 2 come from the motion (exactly as commanded there, simulated here), not from the code.

## 6. What is known already and what looks new

From the novelty check of 23 Dec 2026. "Not found" is not a proof that nobody did it.

- **Known, to be cited and not claimed:** a calibration that fits one quantity need not predict another one (Oliver et al. 2014,
  arXiv 1404.7555; Brynjarsdottir and O'Hagan 2014). Unequal units change a robot calibration (Yang et al. 2026, arXiv 2603.14656). The
  rule of section 4 is textbook least squares. Checking for zero force with nothing touching is standard in robotics.
- **Closest work:** Werner et al. 2025, Construction Robotics (arXiv 2510.11574), a 25 t excavator with a hanging weight of 580 kg. As
  payload the mean error is 5.7 kg. As bucket force the mean reading is 6,183 N instead of 5,690 N. The two were measured in
  different ways, the load was swinging, and the authors do not compare them. It is a hint from a real machine, not proof.
- **Not found so far:** the statement itself for digging machines, the square explanation of why a weight check misses force
  errors, how often it happens over many machines, and a test of the empty-dipper force check as the remedy.

> *Audit note, 23 Dec 2026 (finding 13).* "The square explanation" is taken back (see section 4). What still looks new: the statement for digging machines,
> that the answer depends on the sheave point, and the comparison of the two checks.

## 7. Limits

- **Simulation only.** Simscape and Python solve the equations separately, but the same author chose the physics of both. The
  close agreement shows that the code is right, not that a real shovel behaves like this.
- **Not Rasuli's machine.** Sheave, pinion, offsets and tooth tip come from the WK-20 and the drive terms are placeholders. The masses
  and the friction were found by Rasuli with the simple model, so they are not measured values.
- **The shares belong to the ranges in the plan**, not to the shovels that work in mines.
- **The Simscape weight is close to its limit** (1.85 % against 2 %), and the better sheave point is close to the force limit (8.20 against
  8.26 kN). The answer for the main case does not hang on the force limit: 157 of 168 also exceed twice that limit.
- **A trial with 100 other random shovels was seen before the plan was approved**, so the outcome of Part B was likely, not open.
- **Left out:** sensor noise, play in the rack, rope weight, swing of the house.

## 8. What would make this stronger

1. An audit of this experiment, before any number is quoted.
   *(Audit note, 23 Dec 2026: done.)*
2. A second type of machine, such as an excavator or a robot arm.
3. Real data with a measured force.
