# G1: a rope- and rack-driven shovel model, with the load at the bail and at the bucket lip

**LOCKED** on 23 Dec 2026, before the smoke check and the run (section 11, step 4). **APPROVED** by Suhail,
23 Dec 2026 05:38 UTC (typed "yes" in the project chat), in the version of commit 73e65a1 (SHA-256
`789db0ffdb1f0a2dd26fe1e67ebc0af22a6a45c0eff859eb32770581d8cdc1e6`). The MD5 of every file the run depends on
is in `locked_files_md5.txt`. The numbers below are design calculations and predictions. They are not results
and must not be quoted as results. This file is not edited after the lock; results go in `RESULTS.md`.

> **Build note of 23 Dec 2026.** Built on MATLAB Online, MATLAB 26.2.0.3468271 (R2026b) Update 2, receipt
> `M2/model/rope_rack_shovel_build_receipt.txt`. The build checks G0 to G3 pass on 12 s of runs A5, B5 and Z,
> and so do G4 to G6 (`build_check_console.txt`; its line "A1 ... FAIL" only says that no lock list existed yet).
> Three things were settled during the build. No value, run, gate or prediction of this file changed.
>
> 1. Simscape wants the y axis of the rack frame to point to the pinion, and it meshes the teeth at an absolute
>    angle. The rack frame is therefore turned by 180° about x and shifted by R_p (q3 + π) − d4 of the start
>    pose along the handle, so that the pinion angle is zero at the start. The rack line stays R_p above the
>    shaft, as in section 7. Without this the model does not assemble.
> 2. The canvas was redrawn: hoist rope, crowd rack, handle and dipper, and load are one block each. On 12 s of
>    run B6 the first and the tidy drawing agree within 4e-7 of the peak in every force and within 3e-6 in the
>    accelerations, which is the size of the solver error.
> 3. The console of the build check shows the rope force range of these 12 s. It was compared with the Python
>    prediction: 235.4 to 476.8 kN in run A5, 234.2 to 489.0 kN in B5 and 259.2 to 465.3 kN in Z, the same in
>    both to the printed digit. Nothing was changed because of it.

> **Note of 23 Dec 2026, file names only.** After the approval Suhail asked for plain file names instead of
> codes (05:42 UTC). The files were renamed and the references in this text updated. No value, run, gate,
> prediction or step changed; the renamed design scripts print the same output as before,
> byte for byte. "G1" stays as the experiment's number in the master plan and the registry.
>
> | Name in the approved version | Name now |
> |---|---|
> | `design/g1_model.py` | `design/rope_rack_shovel_model.py` |
> | `design/g1_checks.py`, `_output.txt` | `design/check_model_equations.py`, `_output.txt` |
> | `design/g1_envelope.py`, `_output.txt` | `design/check_rope_can_drive_motion.py`, `_output.txt` |
> | `design/g1_predict.py`, `_output.txt` | `design/predict_load_errors.py`, `_output.txt` |
> | `design/g1_figures.py` | `design/draw_figures.py` |
> | `design/g1_fig1_geometry.png` | `design/figure1_machine_geometry.png` |
> | `design/g1_fig2_predicted_errors.png` | `design/figure2_predicted_load_errors.png` |
> | `M2/model/G1_RopeRack_Plant.slx` (planned) | `M2/model/rope_rack_shovel.slx` |
> | `M2/scripts/build_G1_RopeRack_Plant.m` (planned) | `M2/scripts/rope_rack_shovel/build_rope_rack_shovel_model.m` |

**Plan:** master plan of 19 Dec 2026, Phase 3, item G1, run kind R2 (new experiment), MATLAB Online,
papers A and B. **Protocol:** `RESEARCH_PROTOCOL/`. **Format:** as `08_held_out/hload/SPEC.md`.

![Geometry](../design/figure1_machine_geometry.png)

## 1. Why

**The gap.** In every model so far (M1 to M4) a motor turns the saddle joint directly, and the plant and
the estimator use the same equations. On a real rope shovel nothing turns the saddle. A hoist rope pulls
the dipper over the boom-point sheave, and a pinion pushes a rack under the handle. This is open
critical finding M1-01, and the reason finding M1-03 still forbids the word "validation"
(`M1/audit/M1_findings_status_2026-12-20/STATUS.md`).

