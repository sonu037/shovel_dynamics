# Phase 4: Simulink/Simscape model version diffs (block parameters)

Own-path history only (no --follow). "+"/"-" = block parameter added/removed, "~" = value changed.

## `M1/model/FourDOFShovelSimulator.slx` (1 committed versions)

### 267acb2 2026-08-21 (first) - 784 block parameters - "Reorganise repository by milestone: M1 frozen under M1/, M2 structure created, shared reso"

## `M1/model/ShovelSimulator.slx` (1 committed versions)

### 267acb2 2026-08-21 (first) - 707 block parameters - "Reorganise repository by milestone: M1 frozen under M1/, M2 structure created, shared reso"

## `M1/model/ShovelSimulatorr2025b.slx` (1 committed versions)

### 267acb2 2026-08-21 (first) - 710 block parameters - "Reorganise repository by milestone: M1 frozen under M1/, M2 structure created, shared reso"

## `M1/model/ShovelSimulatorr2025b_M1C.slx` (5 committed versions)

### cdb6b2e 2026-11-10 (first) - 956 block parameters - "Milestone 4 complete suite execution, Master Synthesis, and Study Notebook Volumes I & II"

### cdb6b2e -> dc33508 2026-11-11 "M1C Simscape Model: add missing Prismatic Translational Friction block (fc4 = 480 N, brkwy": +43 -0 ~0
  - + block `system_root.xml/Reference/Translational Friction#76`

### dc33508 -> 2053bd1 2026-11-13 "feat(M1C/M5): wire prismatic Coulomb friction on canvas and resolve MS04P06 boulder impact": +0 -141 ~0
  - - block `system_root.xml/Math/Math
Function#68`
  - - block `system_root.xml/Reference/External Force
and Torque2#75`
  - - block `system_root.xml/Reference/Rotational Friction#63`
  - - block `system_root.xml/Reference/Rotational Multibody
Interface#62`
  - - block `system_root.xml/Reference/Rotational Multibody
Interface1#64`
  - - block `system_root.xml/Reference/Translational Friction#76`

### 2053bd1 -> c9af369 2026-11-13 "feat(M1C): complete and verify prismatic Coulomb friction simulation in 30s run": +6 -3 ~5
  - ~ `configSet0.xml : SolverName`: `VariableStepAuto` -> `ode15s`
  - ~ `configSet0.xml : StopTime`: `30` -> `30.0`
  - ~ `system_72.xml/Inport/v#72::1 : Position`: `[20, 136, 40, 154]` -> `[20, 101, 40, 119]`
  - ~ `system_72.xml/S-Function/ SFunction #72::154 : PortCounts`: `[2 2]` -> `[1 2]`
  - ~ `system_root.xml/SubSystem/MATLAB Function1#72 : Position`: `[645, 4, 715, 51]` -> `[645, 6, 715, 54]`
  - + block `system_root.xml/ToWorkspace/To Workspace_Fc4#77`
  - - block `system_72.xml/Inport/data#72::157`
  - - block `system_72.xml/Inport/v#72::1`

### c9af369 -> fc749e2 2026-11-16 "fix(forensic-audit): resolve DEF-01 through DEF-07 with 7/7 passing gates": +0 -0 ~4
  - ~ `system_root.xml/Reference/External Force
and Torque1#74 : inst.EnableForceX`: `on` -> `off`
  - ~ `system_root.xml/Reference/External Force
and Torque1#74 : inst.EnableForceZ`: `off` -> `on`
  - ~ `system_root.xml/Reference/Simulink-PS
Converter2#66 : inst.FilteringAndDerivatives`: `filter` -> `zero`
  - ~ `system_root.xml/Reference/Simulink-PS
Converter3#73 : inst.FilteringAndDerivatives`: `filter` -> `zero`

## `M1/scripts/ShovelSimulator_1_.slx` (1 committed versions)

### 267acb2 2026-08-21 (first) - 710 block parameters - "Reorganise repository by milestone: M1 frozen under M1/, M2 structure created, shared reso"

