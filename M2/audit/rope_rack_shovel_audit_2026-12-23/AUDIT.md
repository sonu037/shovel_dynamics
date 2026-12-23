# Audit of the rope- and rack-driven shovel experiment

**Accepted by Suhail on 23 December 2026, 08:26 UTC (section 6).** Tree audited: `09a2cc7`. The draft (`b64ff4b`) changed nothing outside
this folder; the corrections of section 4 were made after the decision. No MATLAB run was made for this audit.

Experiment: `M2/experiments/09_rope_rack_plant/rev1/` (registry id G1). Calculations that go beyond a recomputation are marked
*diagnostic*. They were made after the run and were not planned. They explain a saved number and may not be quoted.

## Verdict

1. **The numbers are right.** Separate code, written from the equations of motion up, gives the load errors, the calibration results and the motor-encoder results of `RESULTS.md` again from the raw Simscape signals. Three printed values are off by one in the last digit through double rounding (finding 13).
2. **One conclusion does not hold as written: with drive terms as large as the placeholders "the calibration itself fails"** (force scales 0.45 and 0.32, 41 to 49 kN). Most of that collapse comes from a choice in our own fitting script that neither the plan nor the results mention. It is not Rasuli's method, although the script calls it that (finding 1).
3. **The main result stands:** a load at the bucket lip that is read as a load at the bail gives a large error, and calibrating with a known weight at the bail does not remove it. The printed "24 %" is one case of a simple formula, and the formula is what should be reported (finding 4).
4. No new MATLAB run is needed to correct the record. The calibration question needs a new plan before it can be quoted.

| Part of the experiment | Numbers reproduced? | Proposed status |
|---|---|---|
| Load read at the wrong point; terms left out; force along the handle and moment about the shaft; motor encoders | Yes | **Audited**, with the limits of section 5 |
| Calibration (question 3, prediction P4, claims row "calibration and the load point") | Yes | stays **Recorded, not quotable**, wording corrected |

**A limit of this audit:** the same author (Claude) wrote the plan, the model, the prediction and this audit. The checks share no code with
the project, except where stated, but they are not a second person's review.

---

## 1. Files and timeline

| Check | Result |
|---|---|
| Plan approved by Suhail (typed yes, 05:38:58 UTC) against the locked plan | only the status text, the build note and the new file names differ |
| Predictions made before the run | yes: committed on 22 Dec, 12:22 UTC (`fd7956f`); lock `ba9da27` on GitHub at 06:49, run from 06:51 UTC on 23 Dec |
| The 20 locked files | unchanged at `09a2cc7` |
| The 13 result files | MD5 equal to those printed in `run_log.txt` |
| Repository state at the run | clean, at the lock commit |
| Runs | one, no restart, no rerun |

## 2. Recomputation

    python -I recompute_from_signals.py        (Python 3.13.18, numpy 2.5.5, sympy 1.14.0; imports nothing from the project)

| Check | Result |
|---|---|
| Positions, speeds and accelerations saved by Simscape agree with each other (numerical derivatives, all 13 runs) | within 3.1e-3 of the peak |
| Rope force from the hoist drive against the pull logged at the bail | within 0.94 N |
| Force along the handle; moment about the shipper shaft | within 0.61 N; 8.19 N m |
| Wrong load point, left-out terms, calibrated standard model, motor encoders | equal to the output of the locked script to 0.001 kN; three values were then rounded twice in `RESULTS.md` (finding 13) |
| Gate table of `RESULTS.md` | agrees with `comparison_output.txt`; of the gates only the forces above were recomputed here |
| Calibrated rope-and-rack model | inertia +0.016 %, all others within 0.008 %, as printed |

While writing the audit I found one mistake in **my own audit code**: it chose the wrong side of the sheave when the bail is almost under it. This touches only the
check of the older motion E0. After the correction it gives the project's 44 %, and the results above did not change.