**The load point.** Every earlier test puts the load at the bail. A digging force acts at the bucket
lip, about 2.3 m further along the handle and 1.2 m below the bail (section 6). Horizontal and vertical
force are both included from the start.

**Questions**

1. **Q1. Where the load acts.** What can the two drives tell us about a force at the lip when the contact
   point is known, wrong, or moving?
2. **Q2. The missing structure.** How large is the load error of the standard two-joint model when the
   machine is really driven by a rope and a rack, and which missing term matters most?
3. **Q3. Calibration.** If the standard model is calibrated on this machine with a known load, as Rasuli
   did, does the calibration hide the missing structure? Does it still work on another motion and with the
   load at the lip?
4. **Q4. Motor encoders.** If q3 and d4 come only from the motor encoders, how much error does the rope
   stretch add? (Also needed by the sensor noise study.)

## 2. The physics, and what is expected

Frame: origin O3 at the shipper shaft, x outward, y up. Unit vectors along the handle **u** and normal to
it **n**. A handle point is (s, h): s along **u**, h along **n**.

**Load.** With F_along = F_x cos q3 + F_y sin q3 and F_perp = −F_x sin q3 + F_y cos q3, a force at the
contact point (s_t, h_t) gives

    Q3 = s_t F_perp − h_t F_along = M_O      (moment of the load about O3)
    Q4 = F_along                              (force of the load along the handle)

So the two drives always give **the moment M_O and the along-handle force F_along, wherever the load
acts**. Splitting them into F_x and F_y needs the contact point. If the assumed point is wrong by
(δs, δh), F_along stays right and

    error of F_perp = (δh F_along − δs F_perp) / (s_t + δs)

Two measurements cannot give three unknowns (F_x, F_y and the contact point). An estimator that reports
F_x and F_y must therefore state the contact point it assumes.

**Rope.** T is the rope force, **e** the unit vector from the bail to the point where the rope touches the
sheave, α3 the angle from **u** to **e**. The rope adds T (s sin α3 − h_b cos α3) to Q3 and T cos α3 to Q4.
The rope can only pull, so T must stay positive.

**Rack.** The pitch line lies R_p above the shaft. No slip gives the crowd travel x_c = d4 − R_p q3. So the
rack force F_c adds F_c to Q4 and also **−R_p F_c to Q3**: the crowd drive turns the handle a little. This
term is missing from our earlier plan and from the force balance in Rasuli's thesis (eqs 55 to 60),
although his kinematics have it (eqs 43 to 46).

**When the two drives can separate the load.** The map from (T, F_c) to (Q3, Q4) has determinant
s sin α3 + (R_p − h_b) cos α3, which is the lever arm of the rope about the rack pitch point. It is 7.06
to 9.36 m on the test motion. It passes through zero when the handle points at the sheave.

**Handle and dipper.** The M1 equations, plus the centre of mass at a height h_M above the line through O3:
gravity torque M_d g (r cos q3 − h_M sin q3) and the inertia coupling −M_d h_M.

**Drives.** Reflected masses M_h (hoist) and M_c (crowd), and losses proportional to the drive force.
Rope stretch: T = T0 + K × stretch + C × stretch rate.

**Known before, and not claimed as new:** the sheave wrap, the rack kinematics and motor inertia are in
US patent 8,311,970 B2 (eqs 43, 49 to 51, 112). The statement "two joint measurements cannot locate a
contact" is elementary. What this experiment adds is the size of each effect on a shovel load estimate, for
both force components and for the load at the lip. A novelty search is needed before any paper claims it.

## 3. An earlier motion that a rope cannot drive

Design check `design/check_rope_can_drive_motion.py` (statics, Machine A geometry):

