# M2 — Known External-Load Residual

## Status

STATUS DEFINITIONS AND MILESTONE STATE (AUDITED 2026-11-17; RE-AUDITED 2026-11-19):

M2 is CLOSED WITH OPEN ITEMS. The 2026-11-19 audit (audit/M2/M2_AUDIT_FINDINGS.md)
recomputed every headline number from the raw saved signals and re-simulated six
archived cases with the current model (bit-identical). Load recovery (P01-P05,
P08B rev2) stands. Open items: P07 leakage sign corrected (F1); the P06
"optimal L_n = 2.80 m" run is an unsourced design point (F2); Test2 calibration
was run from uncommitted code after an unexplained FAIL -> PASS (F3).

- MS02P01: CLOSED (Simulation-Verified). Numerical floor: 2.00e-06 N m (q3), 2.91e-10 N (d4).
- MS02P02: CLOSED (Simulation-Verified). Exact recovery under motion-prescribed trajectory: slope -1.000000, 1-R^2 = 7.67e-24 (q3).
- MS02P03: CLOSED (Simulation-Verified, 2026-09-02). Amplitude sweep 10-1000 kN linear (slope -1.000000). Absolute error is approximately 2.00e-06 N m, varying by 0.1% across a 100x amplitude range due to finite-precision round-off; relative error scales as 1/F (2.7e-11 to 2.7e-13). Matches claims.md.
- MS02P04: CLOSED (Simulation-Verified, 2026-09-04). Frequency sweep: s_in/s_co ratio invariant under common frequency; stroke-dependent identifiability measured across 10 trajectories.
- MS02P05: CLOSED (Simulation-Verified, 2026-11-18, run 20261118_145954 from commit 15d918e). Spec frozen 2026-11-17 (2dd61f7), amendment 1 before the run. Part 2 (Simscape, M2_LoadInjection_P05.slx): read-back identical to the baseline, control differs; slope -1.000000 on both channels at all 10 centres including q3 = 0. Part 1 (analytic): two-channel separability of load vs dipper-mass error = 13.83 sin(2 q3), zero for a horizontal handle inside both E1 and E2; dynamic help near q3 = 0 <= 2.4% g at field rates. Design constraint: tare/payload separation must come from the cycle phase or configuration diversity, not from quasi-static two-channel separability near q3 = 0. The 9 Nov runs remain pilot spot-checks. Results: M2/experiments/05_configuration_sweep/rev2/.
- MS02P06: RE-EVALUATED SAME-MOTION CONDITIONING (2026-11-17). Formal SVD across 12 trajectories resolves single-channel saddle collinearity (theta = 0.23 deg) via joint 2-channel estimation:
  - Like-for-Like at handle rate comparable to Rasuli field data (omega_traj = 0.314 rad/s, peak q3dot ~ 0.082 rad/s): Single-channel kappa_2 = 497.71 -> Joint 2-channel kappa_2 = 22.45 (a 22x reduction at s_bar = 10 m, provisional until noise-based weighting via P05 Map 3).
  - Fast Trajectory Stress Test (omega_traj = 1.36 rad/s, 4.4x field speed): Single-channel kappa_2 = 153.71 -> Joint 2-channel kappa_2 = 3.77 (41x reduction).
  - Note on Dimensional Weighting: Both kappa_2 and the joint subspace angle depend on crowd weighting s_bar (ratio of N m to N): for Narrow Bi at omega_traj = 0.314 rad/s, theta_joint changes with s_bar (1.08 deg at s_bar=1 m, 5.10 deg at s_bar=10 m, 1.30 deg at s_bar=100 m; verified in m2_check_kappa_repro.m).
  - 2026-11-19 audit: 497.71 -> 22.45 and 153.71 -> 3.77 recomputed from the Simscape archives (match). The 2026-11-18 noise-weighting run ("optimal L_n = 2.80 m", 495.87 -> 41.42, 12x) is NOT a result: L_n = 2.80 m is a hard-coded, unsourced constant, it is not the conditioning optimum (22.44 at L_n = 9.55 m), its pass thresholds were not pre-registered, and it used omega = 0.314 instead of pi/10. The 22x figure at s_bar = 10 m stays the provisional headline until drive noise is measured.
