# MS02P08B addendum: how much of the load error comes from each wrong parameter

**FROZEN, 2026-12-19, before the full run.** Approved by Suhail, who typed "yes" on 2026-12-19, 08:49 UTC.
Smoke check 2 passed on MATLAB Online from `fccaad4` with no file changed (log outside the repository:
`/MATLAB Drive/p08b_logs/p08b_smoke_online_2.txt`, MD5 `4134a169e864145a1dbe7ff9f454d2d3`). This file is not
edited after the freeze; results and any failed prediction go in `RESULTS.md` in this folder.

**Protocol followed:** `RESEARCH_PROTOCOL/`, as far as it is readable. `CLAIMS_INTEGRITY_PROTOCOL.md`
stops in section 9 and `CODE_EXPLAINABILITY_PROTOCOL.md` stops in section 6 (truncated in git), so
their later sections could not be checked.

## Why

MS02P08B rev2 (18 November 2026) gave the load estimator three wrong parameters at once: mass +5 %,
inertia +10 %, COG lever arm +0.05 m. The recovered vertical force was then +21.90 kN (E0) and
+21.32 kN (E1) too high. The run does not show which parameter caused this.

Audit 2026-12-03 (`M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md`, finding 8, next step 6) split the
error on paper from the 30 Hz signals and asked for a one-at-a-time Simscape decomposition. The log of
that calculation (job 137) is not in this repository; its result table is.

**Questions:**

1. How much bias and RMS error in F_y does each wrong parameter cause alone, using the full 300 Hz
   Simscape signals and the sensed acceleration?
2. Do the three parts add up to the combined error, and if not, why?
3. Does a new simulation on MATLAB Online (R2026b) reproduce the 18 November run (R2025b)?

## One simulation per motion is enough

The wrong values are used only by the estimator. The Simscape plant and its controller always use the
true values (`run_MS02P08B_simscape.m:84`, `:145` to `:149`, `:200` and `:201`). A separate simulation for
each wrong parameter would therefore be the same simulation again. So each motion is simulated once and
the estimator is evaluated five times on the same signals.

It also follows that question 1 can be answered from the signals already saved on 18 November. The new
simulation answers question 3 only; it is not extra evidence for the decomposition.

## Symbols

From `M2/experiments/00_design/M2_nomenclature.md` where the symbol exists there. A dot is a time
derivative; a hat marks an estimator value.

| Symbol | Meaning | Unit | Status here |
|---|---|---|---|
| q3, q̇3, q̈3 | Saddle rotation angle from horizontal; velocity; acceleration | rad, rad/s, rad/s² | simulated, sensed without noise |
| d4, ḋ4 | Crowd extension of the handle; velocity | m, m/s | simulated, sensed without noise |
| M_d | Combined dipper and handle mass, true 54,300 | kg | varied in the estimator |
| I_zz | Inertia about the centre of gravity (COG), true 287,900 | kg m² | varied in the estimator |
| c | Net lever constant of the COG, true −1.32 | m | varied in the estimator |
| ΔM_d, ΔI_zz, Δc | Estimator errors: +2,715 (+5 %), +28,790 (+10 %), +0.05 | kg, kg m², m | varied |
| r | Pivot-to-COG lever arm, d4 + c | m | derived |
| x_ref | Datum-to-bail offset along the handle, 1.50 | m | fixed |
| s | Pivot-to-bail distance, d4 + x_ref | m | derived |
| f_v3, f_c3, ε_c | Viscous and Coulomb friction of the saddle, velocity scale of the smoothed Coulomb law | N m s/rad, N m, rad/s | fixed, true in plant and estimator |
| g | Gravitational acceleration, 9.80665 | m/s² | fixed |
| τ3 | Saddle torque commanded by the controller (`tau3_cmd`) | N m | simulated measurement |
| τ̂3 | Saddle torque from the M1 equations with the estimator's values | N m | derived |
| F_y | Vertical force applied at the bail, 100 kN sine, period 9 s | N | simulated, known |
| F̂_y | Recovered force, (τ̂3 − τ3)/(s cos q3) | N | derived |
| e | Load error, F̂_y − F_y | kN | result |
| Bias, RMS | Mean of e, and root mean square of e, over the window | kN | result |
| E0, E1 | The two motions: 45° ± 15°, 8.75 ± 2 m, π/10 rad/s; −12° ± 9°, 7.325 ± 0.275 m, 0.51 rad/s | | fixed |

