# Executive Briefing: Electric Rope Shovel Stress-Strain Analysis

**To:** Prof. / Dr. (Research Supervisor)  
**From:** Research Scholar  
**Project:** CMPDI / Coal India Limited (MT-189) | Department of Mining Engineering, IIT Kharagpur  
**Subject:** Status of Stress-Strain Structural Analysis & Engineering Data Requisition  

---

### 1. Current Status & The Core Bottleneck

* **What is Completed:**  
  The sensorless dynamic observer (Milestones M1–M4) is ready. It reconstructs dynamic digging forces ($\mathbf{F}_{\text{ext}}$), hoist cable tension ($T_h$), and crowd thrust ($F_c$) directly from 30 Hz motor telemetry.
* **Why Stress-Strain is Pending:**  
  Forces alone do not calculate fatigue or structural health (Milestone 9). Stress requires internal cross-sections ($\sigma = \frac{N}{A} \pm \frac{M}{Z}$).
* **The Site Reality at NCL Amlohri:**  
  NCL operations provided overall envelope dimensions (boom length $15.5\,\mathrm{m}$ at $45^\circ$, weight $779\,\mathrm{t}$, motor ratings), but **mine sites do not possess internal manufacturing blueprints, plate cutting schedules, or 3D CAD models**.
* **Why We Cannot Guess:**  
  Varying plate thicknesses across the same total mass changes the section modulus $Z$ by over $\pm 25\%$, which directly distorts stress results and risks rejection during doctoral review.

---

### 2. What Do We Specifically Need 3D CAD For?

| Analysis Level | Is 3D CAD Required? | What is Needed Instead? |
|---|:---:|---|
| **1. Global Dynamic Stresses (Digital Twin)**<br>*Handle bending & overall boom compression* | **NO** | Only numerical cross-section dimensions ($H, B, t_{\text{flange}}, t_{\text{web}}$). Solved in $<1\,\mathrm{ms}$ using transfer matrices. |
| **2. Joint Failure Hot-Spots (Critical FEA)**<br>*Boom foot trunnion, saddle block housing, tooth adapter welds* | **YES** | **3D CAD solid/shell geometry** is mandatory because beam theory fails at structural joints where multi-axial stress concentrations ($K_t$) cause crack initiation. |

---

### 3. Missing Data Checklist (To Request from Caterpillar)

#### A. Dipper Handle Working Gear
* [ ] Outer height ($H$) and width ($B$) of the welded box girder.
* [ ] Flange plate thickness ($t_f$) and web plate thickness ($t_w$).
* [ ] Spacing and thickness of internal stiffener diaphragms.
* [ ] Rack gear tooth module ($m$), pitch, and face width.

#### B. Boom Structure & Shipper Shaft
* [ ] Outer dimensions and plate thicknesses of the twin boom box girders.
* [ ] Boom foot trunnion casting geometry and heel pin diameter.
* [ ] Shipper shaft outer diameter ($d_{\text{shaft}}$) at bearing journals and crowd pinion seats.
* [ ] Saddle block guide bushing inner/outer diameters.

#### C. Material & Welding Specifications
* [ ] Base structural steel grade for boom and handle (e.g., Q355, Weldox 700, ASTM A572).
* [ ] Minimum yield strength ($\sigma_y$) and tensile strength ($\sigma_u$).
* [ ] Standard weld detail fatigue class (IIW / AWS FAT 71 or FAT 80).

---

### 4. Ready-to-Send Email / Message to Caterpillar

> **Subject:** Request for Front-End Structural Dimensions / CAD Data for Mining Rope Shovel Research (IIT Kharagpur)
>
> Dear Caterpillar Engineering Team,
>
> Under research grant MT-189 funded by CMPDI / Coal India Limited, our research team at IIT Kharagpur is developing an AI-enabled digital twin for dynamic load monitoring and fatigue life prediction of electric rope shovels.
>
> While operational kinematics and telemetry have been established, we require structural manufacturing dimensions to anchor our stress-strain and structural integrity models in certified industry standards.
>
> We request academic research assistance with either:
> 1. **Option 1 (Preferred - 3D CAD):** Neutral 3D CAD models (`.STEP` or `.IGES`) of the front-end working gear (Boom structure, Dipper Handle, and Shipper Shaft assembly) for a production mining rope shovel (e.g., Cat 7495, Cat 7295, or Bucyrus 495 series). *(Proprietary drive internals and cabin details are not required).*
> 2. **Option 2 (2D Blueprints):** General Arrangement (GA) drawings or fabrication shop prints specifying outer box dimensions, flange/web plate thicknesses, pin diameters, and structural steel grades.
>
> All data will be used strictly for non-commercial academic research and PhD dissertation work at IIT Kharagpur under standard academic confidentiality protocols.
>
> Thank you for your support.