## 3. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used; **minor** = record keeping or wording.

### Calibration

| No. | Severity | Finding |
|---|---|---|
| 1 | **Critical** | **The collapse of the calibration is mostly our own weighting.** `predict_load_errors.py` divides every moment equation by the distance shaft to bail (about 9 m) before the least-squares fit. Rasuli's equations (88) to (90) do not. The function text calls the fit "Rasuli's method"; the plan and `RESULTS.md` do not mention the division. *Diagnostic*, drive terms at placeholder size, sheave at the rim: with undivided equations the force scales are 0.90 and 0.77 (not 0.45 and 0.32), the known weight of 82.6 kN is read as 73.9 kN (not 37.1), and the error on the loaded runs is about 30 / 16 kN in F_x / F_y (not 41 to 49). Shown twice: with my code and with the project's own `calibrate()` (`confirm_with_project_code.py`). What remains true: unknown drive terms of this size still leave a large error after calibration. |
| 2 | Major | **A bad reading of the known weight was left out.** `RESULTS.md` reports that the calibrated model with the sheave at the rim reads the known weight 0.3 % off. With the sheave at its centre, which is what Rasuli's equations use *[correction 23 Dec 2026, after the audit of the known-weight test, finding 1: not supported by the thesis, whose Figure 43 draws the point on the rim; the numbers do not change]*, the same fit reads 73.2 kN instead of 82.6 kN, 11 % low. Both belong in the text. *Diagnostic*: with Rasuli's undivided equations and weighing formula (96), the centre model reads 8,350 kg for 8,420 kg, close to the field values of the thesis (8,310 kg and 8,340 kg), while its load error with the load at the bail (run 4) is 31 / 20 kN. If a planned test confirms this, it is the most useful sentence of the whole experiment: a correct weight does not prove that the forces are correct. |
| 3 | Major | **"The sheave radius matters most" depends on which point stands for the sheave.** It is true for the centre of the sheave, before and after a calibration. With the outermost point it is the smallest geometry term (1.4 / 0.2 kN before a calibration, *diagnostic*). What a calibration changes is the size of the terms. *Diagnostic*, geometry layer, one term left out, then calibrated with our weighting, load at the bail (run 4): sheave taken at the rim 1.5 / 1.3 kN, rack moment 5.2 / 9.6 kN, offsets 9.4 / 9.2 kN, sheave taken at the centre 20.5 / 23.7 kN. The rack moment grows from 1.6 / 3.0 kN and is then, in F_y, as large as the offsets. A paper needs the sizes after a calibration, from a planned test. |

### Load point and contact-free quantities

| No. | Severity | Finding |
|---|---|---|
| 4 | Major | **"24 %" is one case.** The error is exact geometry: the force across the handle is wrong by the moment of the load about the bail divided by the distance shaft to bail, here (1.189 F_along + 2.318 F_across) / s. The force along the handle stays right. Depending on the direction of the load, the error lies between −31 % and +31 % of the load; it is zero when the load acts along a line 27° from the handle. The largest size is 26 to 31 % over the travel in the runs. A reviewer will derive this in five lines, so the formula should come first and the 24 % as an example. |
| 5 | Major | **"Right without knowing the contact point" (0.6 N) needs a perfect model.** *Diagnostic*: the calibrated standard model has 5.1 kN error in the force along the handle (of 61 kN RMS) and 31 kN m in the moment (of 909) with the sheave at the rim; 24 kN and 160 kN m with the sheave at the centre. The two quantities do not depend on the contact point, but they do depend on the model. |

### What the evidence is