| Motion | q3 | s (bail) | Can the rope drive it? |
|---|---|---|---|
| **E0** (used in P02, P03, P06, P08B, HLOAD, M3 and M4) | 30° to 60° | 8.25 to 12.25 m | **No.** The handle becomes parallel to the 45° boom and passes the sheave (9.21 m). For 44 % of the cycle the rope would have to push, and for 41 % s is beyond the handle's 10.79 m limit |
| E1 | −21° to −3° | 8.55 to 9.10 m | Yes, rope force 361 to 378 kN |
| C, D (new, section 5) | −40° to 0° | 8.5 to 10.0 m | Yes, rope force 333 to 416 kN without load |

The E0 results stay correct as checks of the equations. They should not be described as a motion of a real
shovel (`MS02P08B_SPEC.md` calls E0 the "digging envelope", which is wrong for this machine). This needs a
dated note in the claims table and in both papers, whatever happens to this spec.

## 4. Quantities

- **Independent (varied on purpose):** the load case; the contact point; the plant layer (section 5); the
  estimator (full, one term left out, standard, calibrated); the sensor set (handle sensors, motor encoders).
- **Dependent:** bias, RMS and largest error of F_x, F_y, F_along and M_O over the window; the q3 rate error
  of the motor encoders.
- **Controlled:** Machine A masses, friction law, controller, solver, window, load size and frequencies.
- **Baseline:** the full-structure estimator with true values (error must be zero), and run Z, where the
  plant must reproduce the M1 equations.

**Estimators**

| Name | What it knows |
|---|---|
| Full | every term of section 2, true values |
| Left out | full, with one term removed |
| Standard, sheave centre | Rasuli's structure: M1 equations, sheave as a point at its centre, no rack moment, no offsets, no drive inertia or loss, load at the bail |
| Standard, sheave rim | the same, with the point moved to the outermost point of the sheave. This is the best case for the standard model |
| Calibrated standard | least squares on runs 1 and 2 for M_d, c, I_zz, friction and two force scales (his K_H and K_C) |
| Calibrated rope and rack | the same data; also fits h_M, M_h, M_c and the two losses. R_s, R_p, h_b and L_BS come from drawings |

The full and the calibrated rope-and-rack estimators have the same structure as the plant. Their zero error
is a check of the code, **not evidence of accuracy**. Only the results of the standard model, the wrong
contact points and the motor encoders count as VAL-SIM.

## 5. Experimental matrix (fixed before execution)

All motions repeat every 48 s (ω0 = 2π/48 rad/s) and stay in the field range of Rasuli's Figures 46 to 50
(thesis pp. 83 to 85) and near his limits of about 1 m/s rope speed and 0.7 m/s crowd speed.

