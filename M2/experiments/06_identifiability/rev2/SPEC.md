# MS02P06 rev2: identifiability to the frozen method, with a labelled crowd-channel extension

**FROZEN 18 December 2026.** Approved by the user as drafted (18 Dec 2026). After this commit the spec is not edited; results and any failed prediction go in RESULTS.md. Written for the user's review. After approval it is
committed before any run and not edited after the run; results and any failed prediction go in
`RESULTS.md`.

- User decision, 3 December 2026: **option 1**. The main test follows the frozen Module 06
  method exactly. The crowd channel is added as a clearly labelled extension, with L_n by
  **A** only (a sweep).
- Draft change, 3 December 2026 (before freeze): option B (L_n = RMS(τ3)/RMS(f4)) was dropped
  at the user's decision. Its justification was a noise assumption, and M2 is noise-free
  (design spec, Module 05 section, line 256; lines 343–344: "the noise weighting is a design choice until drive noise
  is measured"). Noise belongs to M4. A noise-based L_n waits for measured drive noise.
- Planned run script: `M2/scripts/run_MS02P06_rev2.m` (analysis only; no Simulink model is run).

## Why

The audit of 3 December 2026 (`M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md`, findings 1–3
and the Addendum) found:

1. P06 (commit `202ce39`, 18 Nov 2026) was not run to the frozen method
   (`M2/experiments/00_design/M2_Experiment_Design_Specification.md`, lines 414–512, frozen
   2026-09-02). It used two columns only: no I_zz, c, f_v3 or constant column, no resolution-prior
   scaling, and no angle between the load column and the nuisance subspace.
2. L_n = 2.80 m has no source. It was introduced unsourced by an Antigravity agent and later
   justified with invented noise values (Addendum A). The only value computed from real signals
   was 7.13 m.
3. The pass rule cond(Y_W) < 20 also has no source. It was written in the same Antigravity
   planning file that introduced 2.80 (`sub_orch_m3_batch2/SCOPE.md`, Test 8). It is **not used**
   here.
4. The paper 1 headline (θ = 29.70°, κ = 3.77) is at ω = 1.36 rad/s, not field speed.

**Questions.**

1. At field speed (π/10 rad/s), on the wide and the narrow crowd stroke, what is the angle
   between each load column (vertical F_y, horizontal F_x) and the subspace of the nuisance
   columns (M_d, I_zz, c, f_v3, constant), using the saddle channel only?
2. What are the singular values and κ of the scaled matrix, and how does κ depend on the
   resolution priors?
3. **Extension:** when the crowd channel is added with a row weight L_n, how do the angle and κ
   change across L_n?

## Input data (no new simulation)

The kinematics and model torques come from the frozen MS02P04 rev2 run (job 118, commit `ad90608`,
results commit `2f3882c`, all gates and P1–P10 PASS). That run used the exact-damping model ED,
motion-prescribed, at ω_traj = π/10.

| Name | File (`M2/experiments/04_frequency_sweep/rev2/`) | MD5 | Stroke |
|---|---|---|---|
| WIDE | `MS02P04_rev2_ED_W_w0p314.mat` | `8945b8501695c86243449a5e7437f8aa` | A_d4 = 2, B_d4 = 8.75 m |
| NARROW | `MS02P04_rev2_ED_N_w0p314.mat` | `9f5c142b3775d0cf235116c9920216a9` | A_d4 = 0.27, B_d4 = 9.77 m |

q3 = 45° ± 15° in both. Signals used, from `R.sig`: q3, q3d, q3dd, d4, d4d, d4dd, tau3_model,
f4_model.

**Window:** t ∈ [10, 30] s, one whole trajectory period at π/10. This is the "periods" window of
MS02P04 rev2.

**Parameters:** read from `M1/scripts/shovel_params.m` only: M_d = 54,300 kg (line 41),
I_zz = 287,900 kg m² (line 54), c = x_ref − L_COG = −1.32 m (line 44), f_v3 = 3800 N m s/rad
(line 57), f_v4 = 1473 N s/m (line 62), g = 9.80665 m/s² (line 38), bail station x_ref = 1.50 m
(line 43).

## Method A: main test (frozen Module 06, saddle channel only)

With r = d4 + c and s = d4 + x_ref, the columns are ∂τ3/∂(parameter):

| Column | Expression | Units | Frozen spec |
|---|---|---|---|
| s_Fy (load, vertical) | s cos q3 | m | item 2 |
| s_Fx (load, horizontal) | −s sin q3 | m | the "redo for general force" of line 495 |
| s_Md (mass, full) | r² q̈3 + 2 r ḋ4 q̇3 + g r cos q3 | m²/s² | item 3, lines 463–472 |
| s_Izz | q̈3 | rad/s² | item 4 |
| s_c | M_d (2 r q̈3 + 2 ḋ4 q̇3 + g cos q3) | N | item 4 |
| s_fv3 | q̇3 | rad/s | item 4 |
| 1 | constant | – | items 4, 6 (explicit column) |

The load columns follow `M2/scripts/recover_load.m:211` (Q_q3 = s (F_y cos q3 − F_x sin q3)).
The mass column is the full derivative, not the gravity-only form (frozen spec line 492).

**Scaling (item 5).** Each column is multiplied by its resolution prior δ, so that one unit of the
scaled column is the smallest change that matters. The values below are **design choices with no
measured or literature source**. User decision, 3 December 2026: keep these values, labelled
"design choice, no source". Replace them if an accuracy requirement (CMPDI, supervisor, field)
becomes available.

| Prior | Value (design choice, no source) | Reason |
|---|---|---|
| δF (F_x and F_y) | 10 kN | Smallest load level tested in MS02P03 (a tested level, not a requirement) |
| δM_d | 543 kg | 1 % of M_d |
| δI_zz | 2,879 kg m² | 1 % of I_zz |
| δc | 0.05 m | Size of the c mismatch in MS02P08B rev2 |
| δf_v3 | 38 N m s/rad | 1 % of f_v3 |
| δ(constant) | 1 kN m | Choice |

Because these are choices, κ is also reported for a second scaling, unit-norm columns, which uses
no priors. The **angle does not depend on column scaling** (frozen item 7), so the main result
does not depend on these values.

**Reported, for each stroke (WIDE, NARROW) and each load case:**

- Load cases: **V** (s_Fy as the load column), **H** (s_Fx), **VH** (both load columns; the angle
  of each to the span of the nuisance columns plus the other load column).
- The angle θ between the load column and the nuisance subspace, in degrees (principal angle).
- Singular values and κ of the prior-scaled matrix, and κ of the unit-norm matrix.
- Quasi-static check: RMS(r² q̈3 + 2 r ḋ4 q̇3) / RMS(g r cos q3) (frozen MAGNITUDE item).

## Method B: extension (crowd channel, labelled as not part of the frozen method)

The crowd-channel rows are added below the saddle rows and multiplied by L_n (metres), which
converts N into N m. The crowd columns are ∂f4/∂(parameter): s_Fy4 = sin q3, s_Fx4 = cos q3,
s_Md4 = d̈4 − r q̇3² + g sin q3, s_c4 = −M_d q̇3², a column f_v4 (ḋ4, zero in the saddle rows),
and a separate constant column for the crowd channel. I_zz and f_v3 are zero in the crowd rows.

**L_n (sweep, option A):** 81 values, logarithmically spaced from 0.1 to 100 m, plus the three
design-choice values of P05 Map 3, L_n = 1, 3 and 10 m (design spec lines 276–279), which are
reported separately. Every value gets the angle and κ. The minimum-κ L_n is reported as a
description of the curve, **not** as an "optimum". L_n is a design choice, not a noise ratio:
M2 is noise-free. The audit's earlier estimate of 8.34 m has no saved computation and is not
used.

## Gates

- **G0:** the repository is clean before any file is written; the commit is recorded.
- **G1:** the two input MD5s equal the values above.
- **G2:** tau3_model and f4_model recomputed from the stored kinematics and `shovel_params.m`
  equal the stored `R.sig.tau3_model` and `R.sig.f4_model` to a relative error ≤ 1e-12. This
  checks that the same model and parameters are used.
- **G3:** the window holds one whole period: the realised q3 at t = 10 s and t = 30 s differ by
  ≤ 1e-6 rad.

## Verdict

Following frozen item 8, the verdict is in words (well conditioned, poorly conditioned, near
rank-deficient), and there is **no numeric pass mark**. The frozen method does not define where
those words begin. So this run **reports the numbers and assigns no label**. Any mapping from
angle to label must be decided by the user, with a reason, before it is applied. If the user
decides it before freeze, it is written here.

## Predictions

All predictions come from **smoke job 138** (3 December 2026, 17:42:26–17:42:28, MATLAB R2025b
Update 5). It ran this script (`run_MS02P06_rev2.m`, MD5 `a47169a87e870e002fd115773d550f52`) in
smoke mode on an uncommitted tree at commit `3079903`. It wrote to tempdir only. Gates G1, G2 and
G3 all PASSED there.

The computation is deterministic, with the same inputs and no simulation. **Tolerance:** each
value printed in the frozen-run log must equal the value below at the printed precision, i.e.
within half a unit of the last printed digit. Each stated value is rounded as printed in the job
138 log. The full-precision smoke results were saved to tempdir as
`MS02P06_rev2_results.mat` (MD5 `a6814572e8633446eba9a2bf75d1bc9f`). That file is not kept in the
repository, and its MD5 changes with the save time, so it identifies the smoke output only.

| | Prediction | Basis |
|---|---|---|
| P1 | G2: tau3_model and f4_model relative error 0 in both strokes; G3: window [10, 30] s, 1 period, 2001 samples | job 138 |
| P2 | Saddle angle (deg), WIDE: V 0.001449; H 0.002957; VH 0.000057, 0.000117 | job 138 |
| P3 | Saddle angle (deg), NARROW: V 0.000162; H 0.000960; VH 0.000000, 0.000002 | job 138 |
| P4 | κ(prior), WIDE: V 3.6909e+06, H 3.0130e+06, VH 1.9903e+08; κ(unit): 9.3924e+04, 8.9338e+04, 3.5051e+06 | job 138 |
| P5 | κ(prior), NARROW: V 1.4118e+07, H 7.9199e+06, VH 1.1209e+10; κ(unit): 8.5690e+05, 5.6349e+05, 4.6925e+08 | job 138 |
| P6 | Quasi-static ratio: WIDE 0.023779, NARROW 0.022481 | job 138; frozen spec lines 502–503 give 0.024843 (wide) and 0.023414 (Bi band) for other trajectories |
| P7 | Extension, minimum κ(unit) and its L_n: WIDE V 2.1622e+03 at 0.9441 m, H 1.6262e+02 at 27.3842 m, VH 2.4091e+03 at 2.0535 m; NARROW V 9.8751e+02 at 21.1349 m, H 2.1202e+02 at 14.9624 m, VH 5.9041e+04 at 12.5893 m | job 138 |
| P8 | Extension at L_n = 1, 3, 10 m: the angles and κ(unit) printed in the job 138 log (WIDE H angle 0.165349, 0.454314, 1.135262 deg; NARROW H angle 0.119972, 0.324907, 0.809558 deg) | job 138 |
| P9 | Reproduction of the 18 November construction: κ_saddle 495.8728, κ(L_n 2.80) 41.4195, κ(L_n 10) 22.4453 | job 138; AUDIT finding 2 (495.87, 41.42, 22.45) |

**What these predictions are.** They are the smoke values, so this run is a provenance run, not a
blind test. Its value: every P06 number becomes traceable to a frozen spec, a committed script and
a clean-tree run. A failed prediction is reported as failed, with its value. There is no re-run
with changed settings.

**Extension κ.** In the extension, κ is reported for unit-norm columns only. A prior-scaled κ
would need resolution priors for f_v4 and the crowd constant, which the user has not set.

## Outputs (`M2/experiments/06_identifiability/rev2/`)

- `MS02P06_rev2_results.mat`: per stroke and load case, the columns, angles, singular values,
  κ for both scalings, the L_n sweep (with 1, 3 and 10 m), and provenance (commit, MATLAB version, input MD5s).
- `MS02P06_rev2_log.txt`
- Figures generated from the saved `.mat` only, with every label computed.

## What stays the same

- The 18 November files (`M2_identifiability_weighting_*`, `run_MS02P06_IdentifiabilityWeighting.*`)
  and claims row 135 are kept. Corrections are added beside them, with nothing deleted.

## Limits

- Noise-free, motion-prescribed, one station (bail), Machine A parameters.
- **Local:** every number holds only for this trajectory (frozen item 9): q3 = 45° ± 15°, the
  stated strokes, ω_traj = π/10, one 20 s period.
- The load is treated as a constant unknown per column (frozen item 2). A time-varying load is not
  tested.
- Coulomb friction (f_c3, f_c4) is not a column, as in the frozen item 4 list.
- The crowd extension and the L_n sweep are outside the frozen Module 06 method. They are
  reported as an extension.
- No noise of any kind (M2 is noise-free; noise is M4).
- Prerequisite (frozen, line 456): modules 03, 04 and 05. 03 and 04 have rev2 runs (2–3 Dec 2026).
  05 is closed (run 20261118_145954) but has not been audited.