| No. | Severity | Finding |
|---|---|---|
| 6 | Major | **The masses and friction "of Machine A" are not measured values.** Rasuli identified them with the same standard model that this experiment tests, and the static and dynamic results of the thesis differ (56,960 and 54,300 kg; centre of mass 3.27 and 2.82 m). Correct wording: "identified by Rasuli with the standard model". |
| 7 | Major | **Wrong evidence class for the wrong-load-point rows.** There the estimator has the same equations as the shovel model, so these rows check algebra (VER-IND). The left-out terms, the standard model and the motor encoders may stay VAL-SIM. None of this is validation on a machine. |
| 8 | Minor | **"132 of 132 checks" is not 132 independent confirmations.** Once the signals pass gate G7, the load errors move by at most 43 N (tried on runs A5 and B5), and the tolerance is 50 N. So predictions P1 to P3 could hardly fail any more. The count should always be given with this remark. |
| 9 | Minor | **Motor encoders "almost enough" assumes a good zero.** The drum was zeroed against the handle with the empty dipper hanging on the rope, which hides 34 mm of stretch. *Diagnostic*: zeroed on a slack rope the error is 1.2 / 0.6 kN instead of 0.30 / 0.26, and the handle angle is wrong by up to 0.41° instead of 0.17°. Noise, encoder steps and play are not included. |
| 10 | Minor | **E0 cannot be driven by a rope: confirmed.** Own calculation: 44 % of the cycle with a pushing rope, 41 % outside the handle travel, least distance 0.43 m. Two details are missing from the claims row: it uses the WK-20 sheave, offsets and pinion, and for another 24 % of the cycle the bail would be inside the sheave. With a point sheave and no rack the first number is 50 %. The conclusion is the same. |
| 11 | Minor | Limits missing from the text: there is no second run with the known weight on another motion; Rasuli left out lowering with reduced hoist field and digging; 5.89 m is an offset of the laser sensor in the thesis that we use as the lower end of the travel. The 1995 thesis on the P&H 2300XPA was not checked again in this audit. |
| 13 | Minor | **Three values were rounded twice** in `RESULTS.md` and the claims row: 5.51 should be 5.50 (offsets, F_y), 0.52 should be 0.51 (motor encoders with drives, F_x), 0.18° should be 0.17° (largest handle angle error). |

### Novelty