## Quantities: independent, dependent, controlled

- **Independent (varied on purpose):** which estimator parameter is wrong: none, M_d, I_zz, c, all. The
  sizes are those of `MS02P08B_SPEC.md`.
- **Dependent (the result):** bias and RMS of e for each error case and motion; the interaction.
- **Controlled (held fixed):** plant model, controller, solver settings, load, motions, load station,
  300 Hz logging, window 5 to 65 s (18,001 samples), friction values: all as in the frozen
  `MS02P08B_SPEC.md`.
- **Compared, not varied on purpose:** Part A (signals of 18 November, R2025b Update 5) and Part B (new
  simulation, MATLAB Online, R2026b Update 2 (26.2.0.3468271), Linux).
- **Baseline:** the case with no wrong parameter, where e should be zero.

## Input

| File | MD5 |
|---|---|
| `M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat` (clean run `f433c76`) | `5eaa1131f51257e72b24b2596a83598d` |
| `M2/model/M2_TorqueDriven_Validation.slx` (unchanged) | `902455804eb0efb7f6f341e74b52bc7b` |
| `M2/scripts/run_MS02P08B_simscape.m` (unchanged; git blob, LF line endings) | `5149809b39da9edd274211bb7da5fa44` |
| `M2/scripts/run_MS02P08B_addendum.m` (new, written for this plan) | `5ce52a8c07e30de24e990310fc0ebad1` |

## Method

1. **Part A:** load the signals recorded on 18 November.
2. **Part B:** call the unchanged `run_MS02P08B_simscape.m` with its own options `Save` false and
   `RequireClean` true. It simulates E0 and E1, evaluates its own gates G0 to G5, and returns the signals
   without writing a file.
3. On both parts compute, for the five error cases,
   τ̂3 = (I_zz + M_d r²) q̈3 + 2 M_d r ḋ4 q̇3 + M_d g r cos q3 + f_v3 q̇3 + f_c3 tanh(q̇3/ε_c),
   then F̂_y and e. This is the formula of `run_MS02P08B_simscape.m:236` to `:242`; that function is
   local to the old script, so it is copied, and gate A2 checks the copy.
4. Compute the interaction: e(all) minus the three errors alone.

### Steps after approval

1. **Smoke check** from the draft commit: `run_MS02P08B_addendum('SmokeTest', true)`. It simulates 2 s,
   uses Part B only, saves nothing, and checks only G3, G4 and A2. It runs on MATLAB Online, from
   `/MATLAB Drive/shovel_dynamics` (Amendment 1).
2. If the smoke check passes with no change to any file: freeze commit (only the status paragraph
   changes). If a change is needed, stop and report before the freeze.
3. **One full run** from the clean freeze commit. MATLAB is started in an empty temporary folder, so that
   Simulink's cache files do not enter the repository:

```matlab
d = tempname; mkdir(d); cd(d);
addpath('/MATLAB Drive/shovel_dynamics/M2/scripts'); run_MS02P08B_addendum;
```

The console output is captured outside the repository and then stored here as
`MS02P08B_addendum_log.txt`. The script writes `MS02P08B_addendum_results.mat` in this folder and refuses
to overwrite it. If MATLAB stops for a technical reason before any result is printed (for example the
licence service), the same command is started again and the stop is recorded in `RESULTS.md`.

## Gates

| Gate | Condition | Source |
|---|---|---|
| A0 | Repository clean, commit recorded | protocol |
| A1 | The first three MD5 values above | this plan |
| A2 | Case "all" equals the bias and RMS computed by the P08B script on the same signals, within 1e-9 kN, Parts A and B | this plan; checks the copied formula |
| G0 to G5 | As frozen in `MS02P08B_SPEC.md`, section 4, evaluated by the unchanged script on the new simulation | 18 November spec |

## Predictions

**P1. Each wrong parameter alone, and all together** (F_y error in kN, bias / RMS), in Parts A and B:

