# MS02P06 rev2: results

- **Run:** 18 December 2026, 17:04:38 (local time), MATLAB R2026b Update 3 (26.2.0.3476561), Java
  1.8.0_514 (Amazon Corretto 8 JRE), on the user's laptop.
- **Commits:** spec frozen in `714e3fa`; outputs committed in `dc7bbac`. G0: the repository was
  clean at `714e3fa`. Run script `M2/scripts/run_MS02P06_rev2.m`, MD5
  `a47169a87e870e002fd115773d550f52`, the same file as in job 138.
- **Outputs:** `MS02P06_rev2_results.mat` (MD5 `07a4ce0d7b595a5f493e8267c31fa4f5`) and
  `MS02P06_rev2_log.txt` (MD5 `e5823029f5d7475eb3d63dab288c1a00`). There is no runner job file: the
  script was started directly with `matlab -batch`.
- **Smoke check:** 17:03:41 the same day, at `714e3fa`, outputs to tempdir only. All log lines apart
  from the header, G0 and save-path lines are identical to this run. An earlier smoke attempt
  (16:52) stopped at G1, because R2026b has no bundled Java and the script computes its MD5s with
  Java. Java was then installed; the script was not changed.
- **Change of machine and release:** the lab PC is no longer available. The predictions come from
  job 138 on R2025b Update 5. Every value that could be compared is equal at printed precision, so
  the change of release and machine did not alter those values.

## Verdict

G0, G1, G2 and G3 all **PASS**. P1–P7 and P9 **PASS**. P8 **PASS for the six values stated in the
spec**; its other 36 values are **not checkable** (see below). No prediction failed.

As the spec requires, **no conditioning label is assigned**: only the numbers are reported.

## What the numbers say

1. **Saddle channel alone (main test).** With the full frozen column set (M_d, I_zz, c, f_v3,
   constant), the load column is almost exactly inside the span of the other columns. With one load
   component the angle is 0.00016° to 0.0030°. With both components (VH) it is between 4.1e-07° and
   1.2e-04°. On these trajectories the saddle channel alone gives almost no direction that belongs
   to the load only.
2. **Crowd extension (not part of the frozen method).** Adding the crowd channel raises every angle,
   but how much depends on the case. At L_n = 1–10 m:
   - horizontal load (H): 0.12° to 1.14°;
   - vertical load (V): 0.017° to 0.12°;
   - both (VH), wide stroke: 0.056° to 0.075° for F_y and 0.16° to 1.14° for F_x;
   - both (VH), narrow stroke: about 0.003° for F_y and 0.018° for F_x.
3. The largest angle anywhere in the sweep is 1.45° (wide stroke, horizontal load).

## Gates

- **G0:** repository clean at `714e3fa`.
- **G1:** WIDE MD5 `8945b850…`, NARROW MD5 `9f5c142b…`, both as in the spec.
- **G2:** tau3_model and f4_model relative error 0 in both strokes.
- **G3:** window [10, 30] s, 1 period, 2001 samples. q3(start) − q3(end) is 0 rad (WIDE) and
  −1.11e-16 rad (NARROW).

## Predictions

| | Result | Note |
|---|---|---|
| P1 | PASS | G2 errors 0; window [10, 30] s, 1 period, 2001 samples |
| P2 | PASS | Saddle angles, WIDE |
| P3 | PASS | Saddle angles, NARROW |
| P4 | PASS | κ(prior) and κ(unit), WIDE |
| P5 | PASS | κ(prior) and κ(unit), NARROW |
| P6 | PASS | Quasi-static ratio 0.023779 (WIDE), 0.022481 (NARROW) |
| P7 | PASS | Minimum κ(unit) and its L_n, six cases |
| P8 | PASS for 6 values; 36 not checkable | H angles at L_n = 1, 3, 10 m, both strokes, match |
| P9 | PASS | 495.8728, 41.4195, 22.4453 |

**P8, not checkable.** The spec states the H angles and refers to the job 138 log for the rest. That
log is on the lab PC and is not in the repository. For both strokes, at L_n = 1, 3 and 10 m, these
values could not be compared:

- the V angle (6 values);
- the two VH angles, F_y and F_x (12 values);
- κ(unit) for V, H and VH (18 values).

They are reported below as results of this run, without a prediction check.

These predictions are the smoke values of job 138, so this is a provenance run, not a blind test
(stated in the spec).

## Main test: saddle channel only (P2–P5)

Angle between the load column and the span of the other columns. In case VH the other columns
include the second load column.

| Stroke | Case | Angle [deg] | κ(prior) | κ(unit) |
|---|---|---|---|---|
| WIDE | V | 0.001449 | 3.6909e+06 | 9.3924e+04 |
| WIDE | H | 0.002957 | 3.0130e+06 | 8.9338e+04 |
| WIDE | VH | F_y 0.000057, F_x 0.000117 | 1.9903e+08 | 3.5051e+06 |
| NARROW | V | 0.000162 | 1.4118e+07 | 8.5690e+05 |
| NARROW | H | 0.000960 | 7.9199e+06 | 5.6349e+05 |
| NARROW | VH | F_y 0.000000, F_x 0.000002 | 1.1209e+10 | 4.6925e+08 |

The two NARROW VH angles are too small for the printed format. From the saved `.mat` they are
4.0662e-07° (F_y) and 2.4165e-06° (F_x).

κ(prior) uses the resolution priors, which are design choices with no source. The angle does not
depend on column scaling. The two κ columns differ by a factor of 14 to 57, so κ depends strongly on
the scaling chosen.