- **C (calibration):** q3 = −20° + 20° sin(ω0 t), d4 = 7.75 + 0.75 sin(4 ω0 t) m.
- **D (held out):** q3 = −20° + 20° sin(2 ω0 t), d4 = 7.75 + 0.75 sin(3 ω0 t) m.
- **Load XY:** F_x = 100 kN cos(7 ω0 t), F_y = 100 kN sin(5 ω0 t). Test shapes, not a digging-force model.
- **Known load:** 8,420 kg × g downward at the bail (Rasuli's known load), applied as a weight only.
- **Moving contact:** the point slides from the tooth tip 1.0 m back along the handle and returns, every
  12 s. A test shape; no source gives the real path.

| Run | Motion | Load | Load point | Used for |
|---|---|---|---|---|
| 1 | C | none | – | calibration |
| 2 | C | known load | bail | calibration |
| 3 | D | none | – | held out |
| 4 | D | XY | bail | held out |
| 5 | D | XY | tooth tip | held out, contact point known or wrong |
| 6 | D | XY | moving | held out, contact point moving |

Each of the six runs is done with two plants, so 12 runs, plus one bridge run:

- **Layer A (runs A1 to A6), geometry only:** rope, sheave, rack, offsets, rope stretch. Drives almost
  massless (1,000 kg each) and without losses. Its conclusions rest on geometry.
- **Layer B (runs B1 to B6), with drives:** adds M_h, M_c and the losses. These values are placeholders, so
  its sizes are illustrations.
- **Run Z:** as A4 with h_b = h_M = 0. The plant must then need exactly the M1 forces.

Every run lasts 72 s: start from rest, 10 s smooth ramp, window 24 to 72 s (one full period, 14,400 samples
at 300 Hz).

## 6. Values and where they come from

| Value | Number | Source | Label |
|---|---|---|---|
| M_d, L_COG (c = −1.32 m), I_zz, friction | 54,300 kg; 2.82 m; 287,900 kg m²; 3800, 340, 1473, 480 | Rasuli thesis Table 6; IEEE 2014 Table II | Machine A |
| Shaft to sheave L_BS; boom angle | 9.21 m; 45° | Rasuli thesis p. 70 | Machine A |
| Handle travel s | 5.89 to 10.79 m | Rasuli thesis p. 70 | Machine A |
| Sheave radius R_s | 1.085 m | WK-20 data sheet (diameter 2.17 m) | other machine |
| Pinion radius R_p | 0.340 m | `shovel_params_wk20.m`; the same number for a 35 m³ shovel in Wu 2024, Table 1 | other machine |
| Bail height h_b; mass height h_M | 0.639 m; 0.304 m | WK-20 CAD v05, `mass_properties_v05.md` | other machine, estimate |
| Tooth tip from the bail | 2.318 m further out, 1.189 m lower (h_t = −0.550 m) | WK-20 CAD v04/v05 notes | other machine, estimate |
| Rope stiffness EA; rope along the boom | 2.71e8 N; 14.5 m (K = 11.4 MN/m) | two 52 mm ropes assumed. Modulus 110 GPa is inside the 100 to 125 GPa for steel-core ropes (Fatzer, p. 3.13); fill 0.58 against 0.586 (Pfeifer 6x36 data sheet) | estimate |
| Rope damping ratio | 0.035 | none found | placeholder |
| Drive masses M_h, M_c | 57,345 kg; 302,396 kg | motor inertia and gear ratios in `shovel_params_wk20.m`, unsourced there | placeholder |
| Drive losses | 7 % hoist, 8 % crowd | efficiencies 0.93 and 0.92 used in the project | placeholder |

Rasuli gives no value for the lower eight rows. The WK-20 is used because its handle and dipper have
almost the same mass (53.0 t in CAD v05 against 54.3 t). **These numbers are never to be presented as data of
Machine A.** Halving or raising each by half changes its error in proportion (section H of the
prediction output), so the results can be rescaled when real values arrive.

**The most useful missing data** are the hoist and crowd motor inertias and gear ratios (nameplates), the
hoist rope diameter and number of parts, and the sheave and pinion diameters of the field machine.

**How uncertain the drive inertia is.** A 1995 McGill thesis on the P&H 2300XPA (H. Wu, section 5.2) gives
241.34 kg m² and a ratio of 47.86 for the hoist motor, and 26.0 kg m² and 42.15 for the crowd motor. The scan
is poor. The numbers were read from its text layer, and the thesis's own sums and unit conversions agree with
them. It gives no drum or pinion radius and does not say how many motors there are. With our radii (0.985 and
0.340 m) they would mean M_h ≈ 570,000 kg (10 times the placeholder) and M_c ≈ 400,000 kg (1.3 times). Leaving
these terms out would then cost 73.6 kN RMS in F_y (hoist) and 29.2 kN in F_x (crowd) in run B5. The
placeholders are kept because one donor machine is easier to defend than a mixture, but layer B sizes
are uncertain by up to a factor of ten until nameplate data are known.

## 7. Plant in Simscape Multibody

New model `M2/model/rope_rack_shovel.slx`, built by a committed script
`M2/scripts/rope_rack_shovel/build_rope_rack_shovel_model.m`.
Existing models are not changed.

| Part | How it is built | Hand formula it replaces |
|---|---|---|
| Handle and dipper | rigid body on a revolute joint (saddle) and a prismatic joint (crowd), friction as M1 | – |
| Rope | Belt-Cable Spool (drum), Pulley (sheave, R_s) and End (bail). Simscape finds the tangent point and the wrap | rope direction, sheave wrap |
| Rope stretch | the Simscape cable cannot stretch, so a torsion spring and damper sit between the drive and the drum | T = T0 + K × stretch |
| Rack and pinion | Rack and Pinion Constraint; pinion on the shipper shaft, rack at R_p on the handle | x_c = d4 − R_p q3 and the −R_p F_c term |
| Drives | drum and pinion bodies with the inertia of M_h and M_c; losses computed in Simulink | – |
| Load | force and moment at the bail frame, equal to the force at the contact point | – |
| Controller | one PID per **drive** (drum travel, crowd travel), 5 rad/s, starting from the static balance | – |

Solver ode15s, 1e-8 relative, 1e-9 absolute, MaxStep 1e-3, as P08B.

**Saved at 300 Hz for every run:** true q3, d4 and their rates and accelerations; drum and crowd travel,
rates and accelerations; both drive forces; rope force; rack force; F_x, F_y and the contact point. The
sensor noise study can read the difference between motor side and handle side directly from these files.

## 8. Gates (all must pass; otherwise no claim)

| Gate | Condition | Why this bound |
|---|---|---|
| A0, A1 | clean repository at the lock commit; MD5 of model, scripts and predictions | protocol |
| G0 | every value of section 6 read back from the model | protocol |
| G1 | rope: drum travel, corrected for stretch, equals the hand formula within 0.1 mm; the rope force at the bail points along **e** within 0.001° | 0.1 mm is 0.3 % of the predicted stretch under load (33 to 41 mm) |
| G2 | rack: crowd travel equals d4 − R_p q3 within 0.01 mm | 0.01 mm moves the 532 kN weight's lever by 5 N m, below 1 N at the load point |
| G3 | run Z: the M1 equations (`run_MS02P08B_simscape.m`, `local_model`) give the rope, rack and load forces within 1e-5 of the peak | links this plant to all earlier work |
| G4 | energy put in = energy stored + lost, within 1e-4 of the swing of stored energy, every run | independent check of the whole plant |
| G5 | T > 0 and 5.89 ≤ s ≤ 10.79 m at every sample | the Simscape cable would also push, so this must be checked |
| G6 | logged F_x, F_y and contact point equal the commanded ones within 0.1 N and 0.01 mm | as P08B and HLOAD |
| G7 | q3 and d4 equal the Python prediction within 0.001° and 0.1 mm, T within 50 N, at every sample of the window | two programs, one physics; the Python numerical error is below 0.01 N in T |

## 9. Predictions (fixed before execution)

All numbers are printed by `design/predict_load_errors.py` and stored in `design/predict_load_errors_output.txt`. Values are
RMS over the window in kN unless stated. The Simscape value must equal the prediction within **± 0.05 kN**
(bias and RMS), and within ± 0.2 kN for calibrated models, where the fit magnifies small differences.

**P1 (Q1). Independent of the contact point.** In runs 4, 5 and 6 of both layers, the full estimator gives
F_along within 10 N and M_O within 100 N m at every sample, without being told where the load acts.
10 N is below 1 % of the smallest effect in this table (1.56 kN).

**P2 (Q1). Contact point known, wrong, moving** (layer A, full structure, true values):

| Load acts at | Estimator assumes | F_x | F_y | Largest F_y |
|---|---|---|---|---|
| tip | tip | 0 (≤ 20 N) | 0 (≤ 20 N) | 0 |
| tip | bail | 9.898 | 17.103 | 31.4 |
| tip | 0.3 m too far out | 0.922 | 1.781 | 2.8 |
| tip | 0.3 m too high | 0.450 | 1.526 | 2.9 |
| moving | where it is | 0 (≤ 20 N) | 0 (≤ 20 N) | 0 |
| moving | tip | 2.257 | 3.850 | 9.1 |
| moving | bail | 7.564 | 14.099 | 29.9 |

**P3 (Q2). One term left out** (load at the tip, true values, true contact point):

| Term left out | Layer | F_x bias / RMS | F_y bias / RMS |
|---|---|---|---|
| Sheave radius | A | +42.163 / 44.947 | +2.085 / 6.622 |
| Bail and mass offsets | A | −8.869 / 9.157 | +4.530 / 5.505 |
| Rack moment | A | +0.531 / 1.560 | −0.051 / 3.013 |
| Drive losses | B, placeholder | +0.796 / 9.800 | −2.399 / 24.818 |
| Crowd drive inertia | B, placeholder | −0.136 / 22.150 | −0.315 / 11.548 |
| Hoist drive inertia | B, placeholder | −0.520 / 1.688 | −0.413 / 7.546 |

For comparison, the parameter errors used in P08B (M_d +5 %, I_zz +10 %, c +0.05 m) give 2.743 in F_x and
19.408 in F_y on the same run.

![Predicted errors](../design/figure2_predicted_load_errors.png)

**P4 (Q3). Calibrated standard model** (RMS, F_x / F_y):

| Used on | Layer A, sheave centre | Layer A, sheave rim | Layer B, sheave rim |
|---|---|---|---|
| Run 3, no load | 9.430 / 12.294 | 1.605 / 2.291 | 12.840 / 25.814 |
| Run 4, load at the bail | 18.169 / 19.136 | 5.340 / 2.571 | 48.743 / 46.332 |
| Run 5, load at the tip, told the bail | 25.687 / 13.495 | 8.363 / 17.458 | 46.631 / 41.533 |
| Run 5, told the tip | 19.648 / 19.675 | 4.604 / 3.627 | 48.823 / 44.637 |

Reading, if the predictions hold:

- With a well-chosen sheave point, calibration hides most of the rope and rack geometry (about 2 to 5 kN
  left). It does **not** hide the load point: about 17 kN in F_y when a lip load is read as a bail load.
- With drive inertia and losses as large as the placeholders, the calibration itself fails. The fitted force
  scales fall to 0.45 and 0.32, and the known load of 82.6 kN is read as about 37 kN (loaded minus empty). Reason: the
  known load is the only non-zero right-hand side, so unexplained signal pulls all fitted values down.
  Fitting on hoisting samples only does not repair it (scales 0.48 and 0.31).
- **Doubt, stated in advance:** Rasuli's calibrated standard model read 8,310 to 8,402 kg for 8,420 kg, with a
  scatter of 104 to 1,425 kg (1 to 14 kN, thesis Table 7). That is much better than layer B, which points to
  small drive terms on Machine A, or to a choice of data that avoided them. The P&H 2300 numbers in section 6
  point the other way. This is not resolved, so layer B must not be used to criticise his method until real
  drive values are known.

**P5 (Q3). Calibrated rope-and-rack model:** in layer B it recovers M_d, c, h_M, M_h, M_c, both losses and both
force scales within 0.5 %, and reads runs 3 to 6 within 0.1 kN RMS. I_zz and the joint friction are reported
without a bound, because their force is small. This tests that the values can be identified without noise (scaled
condition number 30). It is not an accuracy claim.

**P6 (Q4). Motor encoders only** (full structure otherwise):

| Run | F_x / F_y RMS | Largest q3 error | q3 rate error RMS / largest |
|---|---|---|---|
| A3, no load | 0.068 / 0.024 | 0.034° | 0.092 / 0.201 mrad/s |
| A5, load at the tip | 0.296 / 0.264 | 0.172° | 0.921 / 2.130 mrad/s |
| B5, load at the tip | 0.515 / 0.741 | 0.175° | 0.944 / 3.671 mrad/s |

Tolerance ± 0.02 mrad/s for the RMS rate error and ± 5 % for the largest values. The rate error is inversely
proportional to the rope stiffness, which is an estimate.

## 10. If a gate or prediction fails

- **A0, A1, G0 or the build checks fail:** stop and report; nothing is claimed.
- **G1, G2, G3, G4 or G6 fails:** the plant is not the machine described here; no estimator result is claimed.
- **G5 fails:** the motion is not physical; that run is reported and not used.
- **G7 fails while G1 to G4 pass:** the two programs differ. Neither is assumed right; the first differing signal
  is found and reported before any prediction is judged.
- **P1 or P2 fails:** the load algebra of section 2 is wrong for this machine; reported as such.
- **P3 to P6 fail:** each value and its difference are reported.
- No tolerance, run or script changes after the lock, and there is no second run without a new approved plan.

## 11. Steps after approval

A typed **yes** covers all of these, on condition that nothing in this file changes. Anything else comes back
to Suhail.

1. Write the build, run and compare scripts to this spec, with code tests. Commit them.
2. Bring the commits to GitHub (branch `claude/project-thread-cihssg`, public repository). If the cloud push
   is still refused, one transfer of the commit bundle through Google Drive and the laptop.
3. Build the model on MATLAB Online and run the build checks (G0 to G3 on short runs).
4. Lock commit: the model, its receipt, all MD5s, and the word LOCKED at the top of this file.
5. Smoke check: 2 s of runs A5 and B5, nothing saved.
6. One full run of the 13 cases, console captured; results downloaded, checked by MD5 and committed.
7. `RESULTS.md`, registry rows, dated notes in the claims table (including E0, section 3) and the research log.

If Simscape cannot do something as described in section 7, the build stops and the change is brought back.

## 12. Scope and limits

- **Who wrote it.** The same author (Claude) wrote the Python prediction and will write the Simscape model. The
  geometry engine and the solver are independent; the choice of physics is not. Field data must settle that.
- **Placeholder values.** Eight rows of section 6 are not Machine A's. The ranking inside layer A depends on
  the sheave, pinion and offsets of another machine.
- **Not modelled:** play between rack and pinion (the rack force changes sign 2 to 12 times per window, so
  it would act), current-loop delay, sensor noise, encoder steps and 30 Hz sampling (these belong to the noise
  study and G2), rope weight, stiffness changing with rope length, boom and gantry flexibility, swing, slope.
- The integrity rule for validation plants also names current-loop delay and encoder steps. So G1 alone
  supports "tested on an independent, higher-fidelity plant", not "validated under realistic sensors".
- The payload is not a moving mass here. During digging there is payload **and** lip force, so more unknowns
  than two drives can resolve.
- Sine loads of 100 kN and one motion family.

## 13. Checks done before this draft (22 Dec 2026, Python, no MATLAB)

`design/check_model_equations.py`, all pass (`check_model_equations_output.txt`):

| Check | Result | Bound |
|---|---|---|
| Rope force direction against a separately computed rope length (200 poses) | 8e-8 m | 1e-6 m |
| Inertia, gravity and rack term against a Lagrange derivation in sympy (500 states) | 2e-9 | 1e-6 |
| Plant accelerations against Newton–Euler with joint reactions (300 states) | 8e-11 | 1e-8 |
| Energy balance over 60 s | 8e-9 | 1e-5 |
| M1 equations recovered when h_M = 0 | 9e-16 | 1e-9 |
| Load algebra and the wrong-contact formula against cross products (500 cases each) | 9e-10 | 1e-6 |

Tightening the integration tolerance from 1e-9 to 1e-11 changes T by less than 0.01 N. The next 48 s period
differs from the window by less than 0.01 N, so the start-up has died out.

## 14. After this (not part of the approval)

- A third measurement could locate the contact point, for example the load in the boom suspension ropes, because
  it senses the force across the handle. This is an idea, not checked.
- G2 adds noise and baselines, G3 random parameters and rack play, G4 Machine B.

## Sources

- M. Rasuli, thesis, University of British Columbia, 2012 (`papers_library/`), and IEEE 2014, Table II.
- US patent 8,311,970 B2: https://patents.justia.com/patent/8311970
- MathWorks: [Belt-Cable Spool](https://www.mathworks.com/help/sm/ref/beltcablespool.html),
  [Belt-Cable Properties](https://www.mathworks.com/help/sm/ref/beltcableproperties.html),
  [Rack and Pinion Constraint](https://www.mathworks.com/help/sm/ref/rackandpinionconstraint.html).
- Fatzer, Wire Rope Technology, p. 3.13:
  https://cdn.shopify.com/s/files/1/0673/0812/6449/files/Wire-Rope-Technology-by-Fatzer.pdf
- Pfeifer 6x36 data sheet: https://www.pfeifer.info/out/assets/6X36WS-WC_SDB_EN_1.PDF
- H. Wu, Modelling and Simulation of Electric Mining Shovels, McGill University, 1995:
  https://escholarship.mcgill.ca/downloads/4x51hm149
- Wu et al. 2024, Machines 12:520, Table 1 (`papers_library/`).