| Motion | M_d +5 % | I_zz +10 % | c +0.05 m | All |
|---|---|---|---|---|
| E0 | +19.128 / 19.141 | −0.004 / 0.078 | +2.641 / 2.685 | +21.897 / 21.899 |
| E1 | +18.133 / 18.133 | +0.007 / 0.097 | +3.029 / 3.034 | +21.320 / 21.324 |

Source: AUDIT.md, finding 8 (job 137). **Tolerance: ± 0.005 kN on every value.** This is a choice made
here, with this reason: job 137 used 1,801 samples at 30 Hz and this run uses 18,001 at 300 Hz. Both
include the two end samples of the window, whose weight is then about 1/1,800 instead of 1/18,000. An
error signal that moves by a few kN can shift the mean by about 0.001 to 0.002 kN. Rounding adds 0.0005.
The I_zz bias is smaller than the tolerance, so **its sign is not tested**; the test is that it is near
zero.

**P2. The interaction** is 0.05 × the error of c alone, at every sample, within 1e-6 kN. As bias this is
about +0.132 kN (E0) and +0.151 kN (E1).

**P3. Reproduction:** Part B prints the 18 November values for "all": bias +21.90 and RMS 21.90 kN (E0),
+21.32 and 21.32 kN (E1).

**P4. Same result from old and new signals:** Parts A and B differ by at most 0.001 kN in every bias and
RMS. Reason for the limit: it is the last digit of the prediction table.

### Physical reason for each prediction

**Status.** The P1 and P3 numbers were known before this plan was written, so their reasons are
explanations, not blind hypotheses. The estimates below are hand calculations at the middle of each
motion, not results.

| | Why it is expected |
|---|---|
| P1, M_d | Gravity dominates. The extra torque ΔM_d g r cos q3, divided by s cos q3, gives ΔM_d g r/s = 26.63 kN × r/s. At mid-stroke r/s is 7.43/10.25 (E0) and 6.005/8.825 (E1), so about 19.3 and 18.1 kN. It is always positive, so bias and RMS are nearly equal. The weight is always there, so this error does not average out |
| P1, c | The extra torque M_d g Δc cos q3 gives M_d g Δc/s = 26.63 kN m / s, about 2.60 kN (E0) and 3.02 kN (E1). It is larger in E1 because the handle is shorter there |
| P1, I_zz | The error is ΔI_zz q̈3/(s cos q3). The motions are slow: q̈3 reaches only 0.026 (E0) and 0.041 rad/s² (E1), so the peak is about 0.10 and 0.14 kN. It changes sign within each cycle, so the bias is almost zero and only a small RMS remains |
| P2 | Every term that contains c is multiplied by M_d, and I_zz enters alone. With a mass 1.05 times too large, the c error is also 1.05 times larger; the extra 0.05 is the interaction. Check on the audit table: 19.128 − 0.004 + 1.05 × 2.641 = 21.897 and 18.133 + 0.007 + 1.05 × 3.029 = 21.320 |
| P3, P4 | Same model file, same inputs and a tight solver tolerance (relative 1e-8). The error depends on the motion, and both runs follow the same reference motion closely. Whether the new release changes the signals at all is not known |

## If a gate or prediction fails

- **A0 to A2, or G0 to G4 fail:** no decomposition is claimed. Report and stop.
- **G5 or P3 fails:** the new simulation does not reproduce 18 November. The recorded values stay; the
  difference is reported and its cause is a separate question.
- **P1 fails:** report the value and the difference. The audit table stays with a dated note.
- **P2 fails:** the code or the algebra is wrong, because P2 follows from the equations.
- No tolerance, case or script is changed after the freeze, and there is no second run without a new,
  approved plan.

## Scope and limits

- **The decomposition is close to an algebraic result.** G4 showed that with true parameters the
  estimator error is zero to about 1e-12. The error with wrong parameters is then the difference of two
  model evaluations along the simulated motion. Simscape supplies a realistic closed-loop motion; it does
  not test the split independently.
- Wrong parameter **values** only. Plant and estimator have the same equations and friction law.
- Noise-free signals, and the acceleration is Simscape's own sensed value. A real shovel has no such
  signal (noise is Milestone 4).
- Vertical load only (F_x = 0) and saddle channel only, as in P08B rev2.
- The plant keeps the rounded revolute damping that G0 allows (1e-4 relative).
- One size and one sign per error, two slow motions, one load station, Machine A. The small inertia
  effect holds for these slow motions and must not be quoted for fast ones.