Singular values of the prior-scaled matrix:

| Stroke | Case | Singular values |
|---|---|---|
| WIDE | V | 3.4332e+06, 1.4883e+05, 1.7981e+04, 9.8858e+01, 7.4990e+01, 9.3017e-01 |
| WIDE | H | 3.6869e+06, 5.3660e+05, 3.3327e+04, 9.8858e+01, 1.7866e+01, 1.2237e+00 |
| WIDE | VH | 4.7708e+06, 8.9201e+05, 3.3354e+04, 5.9975e+02, 9.8858e+01, 2.2022e+00, 2.3970e-02 |
| NARROW | V | 3.9100e+06, 5.2628e+04, 3.0466e+03, 9.8858e+01, 3.1598e+01, 2.7696e-01 |
| NARROW | H | 3.9057e+06, 5.8730e+05, 2.6932e+03, 9.8858e+01, 1.0833e+01, 4.9315e-01 |
| NARROW | VH | 5.2143e+06, 9.8349e+05, 3.0527e+03, 9.8858e+01, 8.6364e+01, 1.3196e+00, 4.6519e-04 |

## Extension: crowd channel with row weight L_n (P7, P8)

This is outside the frozen Module 06 method. L_n is a design choice, not a noise ratio. κ is for
unit-norm columns only.

| Stroke | Case | Quantity | L_n = 1 m | L_n = 3 m | L_n = 10 m |
|---|---|---|---|---|---|
| WIDE | V | angle [deg] | 0.077116 | 0.075026 | 0.056478 |
| WIDE | V | κ(unit) | 2.1622e+03 | 2.2197e+03 | 2.8246e+03 |
| WIDE | H | angle [deg] (P8) | 0.165349 | 0.454314 | 1.135262 |
| WIDE | H | κ(unit) | 2.0429e+03 | 7.2453e+02 | 2.3893e+02 |
| WIDE | VH | angle F_y [deg] | 0.072576 | 0.074525 | 0.056468 |
| WIDE | VH | angle F_x [deg] | 0.155614 | 0.451279 | 1.135050 |
| WIDE | VH | κ(unit) | 2.5270e+03 | 2.4214e+03 | 2.8465e+03 |
| NARROW | V | angle [deg] | 0.017185 | 0.048559 | 0.121103 |
| NARROW | V | κ(unit) | 8.4645e+03 | 2.9963e+03 | 1.2005e+03 |
| NARROW | H | angle [deg] (P8) | 0.119972 | 0.324907 | 0.809558 |
| NARROW | H | κ(unit) | 1.2965e+03 | 4.9613e+02 | 2.2835e+02 |
| NARROW | VH | angle F_y [deg] | 0.002564 | 0.002739 | 0.002696 |
| NARROW | VH | angle F_x [deg] | 0.017899 | 0.018328 | 0.018025 |
| NARROW | VH | κ(unit) | 6.6505e+04 | 6.1932e+04 | 5.9331e+04 |

Minimum of κ(unit) over the 81-value sweep. This describes the curve; it is **not an optimum**.

| Stroke | Case | Minimum κ(unit) | at L_n [m] |
|---|---|---|---|
| WIDE | V | 2.1622e+03 | 0.9441 |
| WIDE | H | 1.6262e+02 | 27.3842 |
| WIDE | VH | 2.4091e+03 | 2.0535 |
| NARROW | V | 9.8751e+02 | 21.1349 |
| NARROW | H | 2.1202e+02 | 14.9624 |
| NARROW | VH | 5.9041e+04 | 12.5893 |

The L_n of the minimum runs from 0.94 m to 27.4 m, depending on the stroke and the load case. No
single L_n gives the minimum in all six cases.

## Reproduction of the 18 November 2026 numbers (P9)

Rebuilding the 18 November construction (load and mass columns only, mean removed, ω = 0.314 rad/s)
gives κ_saddle 495.8728, κ(L_n = 2.80 m) 41.4195 and κ(L_n = 10 m) 22.4453. These are the earlier
495.87, 41.42 and 22.45. The arithmetic was right, but it covers **two columns only**.

With the full frozen column set, the κ(unit) values at L_n = 10 m are 2.8246e+03 (WIDE V),
2.3893e+02 (WIDE H), 1.2005e+03 (NARROW V) and 2.2835e+02 (NARROW H). They should not be read as a
ratio to 22.45, because the column sets and the treatment of the mean differ.

## Figures

The spec lists figures as an output, but the run script makes none. They come from a separate
script, `M2/scripts/plot_MS02P06_rev2.m`, written after the run. It loads only
`MS02P06_rev2_results.mat` and recomputes nothing. Its plotted key values are in
`MS02P06_rev2_figures_log.txt`.

- `MS02P06_rev2_F1_angle_vs_Ln` (`.png`, `.pdf`): angle against L_n, both strokes, V, H and VH.
- `MS02P06_rev2_F2_kappa_vs_Ln` (`.png`, `.pdf`): κ(unit) against L_n, same cases.

## Limits

These are as stated in `SPEC.md`:

- noise-free, motion-prescribed, one station (bail), Machine A parameters;
- local: the numbers hold only for these two trajectories (q3 = 45° ± 15°, ω_traj = π/10, one 20 s
  period);
- the load is a constant unknown per column; a time-varying load is not tested;
- Coulomb friction is not a column;
- the crowd extension and the L_n sweep are outside the frozen method.

An angle or κ here is a property of the columns. It does not give an estimation error: that needs
measured noise, which belongs to M4.
