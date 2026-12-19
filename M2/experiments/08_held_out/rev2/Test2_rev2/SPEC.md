# Test2 rev2: one clean, traceable run of the committed Test2 calibration script

**FROZEN, 19 December 2026.** Approved by Suhail (07:03 UTC) as drafted in commit `a90cfc7`; only this
status paragraph differs. Committed before the run and not edited after it; results and any failed
prediction go in `RESULTS.md` in this folder.

**What this is:** a provenance re-run. The same committed script is run once, on the same saved input
file, from a clean commit, to see whether it gives the recorded numbers again. It is **not** a new test
of the physics and **not** a blind calibration (see "Scope and limits").

**Protocol followed:** `RESEARCH_PROTOCOL/`, as far as it is readable. `CLAIMS_INTEGRITY_PROTOCOL.md`
stops in section 9 and `CODE_EXPLAINABILITY_PROTOCOL.md` stops in section 6 (truncated in git), so
their later sections could not be checked.

## Why

Audit 2026-12-03 (`M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md`, finding 10, Addendum B, agreed
next step 7); claims row `claims.md:137`, status OPEN until a clean committed re-run:

- All four Test2 runs of 18 November 2026 record commit `887fb8b` [DIRTY]. The script was first
  committed later, in `202ce39`. There was no spec.
- The first run (215547) failed. The cause was a sign error in one boundary formula of the acceleration
  calculation. It was corrected before the second run, but the correction was not recorded.
- The saved result file is from the last run (234814).

**Question:** does the script as committed, run from a clean commit on the same input, return the
numbers recorded in `Test2_calibration_log_20261118_234814.txt`?

## Symbols

From `M2/experiments/00_design/M2_nomenclature.md` where the symbol exists there. A dot is a time
derivative.

| Symbol | Name in script | Meaning | Unit | Status here |
|---|---|---|---|---|
| t | `t` | Time | s | stored |
| q3, q̇3 | `q_3`, `q_3_dot` | Saddle rotation angle from horizontal; its velocity | rad, rad/s | stored (simulated) |
| d4, ḋ4 | `d_4`, `d_4_dot` | Crowd extension of the handle; its velocity | m, m/s | stored (simulated) |
| q̈3, d̈4 | `qdd3`, `qdd4` | Accelerations, computed from the stored velocities | rad/s², m/s² | derived |
| tau3_cmd, f4_cmd | same | Saddle torque and crowd force commanded by the controller | N m, N | stored (simulated) |
| F | `outF` | Vertical force applied at the bail, 100 kN sine | N | stored; **known to the fit** |
| x_ref | `T.x_ref` | Datum-to-bail offset along the handle, 1.50 m | m | fixed |
| Q3, Q4 | `Q3_k`, `Q4_k` | Torque and force that F puts on the two joints | N m, N | derived |
| tau3_net, f4_net | same | Commanded effort plus the known load; left-hand side of the fit | N m, N | derived |
| M_d | `Md` | Combined dipper and handle mass | kg | identified |
| c | `c` | Net lever constant of the centre of gravity (COG); lever arm is d4 + c | m | identified |
| I_zz | `Izz` | Inertia about the COG | kg m² | identified |
| f_v3, f_v4 | `fv3`, `fv4` | Viscous friction, saddle and crowd | N m s/rad, N s/m | identified |
| f_c3, f_c4 | `fc3`, `fc4` | Coulomb friction, saddle and crowd | N m, N | identified |
| ε_c | `eps_c` | Velocity scale of the smoothed Coulomb law tanh(velocity/ε_c), 1e-3 | rad/s, m/s | fixed |
| g | `T.g` | Gravitational acceleration, 9.80665 | m/s² | fixed |
| θ | `theta_hat` | Fitted vector [M_d, M_d c, M_d c² + I_zz, f_v3, f_c3, f_v4, f_c4] | mixed | result |
| Y | `Y` | Regressor: one row per sample and channel, one column per entry of θ | mixed | derived |
| cond | `cond_scaled` | Condition number of Y after scaling each column to length 1 | none | result |
| R² | `R2` | Fraction of the left-hand side explained by the fit | none | result |
| RMS | `res_rms` | Root mean square of the residual, both channels pooled | N m and N mixed | result |
| E0, E1 | same | The two P08B motions: E0 is 45° ± 15°, 8.75 ± 2 m; E1 is −12° ± 9°, 7.325 ± 0.275 m | | input |