## `M2/model/M2_LoadInjection.slx` (9 committed versions)

### 43f08bf 2026-08-25 (first) - 767 block parameters - "Literature findings filed: M2 design implications, later-milestone parking, claims rows fr"

### 43f08bf -> ac4f460 2026-08-25 "M2: add recover_load.m; parameterise force source; disable Converter2 filtering; pin log s": +0 -0 ~11
  - ~ `system_root.xml/Reference/Simulink-PS
Converter2#66 : inst.FilteringAndDerivatives`: `filter` -> `zero`
  - ~ `system_root.xml/Sin/Sine Wave2#65 : Amplitude`: `100000` -> `F0_y`
  - ~ `system_root.xml/Sin/Sine Wave2#65 : Frequency`: `2*pi/9` -> `omega_F`
  - ~ `system_root.xml/ToWorkspace/To Workspace#43 : SampleTime`: `-1` -> `0.01`
  - ~ `system_root.xml/ToWorkspace/To Workspace1#44 : SampleTime`: `-1` -> `0.01`
  - ~ `system_root.xml/ToWorkspace/To Workspace2#45 : SampleTime`: `-1` -> `0.01`
  - ~ `system_root.xml/ToWorkspace/To Workspace3#46 : SampleTime`: `-1` -> `0.01`
  - ~ `system_root.xml/ToWorkspace/To Workspace4#47 : SampleTime`: `-1` -> `0.01`
  - ~ `system_root.xml/ToWorkspace/To Workspace5#48 : SampleTime`: `-1` -> `0.01`
  - ~ `system_root.xml/ToWorkspace/To Workspace6#58 : SampleTime`: `-1` -> `0.01`
  - ~ `system_root.xml/ToWorkspace/To Workspace7#61 : SampleTime`: `-1` -> `0.01`

### ac4f460 -> 04328fd 2026-08-25 "M2: log applied force as outF, pin output times; clean module 01 floor and module 02 recov": +6 -0 ~1
  - ~ `configSet0.xml : OutputTimes`: `[]` -> `0:0.01:30`
  - + block `system_root.xml/ToWorkspace/outF#67`

### 04328fd -> 33fb3bf 2026-08-25 "M2 module 06: station confounding collapses from R2=0.9973 to 0.99995 when crowd stroke na": +0 -0 ~0

### 33fb3bf -> 01c2a44 2026-08-25 "M2: report 1-R^2 directly from ssRes/ssTot; re-run all cases; collapse ratio 57.3301 with ": +0 -0 ~0

### 01c2a44 -> 4fe0621 2026-08-28 "M2 rev 24 + Bi-band identifiability run: correct s_dm to full derivative, split rho_statio": +0 -0 ~0

### 4fe0621 -> d0044ad 2026-09-02 "M2: record V24 full mass sensitivity and V25 identifiability test": +0 -0 ~1
  - ~ `system_root.xml/ToWorkspace/outF#67 : Position`: `[340, 45, 430, 75]` -> `[340, -580, 430, -550]`

### d0044ad -> e296fec 2026-09-05 "MS02P04 frequency sweep: 2x5 stroke-by-frequency matrix, omega_traj parameterised and dist": +0 -0 ~3
  - ~ `system_root.xml/Reference/Simulink-PS
Converter2#66 : Position`: `[110, -529, 180, -451]` -> `[135, -531, 180, -479]`
  - ~ `system_root.xml/Sin/Sine Wave#34 : Frequency`: `pi/10` -> `omega_traj`
  - ~ `system_root.xml/Sin/Sine Wave1#38 : Frequency`: `pi/10` -> `omega_traj`

### e296fec -> 2422da4 2026-09-07 "M2: parameterize crowd Sine Wave amplitude and bias": +0 -0 ~2
  - ~ `system_root.xml/Sin/Sine Wave1#38 : Amplitude`: `2` -> `A_d4`
  - ~ `system_root.xml/Sin/Sine Wave1#38 : Bias`: `8.75` -> `B_d4`

## `M2/model/M2_LoadInjection_P05.slx` (1 committed versions)