| No. | Severity | Finding |
|---|---|---|
| 12 | Major | **No part is shown to be new yet.** The formula of finding 4 is elementary statics. Sheave wrap, rack and motor inertia are in US patent 8,311,970. Moving contact of the rope on the wheels is in [Yang et al. 2026](https://consensus.app/papers/details/w:47fd126d-abea-4111-979e-2531b825c54e/?utm_source=claude_desktop). Payload estimation on rope shovels is in [Rasuli et al. 2014](https://consensus.app/papers/details/w:836f001b-6a3b-45a0-86ac-ec31e87cd7fe/?utm_source=claude_desktop), [Valenzuela Guzman et al. 2016](https://consensus.app/papers/details/w:d4370e2c-4c62-4442-b4a0-04a771293ae4/?utm_source=claude_desktop) and [Bi et al. 2019](https://consensus.app/papers/details/w:ba67ad77-2a70-4692-b0df-bbe41a1d9e49/?utm_source=claude_desktop). Force and payload with a calibrated model on hydraulic excavators is in [Werner et al. 2025](https://consensus.app/papers/details/w:36031db6-b061-4817-9e63-0640e42722a3/?utm_source=claude_desktop). Only abstracts were read. None of them reports what a known-weight calibration hides about the digging force, which makes finding 2 the best candidate for a new contribution. That is a lead, not a novelty claim. |

## 4. Lines to correct (applied on 23 December 2026 after the decision, as dated notes; nothing deleted)

| Where | Printed | Should be | Finding |
|---|---|---|---|
| `RESULTS.md` Q3, 3rd point; claims row "calibration and the load point" | "the calibration itself fails: 41 to 49 kN … scales 0.45 and 0.32 … read as 37.1 kN" | "with our weighting of the equations (moment rows divided by the distance shaft to bail, not Rasuli's) the fit collapses; this must not be read as a property of the calibration method" | 1 |
| `SPEC.md` section 9, reading of P4 | the same sentence | dated note that points to this audit; the predicted numbers stay | 1 |
| `RESULTS.md` Q3, last point | known weight 0.3 % off (sheave at the rim) | add: 11 % low with the sheave at the centre | 2 |
| `RESULTS.md` Q2; `research_log.md`, key result | sheave radius is the largest geometry term | add: with the sheave taken at its centre; the sizes hold before any calibration | 3 |
| `RESULTS.md` Q1; claims row "load error by cause" | "24 % of the load's RMS" | put the formula first, with its range | 4 |
| `RESULTS.md` Q1 and section 5; claims row "without the contact point" | "come out right" | add "if the model of the machine is right" | 5 |
| `RESULTS.md`, introduction | "masses and friction are those of Machine A" | "identified by Rasuli with the standard model" | 6 |
| `RESULTS.md` section 3 | wrong contact points VAL-SIM | VER-IND | 7 |
| `RESULTS.md`, outcome and Q4; claims row on E0 | | add the remarks of findings 8, 9 and 10 | 8, 9, 10 |
| `RESULTS.md` Q2 and Q4; claims row "load error by cause" | 5.51; 0.52; 0.18° | 5.50; 0.51; 0.17° | 13 |

## 5. What may be quoted

All in simulation, without sensor noise, for sine loads of 100 kN and slow motions; sheave, pinion, offsets and tooth tip of another machine (WK-20).

- A load at the tooth tip that is read as a load at the bail leaves the force along the handle right. The force across the handle is wrong by the moment of the load about the bail divided by the distance from the shipper shaft to the bail. In the run this is 9.9 kN in F_x and 17.1 kN in F_y (RMS) for loads of 70.7 kN RMS in each direction.
- If the contact point moves by 1 m and the tooth tip is assumed, the error is 2.3 and 3.9 kN RMS.
- **Before any calibration**, leaving out one term costs, in F_x / F_y: sheave taken at its centre 45 / 6.6 kN, offsets 9.2 / 5.5 kN, rack moment 1.6 / 3.0 kN.
- With exact motor encoders, zeroed against the handle with the empty dipper, rope stretch costs 0.3 kN in each direction (geometry layer).

Not quotable: every calibration number, every drive-term number (the sizes are placeholders), every *diagnostic*, and any statement about Machine A or about Rasuli's calibration.

## 6. Decision

Suhail, typed "yes" in the project thread, 23 December 2026, 08:26:20 UTC. Question: "Do you accept the audit draft? If you type "yes", I will add the corrections as dated notes, mark the experiment Audited except for the calibration part, and push everything
to the working branch on GitHub."

Applied: the notes in `RESULTS.md` and `claims.md`; status **Audited** in `registry/EXPERIMENTS.csv`, with the calibration part held back; one status line in `registry/PAPERS.md`; an entry in `research_log.md`.

Two lines of section 4 were handled differently:

- `SPEC.md` was **not** edited. It is one of the 20 locked files and says itself that it is not edited after the lock. Its note stands in `RESULTS.md`, question 3.
- The key result in `research_log.md` already says "and nothing is calibrated", so it needed no correction.

**Second reading before the push** (08:30 UTC). It found two slips, corrected above; the version Suhail accepted is `b64ff4b`. Finding 4 gave the range as −7 to +31 %, because the table in `diagnostics_output.txt` covers only half of the
directions; a load in the opposite direction gives the opposite sign. Finding 3 said that the sheave radius matters most only before a calibration; its own numbers show that the choice of the sheave point decides this, not the calibration.
No status, no quotable number and no other finding changed.

## 7. Follow-up (nothing starts without a plan approved by Suhail)

A plan for the calibration question (findings 1 to 3): Rasuli's own form of the fit, with the known weight also on a motion that the fit has not seen. The old runs have been looked at, so a quotable answer needs new runs.
