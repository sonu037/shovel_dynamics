# M2 — Known External-Load Residual

## Status

STATUS DEFINITIONS AND MILESTONE STATE (AUDITED 2026-11-17):

- MS02P01: CLOSED (Simulation-Verified). Numerical floor: 2.00e-06 N m (q3), 2.91e-10 N (d4). [Corrected 2026-12-02, MS02P01 rev2: the q3 value is the saddle damping typed as 66.322512 instead of 3800*pi/180 (a 4.24e-7 N m/(deg/s) rounding, scales with q3dot), not round-off; with the exact damping the q3 floor is 1.86e-09 N m. The d4 value is round-off. See 01_zero_force/rev2/.]
- MS02P02: CLOSED (Simulation-Verified). Exact recovery under motion-prescribed trajectory: slope -1.000000, 1-R^2 = 7.67e-24 (q3). [2026-12-02, MS02P02 rev2: the original model never applied Fx (F0_x unused by any block). On a built copy with Fx wired in and exact damping, Fx alone and Fx+Fy are recovered with slope -1.0000000 on both channels, max error ~2e-09 N m; dropping Fx from J'F gives 1-R^2 = 0.925. See 02_known_load/rev2/. The wrong-station file M2_100kN_0p1111Hz_s-1p32.mat in 02_known_load is a P06 identifiability result.]
- MS02P03: CLOSED (Simulation-Verified, 2026-09-02). Amplitude sweep 10-1000 kN linear (slope -1.000000). Absolute error is approximately 2.00e-06 N m, varying by 0.1% across a 100x amplitude range due to finite-precision round-off [corrected 2026-12-02: due to the damping rounding, see MS02P01 rev2]; relative error scales as 1/F (2.7e-11 to 2.7e-13). Matches claims.md. [2026-12-03, audit M2/audit/MS02P03_P04_audit_2026-12-03, P03-1: confirmed on the six archives, corr(error, damping-rounding term) >= 0.99999966; remainder 2.2e-09 to 5.0e-09 N m.]
- MS02P04: CLOSED (Simulation-Verified, 2026-09-04). Frequency sweep: s_in/s_co ratio invariant under common frequency; stroke-dependent identifiability measured across 10 trajectories. [2026-12-03, audit + MS02P04 rev2 (spec frozen ad90608, run from clean ad90608, see 04_frequency_sweep/rev2/RESULTS.md): reproduces the 2026-09-04 files exactly. Corrections: the 18.1-19.0 inertia/Coriolis ratio is the narrow stroke only (wide 2.46-2.62); narrow 1-r at 1.36 rad/s is 8.464e-05, not 8.53e-05, and has a real dip at 0.5 rad/s; the 25 s window holds non-integer periods, and over whole periods R_dyn scales 18.63x / 18.66x against 18.66x expected (closes the 2026-09-07 open item). Added: a horizontal load is recovered exactly and is at least 3x (wide) / 81x (narrow) more separable from a dipper-mass error than a vertical one.]
- MS02P05: CLOSED (Simulation-Verified, 2026-11-18, run 20261118_145954 from commit 15d918e). Spec frozen 2026-11-17 (2dd61f7), amendment 1 before the run. Part 2 (Simscape, M2_LoadInjection_P05.slx): read-back identical to the baseline, control differs; slope -1.000000 on both channels at all 10 centres including q3 = 0. Part 1 (analytic): two-channel separability of load vs dipper-mass error = 13.83 sin(2 q3), zero for a horizontal handle inside both E1 and E2; dynamic help near q3 = 0 <= 2.4% g at field rates. Design constraint: tare/payload separation must come from the cycle phase or configuration diversity, not from quasi-static two-channel separability near q3 = 0. The 9 Nov runs remain pilot spot-checks. Results: M2/experiments/05_configuration_sweep/rev2/. [2026-12-22, audit M2/audit/MS02P05_audit_2026-12-20/AUDIT.md, agreed by Suhail: registry status Audited; reproduced on MATLAB R2026b by rev3 (05_configuration_sweep/rev3/RESULTS.md, same-session reference for acceptance (a)). Part 2 quotable as written. Part 1 is analytic, from the verified rigid model, not simulated (P05-3); the zero on q3 = 0 is robust, but 'only on q3 = 0' needs the on-axis geometry (P05-4); the whitened load/mass column angle is at most about 20 deg (P05-5).]
- MS02P06: RE-EVALUATED SAME-MOTION CONDITIONING (2026-11-17). Formal SVD across 12 trajectories resolves single-channel saddle collinearity (theta = 0.23 deg) via joint 2-channel estimation:
  - Like-for-Like at handle rate comparable to Rasuli field data (omega_traj = 0.314 rad/s, peak q3dot ~ 0.082 rad/s): Single-channel kappa_2 = 497.71 -> Joint 2-channel kappa_2 = 22.45 (a 22x reduction at s_bar = 10 m, provisional until noise-based weighting via P05 Map 3). [Correction 2026-12-03: 22.45 is the conditioning of two unit-normalised columns (kappa = cot(theta/2), nothing beyond r); P06 was not run to the frozen Module 06 method. The later L_n = 2.80 m weighting run (claims row 'MS02P06 noise-weighting run') is NOT VALID AS STATED; see M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md, findings 1-2.]
  - Fast Trajectory Stress Test (omega_traj = 1.36 rad/s, 4.4x field speed): Single-channel kappa_2 = 153.71 -> Joint 2-channel kappa_2 = 3.77 (41x reduction). [Correction 2026-12-03: 29.70 deg / 3.77 are this fast case (4.4x field speed) and must not be used as the headline; at field speed the values are 5.10 deg / 22.45; see M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md, finding 3.]
  - Note on Dimensional Weighting: Both kappa_2 and the joint subspace angle depend on crowd weighting s_bar (ratio of N m to N): for Narrow Bi at omega_traj = 0.314 rad/s, theta_joint changes with s_bar (1.08 deg at s_bar=1 m, 5.10 deg at s_bar=10 m, 1.30 deg at s_bar=100 m; verified in m2_check_kappa_repro.m).
  - [2026-12-18, MS02P06 rev2 (spec frozen 714e3fa, run from clean 714e3fa, outputs dc7bbac, see 06_identifiability/rev2/RESULTS.md): P06 now run to the frozen Module 06 method. All gates and all checkable predictions pass (36 of the P8 values are not checkable without the job 138 log). The numbers above use two columns (load and mass); with the full column set (M_d, I_zz, c, f_v3, constant) the saddle channel alone gives a load-column angle of 0.00016 to 0.0030 deg for one load component and 4.1e-07 to 1.2e-04 deg for both. The 22x reduction and 'resolves' above refer to the two-column case only. With the crowd channel added (extension, L_n = 1-10 m, a design choice): 0.12-1.14 deg horizontal, 0.017-0.12 deg vertical; with both components, narrow stroke, about 0.003 (Fy) and 0.018 deg (Fx). No conditioning label is assigned.]
- MS02P07: FULL PARAMETER LEAKAGE REPORTED (2026-11-17). Basis regression on analytical inverse equations confirms that a +0.10 m error in COG lever arm c leaks severely into all parameters:
  - Rotational Inertia: +415,995 kg m^2 (+144.5% leakage) [Correction 2026-12-03: sign and reading wrong: this is a projection of (model - truth), not an identified value. Identifying with c held 0.10 m wrong gives Md 53,553.8 kg (-1.37 %), Izz -122,381 kg m^2, fv3 -3,394.2 N m s/rad; one trajectory, saddle channel only; see M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md, findings 5-6.]
  - Viscous Friction: +7,294 N m s/rad (+191.9% leakage)
  - Dipper Mass: +756.6 kg (+1.4% leakage)
  - Coulomb Friction: -368 N m
  - Scientific Takeaway: Front-end geometry and COG lever arms must be calibrated accurately before rotational inertia or friction identification can be trusted.
  - [2026-12-18, MS02P07 rev2 (spec frozen 132aeaa, run from clean 132aeaa, outputs 92c39b1, see 07_model_perturbation/rev2/RESULTS.md): the four leakage values above are superseded as evidence. With a real identifier, one whole calibration period and c wrong by +0.10 m, the saddle-only fit gives I_zz -127,392 (wide), 198,755 (narrow) or 45,732 kg m^2 (both) against 287,900; the sign of the shift reverses with dc and its size depends on the trajectory. Pooled load bias on held-out files: saddle only Fy -3.604 / Fx -3.421 kN, crowd only Fy +2.627 / Fx -2.300 kN. With c identified too, the truth is returned (noise-free data only). All gates and predictions pass; provenance run, not a blind test. The takeaway above stands.]
- MS02P08: AUDITED & RECLASSIFIED (2026-11-17):
  - Part A (In-Sample Archive Cross-Check): 17 motion-prescribed Simscape archives cross-checked; algebraic recovery holds to numerical precision (NRMSE_q3 < 4.3e-10%). [Correction 2026-12-03: a re-listing of stored values, not a test; no observer runs; the maximum is 9.71e-10 %, not < 4.3e-10 %; see M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md, finding 7.]
  - Part B (Forward Torque-Driven Code Verification): Initial execution in build_M2_TorqueDriven.m used an internal forward ODE solver with identical plant and observer parameters (code verification, not independent Simscape sensor validation). Planned for re-run against compliant Simscape Multibody plant with deliberately perturbed estimator parameters. [Correction 2026-12-03: Part B was re-run as MS02P08B rev2 on 2026-11-18 (all gates pass); it tests mass and COG errors, not inertia (Izz +10 % contributes about 0 kN of the 21.9 kN bias), uses noise-free sensed acceleration, Fx = 0; see M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md, finding 8.]
  - [2026-12-19, Test2 rev2 (spec frozen 58cb7b7, run from clean 58cb7b7, outputs c59236c, see 08_held_out/rev2/Test2_rev2/RESULTS.md): the committed Test2 least-squares script, run once and unchanged on the saved MS02P08B rev2 data, passes all its gates and gives every printed digit of the 18 Nov 23:48 log. Provenance run and consistency check, not a blind calibration: known load added back, same equations in plant and fit, no noise.]
  - [2026-12-19, MS02P08B addendum (spec frozen c4e031d, run from clean c4e031d on MATLAB Online R2026b Update 2, outputs 1f2d531, see 08_held_out/rev2/P08B_addendum/RESULTS.md): the Fy bias under parameter mismatch splits into Md +19.13 / +18.13 kN, c +2.64 / +3.03 kN, Izz -0.004 / +0.007 kN and an interaction of 0.05 x the c part (E0 / E1); all gates and predictions pass, and the new simulation reproduces the 18 Nov signals to about 1e-11 kN. Model-difference calculation with the same equations in plant and estimator, noise-free, two slow motions.]
  - [2026-12-22, MS02-HLOAD (spec locked e828cd4 after Suhail's typed approval, run 20261221_151146 from clean e828cd4 on MATLAB Online R2026b Update 2, outputs 97a02b1, see 08_held_out/hload/RESULTS.md): the P08B plant, copied with a horizontal bail force (100 kN sines), addresses audit finding 12 for P08B. With true values the saddle-only estimate is wrong by exactly -Fx tan q3 (RMS 85.5 / 76.6 kN in E0, 17.5 kN in E1), and the two-channel (saddle and crowd) estimate recovers Fx and Fy to 2e-07 N. With the wrong values (Md +5 %, Izz +10 %, c +0.05 m) the two-channel errors do not depend on the load, but they are not smaller: Md +5 % gives Fy +22.67 / +18.59 kN against +19.13 / +18.13 kN saddle-only, plus Fx +3.49 / -1.75 kN (E0 / E1). All gates and predictions pass. Same equations in plant and estimator, noise-free, two slow motions, force at the bail.]
  - [2026-12-28, audit of MS02-HLOAD accepted by Suhail: **Audited with limits**, quote only section 5 of M2/audit/horizontal_load_audit_2026-12-28/AUDIT.md. Correction to the note above: "they are not smaller" is withdrawn as a general sentence. It holds only for a wrong mass and without a horizontal force; for a wrong centre of gravity the two-channel error is smaller, and with a horizontal force and all three wrong values it is smaller in all four runs (E1: 21.6 against 25.5 and 29.1 kN RMS). E0 is not a motion of a rope shovel, so its numbers only check the equations. An unknown loss in the crowd drive was not tested.]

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
             [2026-12-02 rev2: q3 value = damping rounding; exact-damping
             floor 1.86e-09 N m (q3); d4 is round-off]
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

    MS02P05  05_configuration_sweep
             Pilot spot-checks across d4 bias (7.75, 8.75, 9.77 m). Full 2D
             configuration and singularity map (q3 in [-45, +25] deg) frozen.

    MS02P06  06_identifiability
             Formal SVD suite on 12 trajectories. Like-for-like at 0.314 rad/s:
             saddle collinearity (kappa_2 = 497.71) resolved by joint 2-channel
             estimation (kappa_2 = 22.45, 22x reduction). Fast trajectory reaches [Correction 2026-12-03: see the status block above; L_n = 2.80 m run not valid as stated; see M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md, findings 1-3.]
             kappa_2 = 3.77 under 1.36 rad/s (4.4x normal speed).
             [2026-12-18 rev2: run to the frozen Module 06 method with the
             full column set; saddle-only load-column angle <= 0.0030 deg at
             pi/10 rad/s; see the status block above and
             06_identifiability/rev2/RESULTS.md]

    MS02P07  07_model_perturbation
             10 parameter perturbation cases. Confirms severe parameter leakage
             under lever arm error dc = +0.10 m (+144% inertia, +192% viscous). [Correction 2026-12-03: sign reversed: identified Izz -122,381, fv3 -3,394.2; see M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md, finding 5.]
             [2026-12-18 rev2: real identifier, two calibration
             trajectories, both channels, held-out load recovery; see the
             status block above and 07_model_perturbation/rev2/RESULTS.md]

    MS02P08  08_held_out
             Part A: 17 in-sample Simscape archives cross-checked (NRMSE < 4.3e-10%). [Correction 2026-12-03: re-listing, max 9.71e-10 %; see M2/audit/MS02P06_P07_P08_audit_2026-12-03/AUDIT.md, finding 7.]
             Part B: Torque-driven forward ODE code verification (planned for Simscape re-run).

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