- The load is a force at the bail, not a payload mass.

## Optional item, not part of this plan: one high-acceleration motion

The audit says "possibly one high-acceleration case". It would show whether the inertia error matters in
fast motion. It is left out here, for Suhail to decide, because:

- It needs a new motion, and the unchanged P08B script has only E0 and E1. It therefore needs its own
  script, gates and predictions, and so its own plan.
- **The only speed with a source in this repository** is ω = 1.36 rad/s, the fastest point of the frozen
  MS02P04 sweep (`M2_Experiment_Design_Specification.md:135`), on the same wide stroke as E0. M2 calls it
  a stress test at 4.4 times field speed (`M2_README.md:14`). It is a test choice, not a measured shovel
  motion.
- MS02P04 prescribed that motion. Whether the P08B drive torques for it are possible on a real shovel has
  not been checked.

Rough size, by hand: q̈3 would reach about 0.48 rad/s², so the I_zz error would peak near 1.9 kN at
mid-stroke, against about 0.10 kN in E0. This is an estimate, not a prediction.

## After the run (only if approved)

`RESULTS.md`, log, result file, a new claims row with a dated note in the MS02P08B rev2 row (old text
kept), a dated note in `M2_README.md` and an entry in `research_log.md`. No figure is planned.

## Amendment 1 (2026-12-19, before freeze)

Nothing was frozen and no result existed when this was written. Predictions, tolerances, gates, method,
cases and the P08B script are unchanged.

**(a) Platform.** Suhail approved the plan of commit `f61dde1` on 2026-12-19, 07:12 UTC. The smoke check
was then started on the laptop (12:44 local time, R2026b Update 3). A0, A1 and G0 printed, and MATLAB
stopped at the start of the E0 simulation: Windows recorded 23.6 GB of memory used by MATLAB, on a computer
with 7.8 GB of RAM. G3, G4 and A2 were not evaluated and nothing was saved. The cause of the memory growth
is not known; a copy of the model compiled on the same laptop below 5 GB. Suhail asked to move the work to
MATLAB Online.

**(b) Smoke check on MATLAB Online.** Clean clone at `f61dde1`, R2026b Update 2 (26.2.0.3468271), Linux,
started 20261219_140308 (time printed by the script). A1 failed, so no simulation ran and nothing was
saved. Values as reported from that console; the full log is not stored here:

| File | MD5 found | A1 |
|---|---|---|
| `MS02P08B_simscape_20261118_130959.mat` | `5eaa1131f51257e72b24b2596a83598d` | PASS |
| `M2_TorqueDriven_Validation.slx` | `902455804eb0efb7f6f341e74b52bc7b` | PASS |
| `run_MS02P08B_simscape.m` | `5149809b39da9edd274211bb7da5fa44` | FAIL, plan had `e50b035a4878d47d3436c286f1c3d1b1` |

**(c) Cause and proof.** The plan recorded the hash of the laptop's working copy, which has CRLF line
endings. The file stored in git has LF. Checked on the laptop on 2026-12-19:

- The git blob at `f61dde1` and at `f433c76` (the 18 November run) is the same: 17,394 bytes, no CR, MD5
  `5149809b39da9edd274211bb7da5fa44`.
- Changing every LF of that blob to CRLF gives exactly `e50b035a4878d47d3436c286f1c3d1b1`.
- The laptop working copy has that same CRLF hash.

So the code is identical and only the recorded hash was wrong.

**(d) Changes.**

1. The A1 hash of `run_MS02P08B_simscape.m` is now that of the git blob, here and in
   `run_MS02P08B_addendum.m`. The hash of `run_MS02P08B_addendum.m` changes with it (before:
   `2e71a731a6cab32e87640a44312f81c8`).
2. Part B, the smoke check and the full run use MATLAB Online instead of the laptop, so the start command
   changes. The smoke check is started again from the commit that contains this amendment.

Consequence: A1 now fails on a working copy with CRLF line endings, such as the one on the laptop.

**(e) Approval.** Suhail typed "yes" on 2026-12-19, 08:41 UTC. The freeze is a separate, later commit.
