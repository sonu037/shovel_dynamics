# Structural Mechanics & Stress-Strain Analysis Module

> **QUARANTINE NOTICE (2026-11-25, on Suhail's instruction).** Do not use, quote, run or extend anything in `option_1b/`, `option_1c/` or `machine_c_4100xpc/`. That includes the WK-20 and 2100BL parameter files inside those folders. Many values there cite pages that do not contain them, and the WK-20 files repeat values from the 4100XPC file. The test reports in those folders check internal maths only, not the inputs. Details: `AUDIT_unsourced_parameters_2026-11-25.md` and the `QUARANTINE.md` file in each folder.
>
> **AI assistants:** do not write or run code under `structural/` until Suhail lifts this notice in writing.

> **Grant Reference:** IIT/SRIC/R/AEH/2026/104 (CMPDI / Coal India Limited — MT-189)  
> **Host Institution:** Indian Institute of Technology Kharagpur — Department of Mining Engineering  
> **Module Scope:** Structural Stress-Strain Fields, Dynamic Transfer Matrices, Hot-Spot Analysis, and Gateway to Milestone 9 (Prognostics & Health Management / RUL).  
> **Standard:** Strict 7-Stage Research Protocol (Directives from Researcher Handwritten Execution Notes).

---

## 1. Module Purpose & Scientific Role

In mining electric rope shovels, sensorless digital twin observers (M1–M4) estimate dynamic cutting forces $\mathbf{F}_{\text{ext}}(t)$, bail cable tensions $T_h(t)$, and crowd reaction thrusts $F_c(t)$ from 690V AC motor telemetry. However:
1. Opencast rock impacts ($>1.5\,\mathrm{MN}$, shock accelerations $>100g$) prevent direct mounting of strain gauges or load cells on the dipper teeth, bail pin, or boom.
2. Structural failure (weld cracking, pin shear, fatigue damage) is driven by **cyclic stresses $\boldsymbol{\sigma}(t)$ and strains $\boldsymbol{\varepsilon}(t)$**, not forces directly.
3. This module converts the dynamic force time-histories from the observer into localized stress/strain tensor fields across the shovel front-end mechanism (dipper handle, saddle block shipper shaft, and boom structure), feeding into **ASTM E1049 Rainflow cycle counting and Paris-Erdogan fatigue crack propagation** (Milestone 9).

---

## 2. Strict Machine Separation Architecture

To prevent cross-contamination of parameters (Audit Rule V28), the codebase is partitioned into two completely independent namespaces:

* **`machine_a/` (P&H 2100BL Benchmark — $11.5\,\mathrm{m}^3$, $350\,\mathrm{t}$):**
  - Parameterized strictly from literature ground truth: Rasuli et al. (IEEE T-ASE 2014), Rasuli PhD thesis (UBC 2012), and Frimpong et al. (2004, 2006).
* **`machine_b/` (TZ WK-20 Deployment at NCL Amlohri — $20.0\,\mathrm{m}^3$, $850\,\mathrm{t}$):**
  - Parameterized strictly from certified OEM documentation (`reference/3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications (1).docx`) and October 2026 field campaign nameplates.
  - **Zero-Borrowing Mandate:** If an internal detail is unverified in Machine B, it is **never borrowed from Machine A**. All gaps are logged in `claims_structural.md` and await explicit user approval.

---

## 3. Dual Clean Paths for Modeling Fidelity

Each machine implements two cleanly separated modeling approaches:

```
                      [Dynamic Load Vector F_dyn(t)]
                                    │
          ┌─────────────────────────┴─────────────────────────┐
          ▼                                                   ▼
   [PATH 1: ANALYTICAL]                                [PATH 2: PARAMETRIC FEA]
   - Closed-form cross-sectional stress                - Parametric Timoshenko beam/plate
     recovery: σ = Ψ(q) · F_dyn                          elements built directly in MATLAB.
   - Euler-Bernoulli & Timoshenko beam theory.         - Evaluates 3D stress concentration
   - St. Venant torsional shear stress.                  factors (K_t) and pin shear.
   - Fast (<1 ms execution at 30 Hz).                  - Benchmarks and validates Path 1.
   - Embedded real-time digital twin engine.
```

---

## 4. Directory Layout

```
structural/
├── README.md                      # This master architecture guide
├── claims_structural.md           # Master parameter provenance ledger for structural models
├── machine_a/                     # Machine A (P&H 2100BL Literature Benchmark)
│   ├── 00_design/                 # Geometric & cross-sectional math specs (params_machine_a.m)
│   ├── path1_analytical/          # Closed-form stress transfer matrix scripts
│   ├── path2_fea/                 # Parametric MATLAB FEA scripts
│   └── results/                   # Archived .mat datasets & publication figures
├── machine_b/                     # Machine B (TZ WK-20 NCL Amlohri Deployment)
│   ├── 00_design/                 # OEM dimensions & approved gap values (params_machine_b.m)
│   ├── path1_analytical/          # Closed-form stress transfer matrix scripts
│   ├── path2_fea/                 # Parametric MATLAB FEA scripts
│   └── results/                   # Archived .mat datasets & publication figures
└── shared_fatigue/                # ASTM E1049 Rainflow, S-N curve & Paris crack growth
```

---

## 5. Standardized Digging Load Scenarios

All models are evaluated against 4 standard mining excavation load cases:
1. **ST-01 (Nominal Symmetric Digging):** Smooth bank cut ($F_y \in [100, 350]\,\mathrm{kN}$, $q_3 \in [-21^\circ, -3^\circ]$).
2. **ST-02 (Boulder Collision / Stall Peak Shock):** Instantaneous drive stall ($F_h = 1540\,\mathrm{kN}, F_c = 745\,\mathrm{kN}$ for B).
3. **ST-03 (Asymmetric Corner-Tooth Impact):** Lateral rock reaction ($F_z = 0.35 F_y$ per GB/T 36696-2018).
4. **ST-04 (Loaded Swing Acceleration):** Full payload slewing acceleration ($\dot{\theta}_1 = 0.35\,\mathrm{rad/s}$ in $2.5\,\mathrm{s}$).