### 15d918e 2026-11-18 (first) - 773 block parameters - "feat(m2): MS02P05 amendment 1 - model copy builder, run script, spec amendment, logged bef"

## `M2/model/M2_TorqueDriven.slx` (1 committed versions)

### fc749e2 2026-11-16 (first) - 773 block parameters - "fix(forensic-audit): resolve DEF-01 through DEF-07 with 7/7 passing gates"

## `M2/model/M2_TorqueDriven_Validation.slx` (2 committed versions)

### 83f29c2 2026-11-18 (first) - 903 block parameters - "feat(m2): commit built M2_TorqueDriven_Validation.slx model and receipt"

### 83f29c2 -> fd17e2c 2026-11-18 "fix(m2): MS02P08B amendment 1 - RefineOutputTimes in builder, rebuilt model and receipt, l": +0 -0 ~0

## `M3/model/M3_DiscreteObserver_30Hz.slx` (2 committed versions)

### fc749e2 2026-11-16 (first) - 783 block parameters - "fix(forensic-audit): resolve DEF-01 through DEF-07 with 7/7 passing gates"

### fc749e2 -> 4038576 2026-11-17 "feat(m3): decouple Machine A and Machine B in 30 Hz discrete observer and update claims": +0 -0 ~0

## `M6/model/FourDOFShovelSimulator_M6.slx` (3 committed versions)

### da8c4e4 2026-11-17 (first) - 784 block parameters - "feat(m6): complete 3D 4-DOF dynamics, hoist compliance, and dual-layer observer suite"

### da8c4e4 -> e6c4cfe 2026-11-17 "fix(m6): lock SimMechanicsOpenEditorOnUpdate to off in FourDOFShovelSimulator_M6": +0 -0 ~0

### e6c4cfe -> 75746d3 2026-11-17 "feat(m6): integrate 4-DOF Simscape model, export publication figures, and finalize verific": +0 -0 ~6
  - ~ `system_root.xml/Reference/D-H_Twist_1#30 : Position`: `[-825, 155, -785, 195]` -> `[-825, 150, -785, 190]`
  - ~ `system_root.xml/Reference/Joint_3_Saddle_Pitch#32 : Position`: `[-505, 245, -465, 285]` -> `[-525, 175, -485, 215]`
  - ~ `system_root.xml/Reference/PS-Simulink
Converter1#40 : Position`: `[-475, 347, -460, 363]` -> `[-580, 77, -565, 93]`
  - ~ `system_root.xml/Reference/Simulink-PS
Converter2#36 : Position`: `[-395, 257, -380, 273]` -> `[-420, 257, -405, 273]`
  - ~ `system_root.xml/Scope/Scope1#41 : Position`: `[-445, 339, -415, 371]` -> `[-495, 69, -465, 101]`
  - ~ `system_root.xml/Sin/Sine Wave1#38 : Position`: `[-445, 250, -415, 280]` -> `[-490, 250, -460, 280]`

## Ignored `_safety_backups/*.slx` compared with committed models

### `M2_LoadInjection_HEAD_460d872.slx` (185145 bytes, sha256 57a32ffd08d3dcda)
- vs `M2/model/M2_LoadInjection.slx` @ 460d872: byte-identical=True; backup has +0 -0 ~0 block parameters relative to it

### `M2_LoadInjection_modified_20261109_backup.slx` (185822 bytes, sha256 9814d4c2aea50460)
- vs `M2/model/M2_LoadInjection.slx` @ main: byte-identical=False; backup has +0 -0 ~0 block parameters relative to it

