# M1 — closure note (2026-12-02)

**Status: CLOSED.** M1 and its friction extension M1C are verified and
archived from a clean commit. Further changes need a new frozen spec.

## What M1 is
A 2-DOF planar model of the rope-shovel front end (saddle revolute q₃, crowd
prismatic d₄), Machine A parameters (Rasuli 2014, Table II), built in Simscape
Multibody and driven by prescribed motion (inverse dynamics):

- τ₃ = (Izz + m r²) q̈ + 2 m r ḋ q̇ + m g r cos q + fv3 q̇ [+ fc3 tanh(q̇/ε₃) in M1C], r = d₄ − 1.32
- F₄ = m d̈ − m r q̇² + m g sin q + fv4 ḋ [+ fc4 tanh(ḋ/ε₄) in M1C]

Parameters identified linearly: θ = [m, m c, m c² + Izz, fv3, fc3].

| | M1 | M1C |
|---|---|---|
| Model | `model/ShovelSimulatorr2025b.slx` (MD5 6d413436…) | `model/ShovelSimulatorr2025b_M1C.slx` (MD5 bb18f3b0…) |
| Friction | viscous only | viscous + Coulomb (tanh, ε₃ = 0.0003 rad/s, ε₄ = 0.002 m/s) |
| Parameters | `shovel_params("M1")` | `shovel_params("M1C")` |
| Coulomb regressor column | sign(q̇) (fc3 = 0) | tanh(q̇/ε₃) — matches the plant |

## Evidence (cite these)
Closure run, frozen spec `experiments/2026-12-02_m1_closure/SPEC.md`, clean
commit 7e26eba, all gates and cases PASS (`M1_closure_log.txt`):

| Case | Result |
|---|---|
| A — M1, sensed accelerations | N = 365; forward RMSE 1.3516e-06 N m / 8.1639e-11 N; all five estimates identical to the 2026-07-30 reference |
| B — M1, `gradient()` accelerations | Izz 125,803.6 (−56.3 %), fv3 +70.4 %: numerical differentiation biases identification |
| C — M1C, tanh column | all five parameters within 6.4e-09 relative of truth (fc3 = 340 N m) |
| D — M1C, sign column | fv3 +3.63 %, fc3 −2.53 %: a friction-law mismatch leaks into the parameters |

Supporting: `experiments/2026-07-15_trim_ablation/` (trim has no effect),
`experiments/2026-12-02_boombase_check/` (Boom Base values have no effect),
conditioning cond(Y) column-scaled 82.2 (M1) / 87.2 (M1C).
Every number: `claims.md`, section "Our results (Stage 1)".

## Explained small effects
- Forward RMSE floor ≈ 1.35e-6 N m and fv3 = 3800.000024: the revolute damping
  typed into the dialog as 66.322512 instead of 66.3225115758 N m/(deg/s).
- Identification residual ≈ 0 in M1 by design (no external force). From M2
  on, the same residual carries τ_load.

## What M1 does NOT show (limits for papers)
- **Verification, not validation**: noise-free simulation with the same
  structure as the identified equations. No real-machine data.
- Planar, 2 DOF; boom fixed (Boom Base 135,000 kg / 8 m / 2.5e6 kg m² are
  unsourced placeholders with no effect here — must be sourced before swing).
- Machine A (Rasuli 2014) parameters, not the WK-20.
- [2026-12-22, M1 finding M1-01] Actuation: the model drives the saddle with a joint torque; on the
  shovel the hoist rope and the crowd rack drive the handle, and the field gives motor currents.
  Removed only by a rope- and rack-driven plant (master plan Phase 3, G1) and the actuation map (M5).

## Records kept (no-deletion policy)
- Original Stage-1 record: `experiments/2026-07-07_stage1_final/`
- Reproduction reference: `scripts/stage1_results.mat` (2026-07-30)
- Model history and decisions: `model/CHANGELOG.md` (rename dropped; intern's
  `FourDOFShovelSimulator.slx` kept, unused)
- Failed closure attempts 1 and 2 logs, kept in the closure folder.

## Open, not blocking
- Cause of the residual spikes near 10 s and 20 s in case B.
- `verify_m1c_clean.m` line 1 changes directory to the main checkout.
- M1C friction blocks hold their own constants (checked by gate G2 every run).

## Dated notes
- [2026-12-22, M1 finding M1-13] Case A's crowd-RMSE check (8.1639e-11 N within ±5e-15 N) is below
  cross-platform round-off: on MATLAB R2026b it gives 8.2262e-11 N, so the R0 batch
  (`reproduction/R0_2026b_M1M2/RESULTS.md`) reports M1-CLOSE "Not reproduced". Left as a round-off
  miss by Suhail's decision (22 Dec); no rerun. Every other check of cases A to D reproduced.