- MS02P07: CORRECTED (2026-11-19 audit F1). The archived "+144.5% inertia / +191.9% viscous" figures are a projection of the wrong-c model error onto the nominal parameter directions (model minus truth), not an identification result. Identifying Md, Izz, fv3, fc3 with c held 0.10 m too large gives:
  - Rotational Inertia: Izz = -122,381 kg m^2 (-142.5%, negative: non-physical)
  - Viscous Friction: fv3 = -3,394 N m s/rad (-189.3%, negative)
  - Dipper Mass: 53,554 kg (-1.37%)
  - Coulomb Friction: +363 N m (true 0)
  - One trajectory only (wide E0, 45 +/- 15 deg, 0.698 rad/s, saddle channel); magnitudes are trajectory-dependent.
  - Scientific Takeaway (unchanged, stronger): front-end geometry and COG lever arms must be calibrated before rotational inertia or friction identification can be trusted.
- MS02P08:
  - Part A (In-Sample Archive Tabulation): 17 motion-prescribed Simscape archives; recovery holds to numerical precision, max NRMSE_q3 = 9.71e-10% (corrected 2026-11-19 from "< 4.3e-10%"). The 2026-11-09 script only copied stored metrics; the 2026-11-19 audit recomputed them from raw signals.
  - Part B Rev 1 (in-script forward ODE, code check): SUPERSEDED.
  - Part B Rev 2 (MS02P08B): CLOSED (Simulation check under parameter mismatch, PASS 2026-11-18, run 20261118_130959 from clean f433c76). Torque-driven Simscape plant; wrong parameters (+5% Md, +10% Izz, c +0.05 m) give Fy bias +21.90 kN (E0) / +21.32 kN (E1), as predicted. The bias is almost entirely the gravity term, so this tests mass/COG errors, not inertia errors. Results: M2/experiments/08_held_out/rev2/.
  - Test2 calibration on the P08B data (2026-11-18): consistency check only. Run from uncommitted code; the first run failed (Izz -17.8%, fv3 +200%) and a run 3.5 min later passed after an unrecorded change; not pre-registered; uses the known applied force. Not citable until the change is explained.

The excitation-trilemma gate is conditionally resolved; fails near q3 = 0 deg where quasi-static separability vanishes.
I_zz ambiguity was resolved on 2026-07-23 (claims.md line 13, status V).

## Downstream Milestone References
For downstream implementations and verified results, refer to their respective milestone documentation:
- **M3 (Momentum Observer):** Acceleration-free 30 Hz discrete observer suite in [M3/](M3/).
- **M4 (Noise and Uncertainty):** Six sensor stress and EIV protocols audited in [M4_README.md](M4_README.md).
- **M5 (Electromechanical Digital Twin):** Multi-rate drive model and adaptive innovation gating in [M5/](M5/).
- **M6 (3D Kinematics & Compliance):** 4-DOF Euler-Lagrange front-end model in [M6/](M6/).

## Part identification

M2 is Milestone 02. Each experimental Part is identified as MS02Pxx,
where MS02 denotes Milestone 02 and Pxx denotes the Part number.

The Part identifier is the research identity; the existing directory names
remain unchanged.

    MS02P01  01_zero_force
    MS02P02  02_known_load
    MS02P03  03_amplitude_sweep
    MS02P04  04_frequency_sweep
    MS02P05  05_configuration_sweep
    MS02P06  06_identifiability
    MS02P07  07_model_perturbation
    MS02P08  08_held_out