## Input (no new simulation)

| File | MD5 |
|---|---|
| `M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat` | `5eaa1131f51257e72b24b2596a83598d` |
| `M2/scripts/run_Test2_simscape_calibration.m` (unchanged; LF line endings) | `eaaf4667a635884f0614fc31a5e4e2d8` |

The input is the frozen MS02P08B rev2 run (clean commit `f433c76`): closed-loop Simscape plant, 65 s,
noise-free. The script uses its 30 Hz part, `S30`, which holds no accelerations. Reference values:
`Test2_calibration_log_20261118_234814.txt` (MD5 `3c35bb8dabdf172690bde1ccc6bc9d10`) and the
`Test2_calibration_results.mat` saved by that run (MD5 `d1ea5a3a2701a9226fe2fc8a0c0d8d10`).

## Quantities: independent, dependent, controlled

- **Independent:** none is varied on purpose. The script fits three data sets: E0, E1, and both together.
- **Dependent (the result):** the seven parameters with their errors and standard errors, cond, R², RMS,
  and the gate verdicts.
- **Controlled (held fixed):** script, input file, true parameters (read from the input file), sample
  rate 30 Hz, fit window 5 to 65 s (1801 samples per channel), load station x_ref, ordinary least
  squares without weights or regularisation.
- **Changed against the reference run, not on purpose:** computer, and MATLAB R2026b Update 3 instead of
  R2025b Update 5. The run therefore also shows whether the numbers depend on these.
- **Baseline:** the recorded 234814 run.

## Method (as committed; line numbers in `run_Test2_simscape_calibration.m`)

1. Accelerations from the stored velocities: fourth-order central difference inside (251); `gradient` on
   four samples at each end (254 to 257).
2. Keep 5 ≤ t ≤ 65 s (158).
3. Add the known load back (172 to 176): Q3 = (d4 + x_ref) F cos q3, Q4 = F sin q3;
   tau3_net = tau3_cmd + Q3, f4_net = f4_cmd + Q4.
4. Regressor (182 to 196). Each row is one equation that is linear in θ:
   - saddle: [d4² q̈3 + 2 d4 ḋ4 q̇3 + g d4 cos q3, 2 d4 q̈3 + 2 ḋ4 q̇3 + g cos q3, q̈3, q̇3, tanh(q̇3/ε_c), 0, 0]
   - crowd: [d̈4 − d4 q̇3² + g sin q3, −q̇3², 0, 0, 0, ḋ4, tanh(ḋ4/ε_c)]
5. θ = (YᵀY)⁻¹Yᵀ times the left-hand side (279). Then c = θ2/θ1 and I_zz = θ3 − θ2²/θ1 (293, 294).

### How it is run

One command, from the repository root, on the freeze commit with a clean tree:

```powershell
& "C:\Program Files\MATLAB\R2026b\bin\matlab.exe" -batch "addpath('M2/scripts'); RESULTS = run_Test2_simscape_calibration('Save', false, 'RequireClean', true); save('M2/experiments/08_held_out/rev2/Test2_rev2/Test2_rev2_results.mat', 'RESULTS', '-v7.3')"
```

Console output is captured outside the repository during the run and then stored here as
`Test2_rev2_log.txt`. The script is not edited; `Save` and `RequireClean` are its own options (44, 45).

**Why `Save` is false:** with `Save` true the script cannot record a clean run. It opens its log file
inside the repository (58) before it asks git for the status (66), so its own new log makes the tree
dirty. With `RequireClean` true it would stop; with false it would print [DIRTY] again. The same fault
was found and recorded for the P08B script (`../MS02P08B_SPEC.md`, Amendment 2). `Save` true would also
overwrite `Test2_calibration_results.mat`, against the non-deletion rule. `Save` only controls the log
(57 to 60) and the result file (235 to 240); no calculation depends on it.

