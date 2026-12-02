# M1 closure run — frozen specification (2026-12-02)

Frozen in git **before** the run. The run script is `M1/scripts/run_M1_closure.m`.
It refuses to run from a repository with uncommitted changes and records the
commit hash, MATLAB version and the MD5 of both models.

## Purpose

Archive, from a clean commit, the M1 results that were so far only check runs
or "previous runs", so M1 can be closed and cited:

1. the frozen M1 Stage-1 result, reproduced with the current scripts;
2. the gradient-differentiation study behind claims.md row 49 (Izz biased to
   125,804 kg m² with `gradient()` accelerations);
3. the M1C (Coulomb friction) identification with the matching tanh column;
4. the M1C sign-vs-tanh ablation (identification column ≠ plant friction law).

## Models and settings

| Item | Value |
|---|---|
| M1 model | `M1/model/ShovelSimulatorr2025b.slx` (VariableStepAuto, as committed) |
| M1C model | `M1/model/ShovelSimulatorr2025b_M1C.slx` (ode15s, as committed) |
| M1C output times | set **in memory** to M1's output times (`SpecifiedOutputTimes`), so both give the same samples; models are never saved |
| Parameters | `shovel_params("M1")` / `shovel_params("M1C")` |
| Script | `validate_and_identify` v5.3, `T_TRIM` = 0.5 s |
| Simulink cache | `tempdir` (keeps the repository clean) |

## Pre-checks (gates)

- **G0** repository clean (`git status --porcelain` empty); commit hash recorded.
- **G1** MD5 of both `.slx` files recorded.
- **G2** the Coulomb constants inside the M1C MATLAB Function blocks equal
  `shovel_params("M1C")`: Fc = 340 N m, eps = 0.0003 rad/s (revolute);
  Fcoulomb = 480 N, eps = 0.002 m/s (prismatic).

## Cases and predictions (written before the run)

| Case | Run | Prediction | Basis |
|---|---|---|---|
| **A** | M1, sensed accelerations | N = 365; forward RMSE 1.3516e-06 N m and 8.1639e-11 N; all five estimates equal `M1/scripts/stage1_results.mat` (2026-07-30) to relative 1e-6 (fc3 to 1e-6 N m) | check runs of 2026-12-02 |
| **B** | M1, `ForceGradient=true` | Izz estimate within ±1 % of 125,804 kg m² (bias about −56 %) | claims.md row 49 |
| **C** | M1C on M1's grid, tanh column | N = 365; all five estimates within relative 1e-6 of truth (54,300 kg; −1.32 m; 287,900 kg m²; 3,800 N m s/rad; 340 N m) | check run job 010 |
| **D** | Same data as C, sign column | fv3 error between +3.0 and +4.3 %; fc3 error between −3.0 and −2.0 % | check run of 2026-12-02 (+3.63 %, −2.53 %) |

A prediction that fails is reported as failed, with the measured value; it is
not re-run with changed settings. If B fails, claims.md row 49 is superseded by
the archived value.

## Outputs (this folder)

`run_A_M1.mat`, `run_B_M1_gradient.mat`, `run_C_M1C_tanh.mat`,
`run_D_M1C_sign.mat`, `M1_closure_summary.mat`, `M1_closure_log.txt`.

## Amendment 1 (2026-12-02, before any simulation ran)

Attempt 1 (commit c734595, 18:24) stopped at G0: the script opened
`M1_closure_log.txt` before checking the repository, so its own new log made
the repository dirty. No model was simulated and no case ran. The script now
checks G0 before writing any file. The attempt-1 log is kept as
`M1_closure_log_attempt1_G0fail.txt`. Cases, predictions and settings are
unchanged.

## Amendment 2 (2026-12-02, before any simulation ran)

Attempt 2 (commit dae7de4, 18:24:38) also stopped at G0 with the same
message: the MATLAB session ran its cached copy of the attempt-1 script, not
the amended file on disk. No model was simulated. The job runner now calls
`rehash` and `clear functions` before every job. The attempt-2 log is kept as
`M1_closure_log_attempt2_G0fail_cached.txt`. Script, cases, predictions and
settings are unchanged from amendment 1.

## Limits

Noise-free, motion-prescribed (inverse-dynamics) simulation with the same
structure as the equations: these are **verification** results (derivation,
regressor algebra, excitation), not validation against a real machine.
Machine A parameters (Rasuli 2014).
