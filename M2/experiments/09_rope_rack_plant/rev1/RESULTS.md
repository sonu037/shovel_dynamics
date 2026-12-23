# Rope- and rack-driven shovel model: results

**Experiment** G1 of the master plan, new experiment. Spec `SPEC.md`, locked in commit `ba9da27`.
**Run** once, 23 Dec 2026, 06:51:22 to 07:48 UTC, MATLAB Online R2026b Update 2, clean repository at the lock
commit. No restart. Signals and console committed unchanged in `4eb2884` (`results/`, 13 cases and `run_log.txt`).
**Judged** by the locked script `compare_simscape_with_python.py`; its full output is `comparison_output.txt`.

**Status: Audited on 23 Dec 2026, except question 3 (calibration), which stays Recorded and may not be quoted.**
The audit is `M2/audit/rope_rack_shovel_audit_2026-12-23/AUDIT.md`. Only its section 5 may be quoted. Its corrections are
the notes marked *Audit note* below. Nothing was deleted. (Before the audit this line read: "Recorded. Not yet
audited, so not yet quotable in a paper.")

**Outcome: all 132 checks pass. Every gate holds in all 13 cases and every prediction P1 to P6 holds.**

> *Audit note, 23 Dec 2026 (finding 8).* These are not 132 independent confirmations. Once the signals pass gate G7,
> the load errors move by at most 43 N (tried on runs A5 and B5) and the tolerance is 50 N, so P1 to P3 could hardly fail.

All numbers are simulation numbers. The masses and the friction are those of Machine A (Rasuli). The sheave,
the pinion, the offsets, the tooth tip, the rope and the drives are **not** Machine A's (spec, section 6).

> *Audit note, 23 Dec 2026 (finding 6).* The masses, the centre of mass and the friction are not measured values either.
> Rasuli identified them with the standard model that is tested here.

![Errors of the load estimate for each missing piece](results/figure1_load_errors.png)

## 1. Is the model right? (gates)

| Gate | Limit | Worst of the 13 cases |
|---|---|---|
| G1 rope: drum travel; direction of the pull | 0.1 mm; 0.001° | 1.4e-10 mm; 5.5e-7° |
| G2 rack: crowd travel | 0.01 mm | 4.4e-12 mm |
| G3 run Z gives the M1 equations | 1e-5 of the peak | 8.1e-9 |
| G4 energy balance | 1e-4 of the swing | 3.5e-7 |
| G5 rope always pulls; handle inside its travel | > 0 kN; 5.89 to 10.79 m | 136.2 kN; 8.42 to 10.08 m |
| G6 load; contact point | 0.1 N; 0.01 mm | 1e-10 N; 1.8e-12 mm |
| G7 against the Python prediction: q3; d4; rope force | 0.001°; 0.1 mm; 50 N | 2.1e-6°; 3.9e-5 mm; 0.76 N |

So the Simscape shovel is the machine described in the spec, and with the two offsets set to zero it falls back
to the M1 equations of all earlier work.

## 2. Answers

RMS over the 48 s window, kN. The load is a 100 kN sine in x and in y, which is 70.7 kN RMS each.

**Q1. What can the two drives say about a force at the bucket lip?**

- Two quantities come out right **without knowing where the load acts**: the force along the handle (largest
  error 0.6 N) and the moment about the shipper shaft (8.2 N m).
- Splitting the load into F_x and F_y needs the contact point. With the right point the largest error is 0.6 N.

| Load acts at | Estimator assumes | F_x | F_y | Largest F_y |
|---|---|---|---|---|
| tooth tip | bail | 9.90 | **17.10** (24 % of the load's RMS) | 31.4 |
| tooth tip | 0.3 m too far out | 0.92 | 1.78 | 2.8 |
| tooth tip | 0.3 m too high | 0.45 | 1.53 | 2.9 |
| moving by 1 m | tooth tip | 2.26 | 3.85 | 9.1 |
| moving by 1 m | bail | 7.56 | 14.10 | 29.9 |

> *Audit note, 23 Dec 2026 (findings 4 and 5).* The 24 % is one case of a simple rule. The force along the handle stays
> right. The force across the handle is wrong by the moment of the load about the bail divided by the distance s from
> the shipper shaft to the bail, here (1.189 F_along + 2.318 F_across) / s. Depending on the direction of the load, the
> error is between -31 % and +31 % of the load. The two quantities that need no contact point are right only if the
> model of the machine is right.

![The same measurements read with the right and the wrong load point](results/figure2_load_over_time.png)

**Q2. Which missing piece of the rope and rack matters most?** One term left out, everything else true:

| Left out | F_x | F_y | Sizes rest on |
|---|---|---|---|
| Sheave radius (sheave taken as a point) | **44.95** | 6.62 | geometry of another machine |
| Offsets of bail and mass from the handle line | 9.16 | 5.51 | geometry of another machine |
| Rack moment | 1.56 | 3.01 | geometry of another machine |
| Drive losses | 9.80 | 24.82 | placeholders |
| Inertia of the crowd drive | 22.15 | 11.55 | placeholders |
| Inertia of the hoist drive | 1.69 | 7.55 | placeholders |

> *Audit note, 23 Dec 2026 (findings 3 and 13).* The sheave radius is the largest geometry term when the sheave is
> taken at its centre, as here. Taken at its outermost point it is the smallest (diagnostic of the audit). The sizes hold **before any
> calibration**; a calibration changes them (audit, finding 3). The offsets, F_y, are 5.50 kN, not 5.51 (rounded twice).

**Q3. Does a calibration with a known load hide the missing structure?**

- Geometry only (layer A): mostly yes, if the sheave point is chosen well. With the outermost point of the
  sheave the calibrated standard model is within 5.3 / 2.6 kN (F_x / F_y) for a load at the bail. With the
  sheave centre it is not: 18.2 / 19.1 kN.
- It does **not** hide the load point. The same well-calibrated model reads a lip load as a bail load with
  8.4 / 17.5 kN error. Told the lip, it has 4.6 / 3.6 kN.
- With drive inertia and losses as large as the placeholders (layer B) the calibration itself fails:
  41 to 49 kN on loaded runs. The fitted force scales are 0.45 (hoist) and 0.32 (crowd), and the known load of
  82.6 kN is read as 37.1 kN. This says how much depends on unknown drive data. It does not say that Rasuli's
  calibration failed: his results fit small drive terms better (spec, section 9, P4).

> *Audit note, 23 Dec 2026 (finding 1).* **The sentence "the calibration itself fails" must not be used.** Our script
> `predict_load_errors.py` divides the moment equations by the distance shaft to bail before the fit. Rasuli's equations
> (88) to (90) do not, and neither the plan nor this file said so. Most of the collapse to 0.45 and 0.32 comes from this
> weighting. It is not a property of the calibration method. All calibration numbers of question 3 were obtained with it
> and are held back until a new, approved plan has tested the question. `SPEC.md` (section 9, P4) contains the same
> sentence. It is a locked file and is not edited, so this note applies to it as well.

- A calibrated model with the rope and rack in it finds all masses, offsets, losses and force scales within
  0.004 %. The inertia I_zz comes out 0.016 % off and the joint friction within 0.008 % (reported without a bound,
  as the spec says). There is no noise in this test, so it shows only that the values can be found in principle.
- Seen after the run, not predicted: in layer A the well-calibrated standard model reads the known load itself as
  82.3 kN, 0.3 % off, on the data it was fitted to. A good reading of a known weight at the bail therefore does not
  show that a load at the lip is read correctly.

> *Audit note, 23 Dec 2026 (finding 2).* This is the case with the sheave at its outermost point. With the sheave at its
> centre, as in Rasuli's equations, the same fit reads the known load as 73.2 kN instead of 82.6 kN, 11 % low.
>
> *Correction, 23 Dec 2026, from the audit of the known-weight test (finding 1):* "as in Rasuli's equations" is not supported by the thesis. It gives
> only the distance from the saddle block to the sheave, and its Figure 43 draws the point on the rim. The numbers do not change.

**Q4. Are motor encoders enough for the position?** Almost. Rope stretch adds 0.30 / 0.26 kN in layer A and
0.52 / 0.74 kN in layer B. The handle angle is then wrong by up to 0.18°, and its rate by 0.92 to 0.94 mrad/s RMS.
The rate error scales with the rope stiffness, which is an estimate.

> *Audit note, 23 Dec 2026 (findings 9 and 13).* "Almost" assumes that the drum is zeroed against the handle with the empty
> dipper hanging on the rope, which hides 34 mm of stretch. Two values were rounded twice: 0.52 is 0.51 kN, 0.18° is 0.17°.

## 3. What this shows, and what it does not

- **The agreement to the third decimal is agreement between two programs that solve the same physics.** Simscape
  got its own rope geometry, joints and solver, but the choice of physics is by the same author (Claude) as the
  prediction. It proves that the equations are right for the machine described. It is not evidence that a
  real shovel behaves like this.
- The zero error of the full estimator is a check of the code, not an accuracy. Evidence class: gates and the full
  estimator VER-IND; the standard model, the wrong contact points and the motor encoders VAL-SIM.
  *(Audit note, 23 Dec 2026, finding 7: the wrong contact points are VER-IND, because the estimator has the same equations
  as the shovel model.)*
- The **order** of the geometry terms rests on the sheave, pinion and offsets of the WK-20, in the spec's own
  words "another machine". The drive rows are illustrations: a 1995 thesis on the P&H 2300XPA points to a hoist
  drive inertia up to ten times larger (spec, section 6).
- No sensor noise, no encoder steps, no play between rack and pinion, no payload mass, sine loads only, one
  motion family.
- The physics terms themselves are known (spec, section 2). A novelty search is needed before a paper claims the
  sizes or the load-point result as new.

## 4. Independent check

`independent_check.py` was written after the run. It starts from Newton's laws, uses none of the project's functions
and reads the Simscape signals directly. It gives the same RMS values to 0.001 kN for the right contact point, the
wrong contact point and all six left-out terms (`independent_check_output.txt`).

## 5. What it means for the next steps

1. State the assumed contact point wherever F_x and F_y are reported. Report the force along the handle and the
   moment about the shipper shaft as well, because they do not depend on it.
   *(Audit note, 23 Dec 2026, finding 5: they still depend on a correct model of the machine.)*
2. The most useful missing data of the field machine are the motor inertias and gear ratios, the drive losses, and
   the sheave and pinion diameters.
3. The motion E0 of the earlier experiments cannot be driven by a rope on this machine (spec, section 3; note in
   `claims.md`). New experiments use the motions of this spec.
