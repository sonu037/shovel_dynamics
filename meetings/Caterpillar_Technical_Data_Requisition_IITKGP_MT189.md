# INDIAN INSTITUTE OF TECHNOLOGY KHARAGPUR
## DEPARTMENT OF MINING ENGINEERING
**Kharagpur, West Bengal 721302, India**  
**Phone:** +91-3222-283400 | **Web:** [www.iitkgp.ac.in](https://www.iitkgp.ac.in)

---

### OFFICIAL TECHNICAL COMMUNICATION & OEM REQUISITION
* **Project Reference:** IIT/SRIC/R/AEH/2026/104 | CMPDI / Coal India Limited (Project MT-189)
* **Project Title:** *AI-Enabled Platform for Diagnosis, Prognosis and Health Management of Mining Electrical Systems: Case Study on Dragline / Electric Rope Shovel*
* **Date:** 23 November 2026

---

**TO:**  
**The Director / Head of Surface Mining & Technology**  
Caterpillar Global Mining / Caterpillar India Private Limited  
Surface Extraction Division — Electric Rope Shovels & Draglines  

**FROM:**  
**Prof. Sunita Mishra (Principal Investigator)**  
Department of Mining Engineering, Indian Institute of Technology Kharagpur  
**Email:** smishra@mining.iitkgp.ac.in  

---

### SUBJECT: Formal Technical Data Requisition and Collaboration Request for Physics-Based Digital Twin Modeling, Dynamic Load Observers, and Structural Health Management (CMPDI Project MT-189 / Coal India Limited)

Dear Sir / Madam,

Greetings from the Indian Institute of Technology Kharagpur.

The Department of Mining Engineering at IIT Kharagpur is currently executing an apex research and development project funded by the Central Mine Planning and Design Institute (CMPDI) under Coal India Limited (CIL), Ministry of Coal, Government of India (Project No. `IIT/SRIC/R/AEH/2026/104 / MT-189`). The primary mandate of this national project is the design, deployment, and field validation of an advanced, AI-enabled Cyber-Physical Digital Twin Platform for real-time dynamic load estimation, structural stress monitoring, and Remaining Useful Life (RUL) prognosis of heavy electric loading equipment (electric rope shovels and walking draglines) operating in opencast coal mines across India.

Caterpillar, through its pioneering engineering heritage in heavy surface mining machinery (including the Caterpillar 7495 / 7295 series electric rope shovels, Cat 8750 walking draglines, and Cat off-highway fleets), represents the industry benchmark for high-capacity excavation reliability. In order to calibrate and validate our physics-based multibody dynamic models and structural stress-strain transfer engines against authentic Original Equipment Manufacturer (OEM) design baselines, we formally request technical data, kinematic assembly specifications, and telemetry channel information for heavy mining loading equipment, as outlined in the technical schedules below.

---

### 1. Research Context and Technical Methodology

In surface coal mining operations, dipper teeth endure explosive cyclic impacts exceeding $1.5\text{--}2.5\,\mathrm{MN}$ amidst abrasive rock slurries. Physical strain gauges or load cells installed on the cutting lip, bail pin, or boom foot fail within days due to severe mechanical shock ($>100g$) and environmental harshness. To overcome this critical bottleneck, our team at IIT Kharagpur has developed an innovative, sensorless digital twin architecture:

1. **High-Frequency Dynamic Observers:** Discrete Generalized Momentum Observers (GMO) with Kalman filtering (KF-GMO) operating at 30–100 Hz that reconstruct instantaneous rock-tool interaction forces directly from protected on-board motor resolvers and inverter drive currents.
2. **Real-Time Stress Transfer Engine:** Closed-form structural influence matrices mapping dynamic cutting forces, cable tension, and crowd reactions into localized stress-strain tensor fields at critical fatigue hot-spots.
3. **Prognostics & Life Prediction:** Cycle-by-cycle rainflow stress spectra feeding into Palmgren-Miner cumulative damage and Paris-Erdogan crack propagation models to predict Remaining Useful Life (RUL) and schedule condition-based maintenance before catastrophic boom or handle cracking occurs.

---

### 2. Specific Technical Data Requisition Schedules

We request Caterpillar’s technical engineering assistance in providing verified data or representative ranges across the following technical domains. For any parameter, engineering assembly drawings, general-arrangement (GA) prints, or component parts manuals from which values can be extracted are completely acceptable substitutes.

#### SCHEDULE A: General Kinematic Dimensions and Attachment Spans

| Parameter Description | Target Machine Reference | Priority | Why the Digital Twin Requires It |
|---|---|:---:|---|
| **Boom Length & Incline Angle** | Cat 7495 / 7295 / Bucyrus 495 | **Essential [E]** | Establishes the fundamental moment arm for vertical hoisting and cutting torque equilibrium. |
| **Boom Heel Pin Coordinates** | Frame $\{0\}$ (Turntable Deck) | **Essential [E]** | Locates the boom foot trunnion relative to the revolving deck center. |
| **Shipper Shaft Pivot Location** | Distance along boom axis | **Essential [E]** | Defines the saddle-block revolute pitch axis and crowd reaction transmission point. |
| **Boom Point Sheave Pitch Diameter** | Head sheave pitch circle | **Essential [E]** | Governs hoist cable bend radius, wrapping angle, and tangential cable force vector projection. |
| **Dipper Handle Total Length** | Tip to rear bumper | **Essential [E]** | Defines handle overall girder span, crowd travel envelope, and rear clearance swing. |
| **Crowd Travel Stroke Limits** | Minimum & Maximum extension | **Essential [E]** | Establishes the operating boundary limits for the prismatic coordinate $d_4$. |

---

#### SCHEDULE B: Mechanical Mass, Center of Gravity (COG), and Inertial Parameters

| Parameter Description | Required Breakdown | Priority | Why the Digital Twin Requires It |
|---|---|:---:|---|
| **Dipper & Handle Empty Mass** | Bare Handle vs. Dipper Bucket | **Essential [E]** | The combined mass $M_d$ is the dominant coefficient in both pitch and crowd dynamic equations. |
| **Center of Gravity (COG) Offset** | Distance from bail pin or pivot | **Essential [E]** | Defines gravity lever arm; identified as the single most sensitive parameter in load separation. |
| **Mass Moment of Inertia ($I_{zz}$)** | About center of mass (COM) | **Critical [C]** | Governs dynamic inertial resistance during high-frequency digging trajectory reversals. |
| **Counterweight Ballast Mass** | Rear machinery deck ballast | **Important [I]** | Ensures full machine pitch/roll static stability equilibrium during maximum bail pull. |
| **Dipper Bucket Struck Capacity** | SAE $\mathrm{m}^3$ or $\mathrm{yd}^3$ rating | **Essential [E]** | Establishes nominal volumetric loading baseline for soil-tool cutting resistance models. |

---

#### SCHEDULE C: Structural Cross-Sections, Dimensions, and Critical Pins

| Structural Component | Required Geometric Dimensions | Priority | Why the Stress Model Requires It |
|---|---|:---:|---|
| **Dipper Handle Box Girder** | Outer Height ($H$), Width ($B$), Flange ($t_f$), Web ($t_w$) | **Critical [C]** | Directly determines cross-sectional area $A$ and section modulus $Z$ to calculate bending stresses. |
| **Boom Twin Box Girders** | Cross-section dimensions at midspan & foot | **Critical [C]** | Determines boom axial compression and transverse bending stresses under hoist cable reaction. |
| **Shipper Shaft Driveshaft** | Shaft diameter at journals & pinion seats | **Critical [C]** | Shipper shaft experiences reversing rotating-bending fatigue combined with crowd drive torque. |
| **Saddle Block Bushings** | Inside/Outside diameter & length | **Important [I]** | Calculates bearing contact pressure and wear degradation on saddle bronze bushings. |
| **Boom Foot Heel Pins** | Trunnion pin diameter & span | **Critical [C]** | Calculates direct shear and bearing stresses at the critical boom-to-revolving-frame connection. |

---

#### SCHEDULE D: Material Specifications, Welding Standards, and Fatigue Classes

| Item Description | Specification Details Requested | Priority | Why the RUL Model Requires It |
|---|---|:---:|---|
| **Structural Base Metal Grades** | Boom & Handle steel specifications | **Critical [C]** | Sets yield strength ($\sigma_y$), ultimate tensile strength ($\sigma_u$), and fracture toughness ($K_{IC}$). |
| **Welded Joint Detail Classes** | IIW / AWS / EN 1993-1-9 FAT categories | **Critical [C]** | Weld detail class (e.g. FAT 71, FAT 80) dictates fatigue $S$-$N$ endurance curves under cyclic loading. |
| **Standard Weld Repair Procedures** | Electrode types & preheat specs | **Important [I]** | Identifies base metal weldability and localized residual stress states around repaired joints. |
| **Non-Destructive Testing (NDT)** | Ultrasonic crack rejection thresholds | **Important [I]** | Provides realistic initial flaw depth $a_0$ for Paris-Erdogan crack propagation life models. |

---

#### SCHEDULE E: Drivetrain Transmissions, Wire Ropes, and Actuation Ceilings

| Subsystem Parameter | Specification Details Requested | Priority | Why the Observer Requires It |
|---|---|:---:|---|
| **Hoist Winch Transmission** | Gearbox ratio $G_h$ & drum pitch diameter | **Essential [E]** | Translates hoist motor torque and speed into wire rope bail pull force and linear spooling speed. |
| **Crowd Drive Transmission** | Gearbox ratio $G_c$ & pinion pitch diameter | **Essential [E]** | Translates crowd motor torque into rack thrust force $F_c$ and crowd linear extension rate $\dot{d}_4$. |
| **Hoist Wire Rope Construction** | Rope diameter, metallic area, $EA$ rigidity | **Critical [C]** | Governs longitudinal cable spring stiffness $K_{\text{rope}}$, axial stretch, and bounce oscillation frequency. |
| **Maximum Certified Pull Limits** | Dynamic stall bail pull & crowd push | **Essential [E]** | Defines the electrical drive torque clamp ceilings during impenetrable rock collisions. |

---

#### SCHEDULE F: Electrical Drive Ratings, VFD Control, and Telemetry Channels

| Drive / Telemetry Item | Technical Details Requested | Priority | Why the Model Requires It |
|---|---|:---:|---|
| **Motor Nameplate Ratings** | Continuous kW, peak kW, voltage, current, poles | **Essential [E]** | Calibrates the electromagnetic torque equations $\tau_e = K_t I_q$ for Hoist, Crowd, and Swing. |
| **Motor Rotor Inertia ($J_m$)** | Rotor inertia of Hoist & Crowd motors | **Critical [C]** | Reflected rotor inertia ($G_h^2 J_m$) accounts for $>90\%$ of total effective drive inertia during acceleration. |
| **VFD Architecture & DC Link** | Drive series, DC bus voltage, current limits | **Important [I]** | Models inverter switching behavior, dynamic braking, and electrical regeneration limits. |
| **On-Board Telemetry Logging** | Cat MineStar / VIMS channels & sample rates | **Essential [E]** | Identifies available operational logging channels (motor current, torque, speed, bail pull) at 30–100 Hz. |

---

### 3. Confidentiality, Data Governance, and Academic Non-Disclosure

The Indian Institute of Technology Kharagpur operates under strict institutional research governance and data security frameworks administered by the Sponsored Research and Industrial Consultancy (SRIC) cell:

* **Strict Non-Disclosure Agreement (NDA):** IIT Kharagpur is fully prepared to execute a standard bilateral Non-Disclosure Agreement (NDA) with Caterpillar Inc. / Caterpillar India to legally protect all proprietary engineering designs, manufacturing drawings, and telemetry datasets.
* **Dedicated Secure Research Environment:** All shared CAD drawings, specifications, and machine logs will reside in access-controlled, encrypted departmental servers accessible exclusively to authorized project personnel.
* **Protection of Commercial IP:** Academic publications resulting from this project (IEEE transactions / mining journals) will strictly publish generalized, normalized mathematical methodologies and physics-informed algorithms; no proprietary manufacturing tolerances, raw CAD prints, or confidential Caterpillar component drawings will ever be published or released into the public domain.

---

### 4. Strategic Mutual Value & Industry Impact

This research collaboration offers substantial strategic value to Caterpillar’s mining technology operations:

1. **Field-Ready Sensorless Health Algorithms:** Caterpillar’s MineStar and on-board health systems can directly integrate our generalized momentum observer algorithms to detect mechanical teeth-loss, rack-and-pinion wear, and structural fatigue without requiring delicate physical load sensors.
2. **Optimized Machine Availability for Indian Mines:** By establishing physics-validated Remaining Useful Life (RUL) models tailored to harsh Indian open-pit formations (e.g. Coal India subsidiaries), the risk of unexpected catastrophic shovel boom or motor breakdowns is dramatically mitigated.
3. **Academic-Industry Technological Leadership:** Fosters joint scientific and technological leadership between the world’s leading mining equipment manufacturer and India’s premier technical institution.

We look forward to establishing a productive and mutually beneficial technical collaboration with Caterpillar. We welcome an initial virtual technical review meeting at your convenience to discuss the data parameters and formalize the collaboration.

Thanking you.

Yours sincerely,

<br><br>
________________________________________  
**Prof. Sunita Mishra**  
Principal Investigator (Project `IIT/SRIC/R/AEH/2026/104 / MT-189`)  
Department of Mining Engineering  
Indian Institute of Technology Kharagpur  
Kharagpur, West Bengal 721302, India  
**Email:** smishra@mining.iitkgp.ac.in | **Phone:** +91-3222-283400  