Results summary:

    MS02P01  01_zero_force
             numerical floor: 2.00e-06 N m (q3), 2.91e-10 N (d4);
             relative 7.04e-13 and 6.46e-16

    MS02P02  02_known_load
             exact recovery: slope -1.000000, 1-R^2 = 7.67e-24 (q3),
             max error / peak reference = 2.7e-12

    MS02P03  03_amplitude_sweep
             Six verified force levels: 10, 50, 100, 200, 500 and 1000 kN.
             Recovery slope was -1.000000 on both generalized-force channels.
             Relative error decreased as 1/F; absolute error varies by ~0.1%
             (finite-precision round-off).

    MS02P04  04_frequency_sweep
             10 Simscape trajectories (5 wide, 5 narrow). Dynamic ratio
             follows omega^2 scaling. Demonstrates common-frequency limitations.
             Narrow 1-r 8.07e-06 -> 8.46e-05 end to end, not monotonic
             (4.49e-07 at 0.5 rad/s).

    MS02P05  05_configuration_sweep
             Rev 2 (run 20261118_145954): Part 2 Simscape recovery slope
             -1.000000 on both channels at all 10 centres, including q3 = 0.
             Part 1 analytic separability map over q3 in [-60, +70] deg and
             d4 in [4, 11] m with E0/E1/E2 overlays (E2 = [-45, +25] deg);
             separability is zero at q3 = 0. The 9 Nov d4-bias runs
             (7.75, 8.75, 9.77 m) remain pilot spot-checks.

    MS02P06  06_identifiability
             Formal SVD suite on 12 trajectories. Like-for-like at 0.314 rad/s:
             saddle collinearity (kappa_2 = 497.71) resolved by joint 2-channel
             estimation (kappa_2 = 22.45, 22x reduction). Fast trajectory reaches
             kappa_2 = 3.77 under 1.36 rad/s (4.4x normal speed).
             The 2026-11-18 "L_n = 2.80 m, 12x" run is an unsourced design
             point, not a result (audit 2026-11-19, F2).

    MS02P07  07_model_perturbation
             10 parameter perturbation cases, one trajectory. With the lever
             arm c held 0.10 m too large, identification drives Izz and fv3
             negative (-142.5%, -189.3%). The earlier "+144% / +192%" was a
             projection of the model error, sign reversed (audit F1).

    MS02P08  08_held_out
             Part A: 17 in-sample Simscape archives (max NRMSE 9.71e-10%).
             Part B Rev 2 (MS02P08B): torque-driven Simscape plant under
             parameter mismatch, all gates G0-G5 pass; Fy bias +21.90 / +21.32 kN.

Scope of these results. Module 02 and P05 verify the force-to-generalized-force
mapping and the subtraction identity under motion-prescribed joints with exact
sensing. Identifiability requires joint crowd-saddle estimation. Payload mass
recovery alters D(q), C(q,qdot), G(q) and is evaluated separately (Milestone M7).

## Scientific question
Can the frozen, independently validated M1 mechanical model recover a known
external generalized load from an independent measured torque signal?

Core residual:

    tau_load(t) = tau_measured(t) - tau_model(q(t), qdot(t), qddot(t))

The M1 model's equations and parameters are FROZEN. Its OUTPUT is not constant:
tau_model is recomputed from the observed state at every instant.

## Excitation mode (important)
The baseline M2 experiments are MOTION-PRESCRIBED: the joints follow a commanded
trajectory and Simscape computes the torque required. Injecting an external load
therefore does NOT change the trajectory; it raises the required torque. This
isolates the force-to-generalized-force mapping as the only thing under test.

A TORQUE-DRIVEN variant, in which the load does alter the motion, is run
separately (08_held_out / follow-on) as a model-generalisation check.

## Independence of the measurement
tau_measured must come from the Simscape joint-torque sensor (independent oracle).
It must NEVER be computed from q, qdot, qddot and the known parameters, which
would merely reproduce tau_model and make the test circular.