### `ShovelSimulatorr2025b_M1C_before_adding_fc4.slx` (212391 bytes, sha256 226254a48611735c)
- vs `M1/model/ShovelSimulatorr2025b_M1C.slx` @ main: byte-identical=False; backup has +101 -6 ~9 block parameters relative to it
  - ~ `configSet0.xml : SolverName`: committed `ode15s` / backup `VariableStepAuto`
  - ~ `configSet0.xml : StopTime`: committed `30.0` / backup `30`
  - ~ `system_72.xml/Inport/v#72::1 : Position`: committed `[20, 101, 40, 119]` / backup `[20, 136, 40, 154]`
  - ~ `system_72.xml/S-Function/ SFunction #72::154 : PortCounts`: committed `[1 2]` / backup `[2 2]`
  - ~ `system_root.xml/Reference/External Force
and Torque1#74 : inst.EnableForceX`: committed `off` / backup `on`
  - ~ `system_root.xml/Reference/External Force
and Torque1#74 : inst.EnableForceZ`: committed `on` / backup `off`
  - ~ `system_root.xml/Reference/Simulink-PS
Converter2#66 : inst.FilteringAndDerivatives`: committed `zero` / backup `filter`
  - ~ `system_root.xml/Reference/Simulink-PS
Converter3#73 : inst.FilteringAndDerivatives`: committed `zero` / backup `filter`
  - ~ `system_root.xml/SubSystem/MATLAB Function1#72 : Position`: committed `[645, 6, 715, 54]` / backup `[645, 4, 715, 51]`
  - only in backup: block `system_72.xml/Inport/data#72::157`
  - only in backup: block `system_72.xml/Inport/v#72::1`
  - only in backup: block `system_root.xml/Math/Math
Function#68`
  - only in backup: block `system_root.xml/Reference/External Force
and Torque2#75`
  - only in backup: block `system_root.xml/Reference/Rotational Friction#63`
  - only in backup: block `system_root.xml/Reference/Rotational Multibody
Interface#62`
  - only in backup: block `system_root.xml/Reference/Rotational Multibody
Interface1#64`
  - only in committed: block `system_root.xml/ToWorkspace/To Workspace_Fc4#77`

### `ShovelSimulatorr2025b_M1C_before_wiring_fc4.slx` (214946 bytes, sha256 f9dce38c3ba05fac)
- vs `M1/model/ShovelSimulatorr2025b_M1C.slx` @ main: byte-identical=False; backup has +144 -6 ~9 block parameters relative to it
  - ~ `configSet0.xml : SolverName`: committed `ode15s` / backup `VariableStepAuto`
  - ~ `configSet0.xml : StopTime`: committed `30.0` / backup `30`
  - ~ `system_72.xml/Inport/v#72::1 : Position`: committed `[20, 101, 40, 119]` / backup `[20, 136, 40, 154]`
  - ~ `system_72.xml/S-Function/ SFunction #72::154 : PortCounts`: committed `[1 2]` / backup `[2 2]`
  - ~ `system_root.xml/Reference/External Force
and Torque1#74 : inst.EnableForceX`: committed `off` / backup `on`
  - ~ `system_root.xml/Reference/External Force
and Torque1#74 : inst.EnableForceZ`: committed `on` / backup `off`
  - ~ `system_root.xml/Reference/Simulink-PS
Converter2#66 : inst.FilteringAndDerivatives`: committed `zero` / backup `filter`
  - ~ `system_root.xml/Reference/Simulink-PS
Converter3#73 : inst.FilteringAndDerivatives`: committed `zero` / backup `filter`
  - ~ `system_root.xml/SubSystem/MATLAB Function1#72 : Position`: committed `[645, 6, 715, 54]` / backup `[645, 4, 715, 51]`
  - only in backup: block `system_72.xml/Inport/data#72::157`
  - only in backup: block `system_72.xml/Inport/v#72::1`
  - only in backup: block `system_root.xml/Math/Math
Function#68`
  - only in backup: block `system_root.xml/Reference/External Force
and Torque2#75`
  - only in backup: block `system_root.xml/Reference/Rotational Friction#63`
  - only in backup: block `system_root.xml/Reference/Rotational Multibody
Interface#62`
  - only in backup: block `system_root.xml/Reference/Rotational Multibody
Interface1#64`
  - only in backup: block `system_root.xml/Reference/Translational Friction#76`
  - only in committed: block `system_root.xml/ToWorkspace/To Workspace_Fc4#77`