No smoke run is planned: the script has no short mode, so a smoke run would be the full run. If MATLAB
stops for a technical reason before any result is printed (for example the licence service), the same
command is started again and the stop is recorded in `RESULTS.md`.

## Gates

Only the gates in the committed script. None is added, removed or changed.

| Gate | Condition | Line |
|---|---|---|
| Clean tree | script stops if the tree is dirty (`RequireClean`) | 69 |
| G1 | input MD5 equals the value above | 92 |
| G2 | N = 1951; t from 0 (within 1e-12) to 65 s (within 1e-9); every step within 1e-12 s of 1/30 s | 142 |
| G3 | rank Y = 7 and cond < 100 | 276 |
| G4 | relative error M_d < 0.1 %, c < 0.1 %, I_zz < 1 % | 323 |
| G5 | relative error f_v3, f_c3, f_v4, f_c4 each < 5 % | 326 |
| G6 | R² > 0.9999 | 329 |
| Invariants | rank = 7; residual norm > 0; "algebraic consistency" < 1e-12; M_d 50,000 to 60,000, c −1.50 to −1.10, I_zz 250,000 to 350,000, friction values > 0 | 332 to 338 |

A case passes if all of these pass (340, 341); the overall result passes if E0, E1 and combined pass
(209, 223).

**What the gates cannot show:**

- **"Algebraic consistency" is always 0 by construction.** Line 282 subtracts an expression from itself.
  It is reported because it is in the script, and it is not evidence.
- **G6 is very weak here.** R² is taken over saddle torque (about 2.4 to 3.2 MN m) and crowd force
  together, so it starts to fail only at a pooled RMS of about 11,500 (E0), 16,100 (E1) or 14,000
  (combined), against about 10 in the recorded run. The *failed* first run, RMS 4,401, also satisfied G6
  (R² = 0.99998528). G4 and G5 are what caught it.

## Predictions

Source: the recorded 234814 log. **P1 to P3 are met only if every printed digit is equal.** A difference
in a last digit is reported as a difference, with its size, and is not explained away as rounding unless
that is shown.

**P1.** All gates pass for E0, E1 and combined; overall PASS.

**P2.** Estimated parameters (standard error in brackets):

| | Truth | E0 | E1 | Combined |
|---|---|---|---|---|
| M_d [kg] | 54300.00 | 54300.01 (0.0367) | 54300.02 (0.0734) | 54300.00 (0.0191) |
| c [m] | −1.3200 | −1.3200 (0.000005) | −1.3200 (0.000008) | −1.3200 (0.000002) |
| I_zz [kg m²] | 287900.0 | 287902.3 (25.02) | 287897.7 (9.39) | 287896.9 (7.62) |
| f_v3 [N m s/rad] | 3800.00 | 3801.37 (10.3853) | 3810.13 (6.9010) | 3805.70 (6.2585) |
| f_c3 [N m] | 340.00 | 339.91 (0.6064) | 339.33 (0.3946) | 339.62 (0.3616) |
| f_v4 [N s/m] | 1473.00 | 1473.14 (1.3442) | 1486.52 (3.9168) | 1473.83 (0.7395) |
| f_c4 [N] | 480.00 | 479.94 (0.5980) | 478.50 (0.3912) | 479.65 (0.2385) |

**P3.** Fit quality:

| | E0 | E1 | Combined |
|---|---|---|---|
| Rank | 7 | 7 | 7 |
| cond | 16.98 | 61.37 | 15.96 |
| R² (printed) | 1.00000000 | 1.00000000 | 1.00000000 |
| RMS | 10.96 | 7.13 | 9.25 |

**P4.** "Algebraic consistency" prints 0.00e+00 in all three (by construction, not a finding).

Values beyond the printed digits are also compared with the stored result file, and the largest relative
difference is reported. No limit is set for it, because the script has none.

### Physical reason for each prediction

**Status of these reasons.** The numbers were known before this spec was written, so these are
explanations, not blind hypotheses. They were checked on the residuals stored by the recorded run, with
`diagnose_test2_stored_residuals.m` (output `diagnose_test2_stored_residuals_output.txt`). That script
only reads stored residuals; it fits nothing.