The model is given only kinematic observables. It is never given the injected
force. That the load influences qddot is not circularity: the model answers
"what torque would the nominal machine require for this motion?", and the excess
is the residual.

## Load definition (baseline scope)
Baseline M2 uses a KNOWN TIME-VARYING POINT LOAD applied at the bail station on
the handle axis, distance d4 + 1.5 m from the saddle pivot, with eccentricity
e = 0 (consistent with report assumption A10).

    p = [ (d4 + 1.5) cos q3 ; (d4 + 1.5) sin q3 ]
    Q = J^T F

    Q_q3 = (d4 + 1.5) * (Fy cos q3 - Fx sin q3)      [N m]
    Q_d4 = Fx cos q3 + Fy sin q3                      [N]

Naming note: "bail station" is a convenience label for the prismatic joint's
follower-frame origin. The 1.5 m datum is a v4 Simscape construction choice, not
a machine dimension (see M2_nomenclature.md), and correspondence to the physical
bail on a P&H 2100 is NOT established. Immaterial to M2, which verifies a
mapping; material at M7, where the payload centroid migrates as the dipper fills.

The station has been confirmed empirically rather than from the model tree: a
deliberately wrong station moves the regression slope to -1.378454, while the
assumed station d4 + 1.5 returns -1.000000.

Distributed / contact loading, which would require Q = integral of J(s,q)^T f(s,t) ds,
is deliberately deferred to a later milestone.

## Known limitation to state in any write-up
Payload is physically a MASS change, not a pure external force. A mass m_t at the
bail contributes to the inertia, Coriolis AND gravity terms; a force injection
reproduces only the gravity contribution. M2 therefore validates the
force-to-generalized-force mapping; it does NOT validate payload recovery.

## M2 sequence
    00_design                 frozen experiment design specification
    00_archive                superseded results, retained with provenance
    01_zero_force             numerical floor; GATE - do not proceed if this fails
    02_known_load             baseline recovery against truth
    03_amplitude_sweep        linearity
    04_frequency_sweep        local bandwidth (see caveat below)
    05_configuration_sweep    two per-coordinate observability maps
    06_identifiability        load vs parameter-error separability
    07_model_perturbation     fingerprint library (dm, dIzz, dc, dfv)
    08_held_out               held-out validation (blinded only if a third party
                              generates the load file)

Caveat for 04: the channel is configuration-dependent, so a frequency response is
LOCAL to the operating trajectory. Single-frequency results do not compose to
broadband performance; a separate multisine or chirp test is required for any
broadband claim.

## Metrics
Report NRMSE together with peak-magnitude error and peak-time error. A residual
can track well on average while the transient is shifted in time, and the
diagnostic information lives in the transients.

Report 1-R^2 computed directly as ssRes/ssTot, never as 1 - R2: at R^2 ~ 0.99995
the subtraction discards most of the significant figures, and the identifiability
results depend on that quantity.

Diagnose contamination by regressing the residual onto the sensitivity basis
(phi_m, phi_I, phi_c, phi_f), NOT by correlating the error with qddot3: on
sinusoidal trajectories qddot3 and cos q3 are themselves correlated, so a
non-zero correlation does not establish causation.

For shape comparison between sensitivity columns, use mean-removed Pearson
correlation, not cosine similarity on raw vectors. The estimator fits a free
intercept, so the constant direction carries no information and must be projected
out. The two metrics give different RANKINGS - see LEARNING.md.

## Repository rule
M1 is the frozen foundation. M2 may use the validated M1 model but must not
silently modify M1 evidence or parameters.

## Scripts
    M2/scripts/recover_load.m            run a case, compute metrics, save with
                                         git provenance
    M2/scripts/sensitivity_diagnostic.m  load-vs-mass column comparison
    M2/scripts/plot_m2.m                 publication figure set

## Shared project files
LEARNING.md, research_log.md, claims.md, README.md remain at repository root
because they are continuous across M1 -> M2.