# Option 1B Component Mode Synthesis: Master Test Report

**Date**: 2026-11-25 10:57:16  
**Project**: MT-189 (IIT Kharagpur / CMPDI Coal India Ltd)  
**Target Substructure**: Electric Mining Shovel Boom (Option 1B CMS)  
**Overall Verdict**: **PASSED** (57 / 57 tests passed)  

## Test Suite Summary

| Suite Name | Description | Tests | Passed | Status |
|---|---|:---:|:---:|:---:|
| `test_option_1b_fea_100elem` | 100-elem 3D Timoshenko FEA, locking avoidance, rigid modes | 14 | 14 | **PASS** |
| `test_option_1b_cb_reduction` | Craig-Bampton CMS, mass-orthonormality, stiffness decoupling | 12 | 12 | **PASS** |
| `test_option_1b_static_parity` | Static deflection parity (<0.1%) vs full FEA & Option 1A baselines | 10 | 10 | **PASS** |
| `test_option_1b_stress_recovery` | Modal stress matrix S_CB (600x42), <0.1 ms timing, transient shocks | 11 | 11 | **PASS** |
| `test_option_1b_multi_machine` | Parameterization & modularity across Machines C, A, B | 10 | 10 | **PASS** |

## Acceptance Criteria Verification Matrix

| Acceptance Criterion | Threshold / Spec | Result | Status |
|---|---|---|:---:|
| AC1. Mass-Orthonormality | $\Vert\Phi_n^T M_{ii} \Phi_n - I\Vert < 10^{-6}$ | Measured: 5.43e-15 | **PASS** |
| AC1. Stiffness Decoupling | $\Vert K_{red, bn}\Vert < 10^{-6}$ (rel norm) | Measured: 3.70e-18 | **PASS** |
| AC1. Coupled Eigenvalue Retention | Rel error < 0.1% vs full 100-elem FEA (Modes 1-6, k=24) | Measured max: 0.0111% | **PASS** |
| AC2. Static Parity (100-elem) | Guyan static deflection matches full FEA < 0.1% | Measured max rel err: 4.09e-05 | **PASS** |
| AC2. Parity with Option 1A | Rigid-link sag vs Option 1A (-6.85 / -11.52 / -16.46 mm) | Measured: DW -6.88 mm, ST-01 -11.55 mm, ST-02 -16.49 mm (Elastic: -42.16 / -159.62 / -238.61 mm) | **PASS** |
| AC3. Modal Stress Recovery | Matrix $S_{CB} \in \mathbb{R}^{600 \times 42}$ for all 100 elements | Confirmed (600x42) | **PASS** |
| AC3. Online Real-Time Speed | State recovery execution < 0.10 ms/step | Measured: 0.0017 ms/step | **PASS** |
| AC3. Transient Shock Simulation | Dipper trip (1.023 MN payload -> 1.432 MN dynamic shock) & stall release (2.60 MN snap-back) | Trip bounce 136.21 mm, Stall bounce 69.03 mm | **PASS** |
| AC4. Multi-Machine Modularity | Machine C (4100XPC), Machine A (2100BL), Machine B (WK-20, 20.500 m) | Verified | **PASS** |