| | Why it is expected |
|---|---|
| P1, P2 | The same equations, with the same smoothed friction law, made the data and fit the data; there is no noise and the load is known. The exact parameters therefore nearly solve the fit. The only error source in the calculation that is known to be large enough to see is the acceleration, which is computed from 30 Hz velocities |
| P2, size of the errors | The smoothed friction flips while the velocity goes from about -ε_c to +ε_c. With peak acceleration amplitude x frequency squared, that takes about 0.01 to 0.08 s, while the difference formula spans four sample steps (0.13 s), so the acceleration is slightly wrong there. In E0 one sample holds 69.8 % of the squared residual: the last one (t = 65 s), where a one-sided difference is used. Without that sample, the few rows near reversals hold 99.99 % (crowd) and 89.7 % (saddle) of what is left. In E1 the last sample holds 11.8 %, and reversal rows hold 99.6 % and 98.5 % of the rest |
| P2, friction less accurate than mass | M_d and c carry MN m of gravity torque, but friction is only hundreds of N m or N, so the same small residual moves the friction values more |
| P2, f_v4 worst in E1 | E1 moves the crowd slowly: its largest viscous force is 207 N, against 926 N in E0, so f_v4 has the weakest signal there |
| P3 | Rank 7 because both motions move both joints and reverse them, so gravity, inertia, viscous and Coulomb columns differ. E1 has a higher cond because its crowd travel is small (± 0.275 m), so d4 is nearly constant and the mass, lever and inertia columns look more alike (this reason for cond is argued, not tested) |
| P4 | x − x = 0 |

## If a prediction or gate fails

- **Printed values differ, gates pass:** report that the recorded numbers were not reproduced exactly,
  with the sizes. The recorded values stay; the new ones are added beside them.
- **A gate fails:** report FAIL. Claims row 137 stays OPEN. No edit and no second run without a new,
  approved spec.
- In every case the old logs and the old result file stay unchanged.

## Defects found in the script (listed, not fixed)

| | Defect | Line | Effect |
|---|---|---|---|
| D1 | Log file opened before the clean-tree check | 58, 66 | A saved run always marks itself [DIRTY]; avoided here with `Save` false |
| D2 | Result file has one fixed name | 236 | Each saved run overwrites the last; this happened on 18 November |
| D3 | `RequireClean` is false by default | 44 | A dirty run is allowed |
| D4 | "Algebraic consistency" compares an expression with itself | 282 | Always 0, proves nothing |
| D5 | "Regressor Rows: 2N =" prints the number of parameters (7) | 381, 382 | Wrong label; real rows are 3602 per case and 7204 combined |
| D6 | Header says "empty-dipper" | 4 | A 100 kN load is applied and added back |
| D7 | G2 is set to true for the combined case | 221 | Not a separate check; E0 and E1 are each checked |
| D8 | Saddle rows (N m) and crowd rows (N) are stacked without weights | 198 | R² and RMS mix units; G6 is weak |
| D9 | The last sample, with a one-sided difference, is inside the fit window | 158, 257 | 69.8 % of the E0 squared residual |
| D10 | Standard errors assume independent, equal residuals | 301 to 303 | Residuals sit at a few samples, so the standard errors are not real uncertainties |
| D11 | Invariants "rank = 7" and "residual > 0" | 332, 333 | The first repeats G3; the second is almost always true |

## Scope and limits

- **Consistency check, not a blind calibration.** The applied force F is known and added back, as if the
  load were measured. On a real shovel it is the unknown.
- Same equations and friction law in plant and fit; noise-free signals; commanded effort taken as
  measured. Noise is Milestone 4.
- The run repeats a calculation whose answer is known. Agreement shows that the recorded numbers come
  from this script and this input. It adds no new evidence about the physics or a real machine.
- Vertical load only; two motions; Machine A parameters.

## After the run (only if approved)

`RESULTS.md`, log, result file, a dated note in claims row 137 (old text kept) and an entry in
`research_log.md`. No figure is planned.
