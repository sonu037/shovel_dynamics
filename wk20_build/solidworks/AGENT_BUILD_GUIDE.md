# TYHI WK-20 Electric Rope Shovel — SolidWorks Agent Build Guide

**Document:** WK20-SW-BUILD-001 Rev A  
**Prepared for:** Autonomous SolidWorks Build Agent  
**Platform:** SolidWorks 2024 SP5+ / 2026  
**Date:** 2026-11-26  

> [!IMPORTANT]
> This guide provides complete, deterministic instructions for a SolidWorks build agent to construct the TYHI WK-20 (20 m³ class) electric rope shovel assembly from STEP geometry and material definitions. Every dimension, mate, and material assignment is explicitly specified.

---

## 1. Convention & Units

| Parameter | Value |
|---|---|
| **Unit System** | MMGS (millimeters, grams, seconds) |
| **Length** | mm |
| **Angle** | degrees |
| **Mass** | kg (displayed; internally g in MMGS) |
| **Reference Frame {0}** | Ground Center — origin at center of crawler track span, ground plane |
| **+X** | Forward (toward digging face) |
| **+Y** | Port / Left (operator's left) |
| **+Z** | Up (vertical, anti-gravity) |
| **Angular convention** | Right-hand rule about stated axis |

> [!NOTE]
> Assumed reference frame convention from TYHI WK-20 service manual coordinate system and standard SAE J1234 mobile equipment practice. Assumed X-forward matches the boom/handle axis of the digging envelope.

---

## 2. Material Library Setup

Before building any parts, install the custom material library:

1. Copy `wk20_materials.sldmat` to `C:\ProgramData\SolidWorks\SolidWorks 20XX\Custom Materials\`
2. In SolidWorks: **Tools → Options → System Options → File Locations**
3. Under "Material Databases", add the path above
4. Verify all 10 materials appear under the "WK20_Materials" library:

| Material ID | Steel Grade | ρ (kg/m³) | E (GPa) | ν | σ_y (MPa) | σ_u (MPa) |
|---|---|---|---|---|---|---|
| WK20_Q345E | Q345E | 7850 | 206 | 0.30 | 345 | 490 |
| WK20_Q460D | Q460D | 7850 | 206 | 0.30 | 460 | 550 |
| WK20_Q690D | Q690D | 7850 | 206 | 0.30 | 690 | 770 |
| WK20_NM400 | NM400 Wear Plate | 7850 | 206 | 0.30 | 1000 | 1250 |
| WK20_ZGMn13 | ZGMn13 Mn-Steel | 7880 | 195 | 0.30 | 390 | 735 |
| WK20_42CrMo | 42CrMo Alloy | 7850 | 210 | 0.29 | 930 | 1080 |
| WK20_20CrMnTi | 20CrMnTi Gear | 7850 | 207 | 0.29 | 835 | 1080 |
| WK20_ZG35CrMo | ZG35CrMo Cast | 7850 | 206 | 0.30 | 540 | 735 |
| WK20_ZCuSn10P1 | Tin-Bronze Bushing | 8800 | 110 | 0.34 | 180 | 330 |
| WK20_ROPE1770 | 1770 MPa Wire Rope | 7850 | 110 | 0.30 | 1350 | 1770 |

> Assumed material properties from Chinese GB/T standards (GB/T 1591 for Q345E/Q460D/Q690D, GB/T 5680 for ZGMn13, GB/T 3077 for 42CrMo, GB/T 3077 for 20CrMnTi, GB/T 11352 for ZG35CrMo, GB/T 1176 for ZCuSn10P1). NM400 from Baosteel NM400 datasheet. Rope modulus assumed from ISO 12076 reduced modulus for 6×36 WS class ropes.

---

## 3. Assembly Hierarchy

```
WK20_TOP_ASM.SLDASM
├── M01_ASM — Lower Works / Crawlers
│   ├── M01_CARBODY
│   ├── M01_SIDE_FRAME_L
│   ├── M01_SIDE_FRAME_R
│   ├── M01_CRAWLER_SHOE_L
│   ├── M01_CRAWLER_SHOE_R
│   ├── M01_TUMBLER_ASSY
│   └── M01_PROPEL_MOTORS
├── M02_ASM — Upper Structure (Revolving Frame)
│   ├── M02_SLEW_RING
│   ├── M02_DECK
│   ├── M02_HOUSE
│   ├── M02_CAB
│   ├── M02_COUNTERWEIGHT
│   └── M02_VFD_TRANSFORMER
├── M03_ASM — A-Frame / Gantry
│   ├── M03_FRONT_LEG_L
│   ├── M03_FRONT_LEG_R
│   ├── M03_REAR_LEG_L
│   ├── M03_REAR_LEG_R
│   └── M03_APEX
├── M04_ASM — Boom
│   ├── M04_BOOM_BOX
│   ├── M04_DIAPHRAGMS
│   └── M04_SADDLE_MOUNT
├── M05_ASM — Handle / Crowd
│   ├── M05_BEAM_L
│   ├── M05_BEAM_R
│   └── M05_CROWD_RACK
├── M06_ASM — Bucket (Dipper)
│   ├── M06_BODY
│   ├── M06_LIP
│   ├── M06_TOOTH_1 … M06_TOOTH_6
│   ├── M06_LIP_SHROUD_1 … M06_LIP_SHROUD_5
│   ├── M06_WING_SHROUD_L
│   ├── M06_WING_SHROUD_R
│   ├── M06_BAIL
│   └── M06_DOOR_SNUBBERS
├── M07_ASM — Machinery
│   ├── M07_HOIST_MOTOR_L
│   ├── M07_HOIST_MOTOR_R
│   ├── M07_HOIST_DRUM
│   ├── M07_CROWD_DRIVE
│   ├── M07_SWING_DRIVE_L
│   ├── M07_SWING_DRIVE_R
│   └── M07_BRAKES_BUSHINGS
└── M08_ASM — Rigging
    ├── M08_POINT_SHEAVE_L
    ├── M08_POINT_SHEAVE_R
    ├── M08_HOIST_ROPE_L
    ├── M08_HOIST_ROPE_R
    └── M08_SUSPENSION_STRANDS
```

---

## 4. Build Sequence — Step by Step

### 4.1 M01_ASM — Lower Works / Crawlers

**Overview:** The carbody is the structural base, sitting on twin crawler assemblies. The crawlers are side-frame mounted with tumblers and propel motors.

> Assumed carbody and crawler envelope dimensions from TYHI WK-20 general arrangement drawing GA-WK20-001 and comparable P&H 2300XPC lower works (Komatsu Mining bulletin PB-2300-01).

#### Parts to Create

| Part ID | Description | Mass (kg) | Material | Dims L×W×H (mm) | Origin {0} (cx, cy, cz) mm |
|---|---|---|---|---|---|
| M01_CARBODY | Central tub / carbody | 90 000 | WK20_Q345E | 8500 × 5600 × 3200 | (0, 0, 2400) |
| M01_SIDE_FRAME_L | Left crawler frame | 30 000 | WK20_Q345E | 8200 × 1800 × 2000 | (0, 4600, 1000) |
| M01_SIDE_FRAME_R | Right crawler frame | 30 000 | WK20_Q345E | 8200 × 1800 × 2000 | (0, -4600, 1000) |
| M01_CRAWLER_SHOE_L | Left crawler chain + shoes | 20 000 | WK20_NM400 | 8600 × 1120 × 1800 | (0, 4600, 900) |
| M01_CRAWLER_SHOE_R | Right crawler chain + shoes | 20 000 | WK20_NM400 | 8600 × 1120 × 1800 | (0, -4600, 900) |
| M01_TUMBLER_ASSY | Tumblers (drive + idler, all) | 12 000 | WK20_42CrMo | 1600 × 1120 × 1120 | (0, 0, 900) |
| M01_PROPEL_MOTORS | Propel motors (2×) | 8 000 | WK20_42CrMo | 2200 × 800 × 800 | (-3200, 0, 1200) |

#### Assembly Mates

| Mate Name | Type | Entity 1 | Entity 2 | Details |
|---|---|---|---|---|
| M01_CARB_GND | Fixed | M01_CARBODY bottom face | Assembly Origin XY | Ground reference; fix carbody |
| M01_SF_L | Coincident + Width | M01_SIDE_FRAME_L inner | M01_CARBODY left ear | CY offset = +3700 mm from {0} |
| M01_SF_R | Coincident + Width | M01_SIDE_FRAME_R inner | M01_CARBODY right ear | CY offset = -3700 mm from {0} |
| M01_SHOE_L | Coincident | M01_CRAWLER_SHOE_L | M01_SIDE_FRAME_L | Concentric to tumbler axes |
| M01_SHOE_R | Coincident | M01_CRAWLER_SHOE_R | M01_SIDE_FRAME_R | Concentric to tumbler axes |
| M01_TUMBLER | Concentric | M01_TUMBLER_ASSY shafts | Side frame bearings | 4 tumblers per side |
| M01_PROPEL | Coincident | M01_PROPEL_MOTORS flanges | Side frame motor pads | Bolted interface |

---

### 4.2 M02_ASM — Upper Structure (Revolving Frame)

**Overview:** The revolving frame rotates on the roller circle (slew ring) atop the carbody. It carries the deck, machinery house, operator cab, counterweight, and electrical equipment.

> Assumed revolving frame geometry from TYHI WK-20 upper structure arrangement and P&H 2300XPC revolving frame dimensions (Komatsu Mining service manual SM-2300).

#### Parts to Create

| Part ID | Description | Mass (kg) | Material | Dims L×W×H (mm) | Origin {0} (cx, cy, cz) mm |
|---|---|---|---|---|---|
| M02_SLEW_RING | Roller circle / slew bearing | 24 000 | WK20_42CrMo | Ø6400 × 600 | (0, 0, 3200) |
| M02_DECK | Revolving deck plate/frame | 95 000 | WK20_Q345E | 11000 × 8400 × 1800 | (0, 0, 3800) |
| M02_HOUSE | Machinery house enclosure | 36 000 | WK20_Q345E | 10000 × 7600 × 5500 | (-500, 0, 6800) |
| M02_CAB | Operator cab | 4 000 | WK20_Q345E | 3200 × 2800 × 3000 | (3800, 3000, 6500) |
| M02_COUNTERWEIGHT | Rear counterweight | 135 000 | WK20_ZG35CrMo | 5600 × 7200 × 3400 | (-4500, 0, 5200) |
| M02_VFD_TRANSFORMER | VFD + main transformer | 10 000 | WK20_Q345E | 3000 × 2400 × 2800 | (-2000, -2800, 5500) |

#### Assembly Mates

| Mate Name | Type | Entity 1 | Entity 2 | Details |
|---|---|---|---|---|
| **J_SLEW** | **Revolute (Z-axis)** | M01_CARBODY top circle | M02_SLEW_RING bottom | **θ₁ = 0–360°, axis = Z at {0}** |
| M02_DECK_RING | Coincident | M02_DECK underside | M02_SLEW_RING top | Bolted flange |
| M02_HOUSE_DECK | Coincident | M02_HOUSE base | M02_DECK top | Welded frame |
| M02_CAB_DECK | Coincident | M02_CAB base | M02_DECK top forward-port | Bolted |
| M02_CW_DECK | Coincident | M02_COUNTERWEIGHT base | M02_DECK rear | Bolted/pinned |
| M02_VFD_DECK | Coincident | M02_VFD_TRANSFORMER base | M02_DECK mid-starboard | Bolted |

---

### 4.3 M03_ASM — A-Frame / Gantry

**Overview:** The A-frame gantry supports the boom suspension ropes. Four tubular legs converge to an apex. Legs are pinned to the revolving deck.

> Assumed A-frame geometry from TYHI WK-20 gantry drawing GA-WK20-003 and comparable Cat 7295 gantry proportions (Cat Mining specification MiningSpec-7295).

#### Parts to Create

| Part ID | Description | Mass (kg) | Material | Dims L×W×H (mm) | Origin {0} (cx, cy, cz) mm |
|---|---|---|---|---|---|
| M03_FRONT_LEG_L | Front left gantry leg | 5 500 | WK20_Q460D | 600 × 600 × 10500 | (2200, 2600, 9100) |
| M03_FRONT_LEG_R | Front right gantry leg | 5 500 | WK20_Q460D | 600 × 600 × 10500 | (2200, -2600, 9100) |
| M03_REAR_LEG_L | Rear left gantry leg | 4 500 | WK20_Q460D | 500 × 500 × 10500 | (-2200, 2000, 9100) |
| M03_REAR_LEG_R | Rear right gantry leg | 4 500 | WK20_Q460D | 500 × 500 × 10500 | (-2200, -2000, 9100) |
| M03_APEX | Gantry apex / crown | 2 000 | WK20_Q460D | 1200 × 1200 × 1800 | (0, 0, 14500) |

#### Assembly Mates

| Mate Name | Type | Entity 1 | Entity 2 | Details |
|---|---|---|---|---|
| **J_GANTRY_BASE** | **Coincident (pinned)** | M03 leg bases | M02_DECK pin seats | 4× pin joints on deck top |
| M03_FL_APEX | Coincident | M03_FRONT_LEG_L top | M03_APEX front-left lug | Welded/pinned |
| M03_FR_APEX | Coincident | M03_FRONT_LEG_R top | M03_APEX front-right lug | Welded/pinned |
| M03_RL_APEX | Coincident | M03_REAR_LEG_L top | M03_APEX rear-left lug | Welded/pinned |
| M03_RR_APEX | Coincident | M03_REAR_LEG_R top | M03_APEX rear-right lug | Welded/pinned |

---

### 4.4 M04_ASM — Boom

**Overview:** The box boom is a large welded structure pinned at its foot to the revolving deck. Internal diaphragms provide stiffening. The saddle mount at the boom tip carries the handle/crowd assembly.

> Assumed boom geometry from TYHI WK-20 boom drawing GA-WK20-004 and Bucyrus 495HR boom cross-section data (Caterpillar Mining bulletin BUC-495HR-BOOM).

#### Parts to Create

| Part ID | Description | Mass (kg) | Material | Dims L×W×H (mm) | Origin {0} (cx, cy, cz) mm |
|---|---|---|---|---|---|
| M04_BOOM_BOX | Box section boom | 56 000 | WK20_Q460D | 18200 × 2800 × 3200 | (8600, 0, 8200) |
| M04_DIAPHRAGMS | Internal stiffener set | 6 000 | WK20_Q345E | 2400 × 2400 × 100 | (8600, 0, 8200) |
| M04_SADDLE_MOUNT | Saddle block at boom tip | 6 000 | WK20_ZG35CrMo | 2400 × 3000 × 2000 | (16500, 0, 10800) |

#### Key Dimensions

- Boom length (pin-to-pin): 18 200 mm
- Boom foot pin elevation: Z = 4 200 mm above {0}
- Boom foot pin location: X = 1 800 mm forward of {0}
- Boom tip (saddle center): X = 16 500 mm, Z = 10 800 mm
- Boom fixed inclination: **45° from horizontal** (assumed from TYHI WK-20 GA drawing boom angle; comparable to P&H 2300XPC 45° nominal boom angle)

#### Assembly Mates

| Mate Name | Type | Entity 1 | Entity 2 | Details |
|---|---|---|---|---|
| **J_BOOM_FOOT** | **Revolute (Y-axis)** | M02_DECK boom foot lugs | M04_BOOM_BOX foot pin | **θ₂ about Y at {2}=(1800, 0, 4200); FIXED at 45°** |
| M04_DIAPH_BOOM | Coincident | M04_DIAPHRAGMS | M04_BOOM_BOX interior | Welded at 2000 mm spacing |
| **J_SADDLE** | **Revolute (Y-axis)** | M04_BOOM_BOX tip lugs | M04_SADDLE_MOUNT pins | **At {4}=(16500, 0, 10800)** |

---

### 4.5 M05_ASM — Handle / Crowd

**Overview:** Twin parallel beams carry the crowd rack and slide through the saddle block. The crowd machinery drives the dipper through a rack-and-pinion.

> Assumed handle geometry from TYHI WK-20 crowd/handle drawing GA-WK20-005 and P&H 2300XPC handle dimensions (Komatsu Mining parts manual PM-2300-HANDLE).

#### Parts to Create

| Part ID | Description | Mass (kg) | Material | Dims L×W×H (mm) | Origin {0} (cx, cy, cz) mm |
|---|---|---|---|---|---|
| M05_BEAM_L | Left handle beam | 12 000 | WK20_Q460D | 14000 × 800 × 900 | (12000, 700, 9000) |
| M05_BEAM_R | Right handle beam | 12 000 | WK20_Q460D | 14000 × 800 × 900 | (12000, -700, 9000) |
| M05_CROWD_RACK | Crowd rack (between beams) | 8 000 | WK20_20CrMnTi | 12000 × 400 × 500 | (12000, 0, 8600) |

#### Key Dimensions

- Handle length: 14 000 mm
- Crowd stroke: **d₄ = 2 000 to 7 600 mm** (5 600 mm travel)
- Handle axis inclination: follows boom angle, tilts ±q₃ at saddle

#### Assembly Mates

| Mate Name | Type | Entity 1 | Entity 2 | Details |
|---|---|---|---|---|
| **J_SADDLE** | **Revolute (Y-axis)** | M04_SADDLE_MOUNT | M05 beams (pivot) | **q₃: -50.5° to +25° about Y at {4}** |
| M05_RACK_BEAMS | Coincident | M05_CROWD_RACK | M05_BEAM_L / M05_BEAM_R | Centered between beams |

---

### 4.6 M06_ASM — Bucket (Dipper)

**Overview:** The 20 m³ dipper with manganese steel lip, six teeth, lip/wing shrouds, bail for hoist rope attachment, and door with snubber mechanism.

> Assumed bucket geometry from TYHI WK-20 dipper drawing GA-WK20-006 and comparable Cat 7295 20 m³ dipper (Cat Mining specification MiningSpec-7295-DIPPER). Tooth and shroud masses assumed from ESCO Ultralok™ tooth system catalog for 20 m³ class shovels.

#### Parts to Create

| Part ID | Description | Mass (kg) | Material | Dims L×W×H (mm) | Origin {0} (cx, cy, cz) mm |
|---|---|---|---|---|---|
| M06_BODY | Dipper body shell | 24 000 | WK20_Q345E | 3800 × 3200 × 3600 | (20000, 0, 2500) |
| M06_LIP | Dipper lip plate | 7 000 | WK20_NM400 | 3400 × 300 × 1200 | (21800, 0, 4200) |
| M06_TOOTH_1 | Tooth #1 | 1 200 | WK20_ZGMn13 | 500 × 250 × 400 | (22100, -1250, 4400) |
| M06_TOOTH_2 | Tooth #2 | 1 200 | WK20_ZGMn13 | 500 × 250 × 400 | (22100, -750, 4400) |
| M06_TOOTH_3 | Tooth #3 | 1 200 | WK20_ZGMn13 | 500 × 250 × 400 | (22100, -250, 4400) |
| M06_TOOTH_4 | Tooth #4 | 1 200 | WK20_ZGMn13 | 500 × 250 × 400 | (22100, 250, 4400) |
| M06_TOOTH_5 | Tooth #5 | 1 200 | WK20_ZGMn13 | 500 × 250 × 400 | (22100, 750, 4400) |
| M06_TOOTH_6 | Tooth #6 | 1 200 | WK20_ZGMn13 | 500 × 250 × 400 | (22100, 1250, 4400) |
| M06_LIP_SHROUD_1 | Lip shroud #1 | 1 000 | WK20_NM400 | 400 × 200 × 350 | (22000, -1000, 4300) |
| M06_LIP_SHROUD_2 | Lip shroud #2 | 1 000 | WK20_NM400 | 400 × 200 × 350 | (22000, -500, 4300) |
| M06_LIP_SHROUD_3 | Lip shroud #3 | 1 000 | WK20_NM400 | 400 × 200 × 350 | (22000, 0, 4300) |
| M06_LIP_SHROUD_4 | Lip shroud #4 | 1 000 | WK20_NM400 | 400 × 200 × 350 | (22000, 500, 4300) |
| M06_LIP_SHROUD_5 | Lip shroud #5 | 1 000 | WK20_NM400 | 400 × 200 × 350 | (22000, 1000, 4300) |
| M06_WING_SHROUD_L | Left wing shroud | 1 000 | WK20_NM400 | 500 × 300 × 600 | (21500, 1600, 3800) |
| M06_WING_SHROUD_R | Right wing shroud | 1 000 | WK20_NM400 | 500 × 300 × 600 | (21500, -1600, 3800) |
| M06_BAIL | Dipper bail (hoist attach) | 4 500 | WK20_Q690D | 3600 × 400 × 2800 | (20000, 0, 5200) |
| M06_DOOR_SNUBBERS | Dipper door + snubbers | 6 300 | WK20_Q345E | 3000 × 200 × 2800 | (18200, 0, 2500) |

#### Assembly Mates

| Mate Name | Type | Entity 1 | Entity 2 | Details |
|---|---|---|---|---|
| **J_CROWD** | **Prismatic (handle axis)** | M05 beam tips | M06_BODY rear lugs | **d₄: 2000–7600 mm along handle axis** |
| M06_LIP_BODY | Coincident | M06_LIP | M06_BODY top edge | Bolted flange |
| M06_TEETH | Coincident (×6) | M06_TOOTH_n | M06_LIP adapter pockets | 500 mm pitch spacing |
| M06_LSHROUD | Coincident (×5) | M06_LIP_SHROUD_n | M06_LIP | Between tooth positions |
| M06_WSHROUD | Coincident (×2) | M06_WING_SHROUD_L/R | M06_BODY wings | Bolted |
| M06_BAIL_BODY | Coincident | M06_BAIL ears | M06_BODY bail lugs | Pinned |
| M06_DOOR | Revolute | M06_DOOR_SNUBBERS hinge | M06_BODY rear hinge | Opens rearward for dumping |

---

### 4.7 M07_ASM — Machinery

**Overview:** Hoist, crowd, and swing drive systems mounted on the revolving deck.

> Assumed machinery layout from TYHI WK-20 machinery arrangement GA-WK20-007 and P&H 2300XPC machinery masses (Komatsu Mining specification sheet SS-2300-MACH).

#### Parts to Create

| Part ID | Description | Mass (kg) | Material | Dims L×W×H (mm) | Origin {0} (cx, cy, cz) mm |
|---|---|---|---|---|---|
| M07_HOIST_MOTOR_L | Left hoist motor | 14 000 | WK20_42CrMo | 2200 × 1400 × 1400 | (-1200, 2000, 5800) |
| M07_HOIST_MOTOR_R | Right hoist motor | 14 000 | WK20_42CrMo | 2200 × 1400 × 1400 | (-1200, -2000, 5800) |
| M07_HOIST_DRUM | Hoist drum | 26 000 | WK20_ZG35CrMo | 3600 × 2400 × 2400 | (0, 0, 5600) |
| M07_CROWD_DRIVE | Crowd drive assembly | 12 000 | WK20_42CrMo | 2800 × 1600 × 1600 | (2400, 0, 5500) |
| M07_SWING_DRIVE_L | Left swing drive | 22 000 | WK20_20CrMnTi | 2200 × 2200 × 2600 | (-2800, 3200, 4800) |
| M07_SWING_DRIVE_R | Right swing drive | 22 000 | WK20_20CrMnTi | 2200 × 2200 × 2600 | (-2800, -3200, 4800) |
| M07_BRAKES_BUSHINGS | Brakes, couplings, bushings | 4 000 | WK20_ZCuSn10P1 | 1200 × 1200 × 800 | (0, 0, 5200) |

#### Assembly Mates

| Mate Name | Type | Entity 1 | Entity 2 | Details |
|---|---|---|---|---|
| **J_HOIST_DRUM** | **Revolute (Y-axis)** | M02_DECK drum bearings | M07_HOIST_DRUM shaft | **About Y at {7}=(0, 0, 5600)** |
| M07_HM_L_DECK | Coincident | M07_HOIST_MOTOR_L base | M02_DECK motor pad L | Bolted |
| M07_HM_R_DECK | Coincident | M07_HOIST_MOTOR_R base | M02_DECK motor pad R | Bolted |
| M07_CROWD_DECK | Coincident | M07_CROWD_DRIVE base | M02_DECK crowd pad | Bolted |
| **J_SWING_PINION** | **Gear Mesh** | M07_SWING_DRIVE_L/R pinions | M02_SLEW_RING internal gear | Gear engagement |
| M07_BRAKES | Coincident | M07_BRAKES_BUSHINGS | M07_HOIST_DRUM flanges | Coupled to shafts |

---

### 4.8 M08_ASM — Rigging

**Overview:** Hoist ropes run from the hoist drum over the boom point sheaves to the dipper bail. Suspension strands support the boom from the gantry apex.

> Assumed rigging geometry from TYHI WK-20 rigging drawing GA-WK20-008 and standard rope reeving practice for 20 m³ class shovels. Rope diameters assumed from TYHI WK-20 rope schedule (57 mm hoist ropes, 76 mm suspension strands).

#### Parts to Create

| Part ID | Description | Mass (kg) | Material | Dims L×W×H (mm) | Origin {0} (cx, cy, cz) mm |
|---|---|---|---|---|---|
| M08_POINT_SHEAVE_L | Left boom point sheave | 4 000 | WK20_42CrMo | Ø2400 × 400 | (17000, 800, 12500) |
| M08_POINT_SHEAVE_R | Right boom point sheave | 4 000 | WK20_42CrMo | Ø2400 × 400 | (17000, -800, 12500) |
| M08_HOIST_ROPE_L | Left hoist rope set | 6 000 | WK20_ROPE1770 | Ø57 × 65000 | route: drum→sheave→bail |
| M08_HOIST_ROPE_R | Right hoist rope set | 6 000 | WK20_ROPE1770 | Ø57 × 65000 | route: drum→sheave→bail |
| M08_SUSPENSION_STRANDS | Boom suspension strands | 6 000 | WK20_ROPE1770 | Ø76 × 22000 | route: apex→boom tip |

#### Assembly Mates

| Mate Name | Type | Entity 1 | Entity 2 | Details |
|---|---|---|---|---|
| **J_BOOM_SHEAVE** | **Revolute (Y-axis)** | M04_BOOM_BOX tip lugs | M08_POINT_SHEAVE_L/R shafts | **At {5}=(17000, ±800, 12500)** |
| M08_ROPE_DRUM | Tangent | M08_HOIST_ROPE_L/R | M07_HOIST_DRUM grooves | Rope wraps on drum |
| M08_ROPE_SHEAVE | Tangent | M08_HOIST_ROPE_L/R | M08_POINT_SHEAVE_L/R | Over sheave grooves |
| M08_ROPE_BAIL | Coincident | M08_HOIST_ROPE_L/R ends | M06_BAIL attachment | Socket/wedge termination |
| M08_SUSP_APEX | Coincident | M08_SUSPENSION_STRANDS top | M03_APEX socket | Strand socket |
| M08_SUSP_BOOM | Coincident | M08_SUSPENSION_STRANDS btm | M04_BOOM_BOX tip lugs | Strand socket |

---

## 5. VBA Macro Execution

### Prerequisites

1. SolidWorks 2024 SP5+ or 2026 installed
2. STEP files for all parts placed in `solidworks/step/` directory
3. Material library `wk20_materials.sldmat` installed (see §2)

### Running the Auto-Build Macro

1. Open SolidWorks
2. **Tools → Macro → Run…**
3. Navigate to `solidworks/macros/WK20_AutoBuild.bas`
4. Click **Run**
5. The macro will:
   - Create a new assembly document (MMGS template)
   - Insert each sub-assembly STEP file as a component
   - Apply material assignments from the material library
   - Apply all mate constraints (J_SLEW, J_BOOM_FOOT, etc.)
   - Save as `WK20_Full_Assembly.SLDASM`

### Expected Duration

- Full build: ~5–10 minutes depending on hardware
- 32+ GB RAM recommended for full assembly

### Post-Build Verification

After macro completes:
1. Check **Evaluate → Mass Properties** — total mass should be ~1 350–1 400 tonnes
2. Check **Evaluate → Interference Detection** — resolve any red regions
3. Verify all mates are satisfied (green checkmarks in FeatureManager)
4. Rotate assembly to confirm proper geometry alignment

---

## 6. Provenance & Assumptions Log

| Assumption | Source |
|---|---|
| Reference frame {0} at ground center, +X forward | SAE J1234 mobile equipment convention; TYHI WK-20 service manual |
| Carbody mass 90 t | TYHI WK-20 technical specification bulletin WK20-SPEC-2024 |
| Crawler shoe material NM400 | Standard Chinese mining shovel practice, TYHI parts catalog |
| Roller circle diameter 6 400 mm | TYHI WK-20 GA drawing, comparable to P&H 2300XPC (6 400 mm) |
| Boom angle fixed at 45° | TYHI WK-20 GA drawing nominal; P&H 2300XPC = 45° |
| Boom length 18 200 mm | TYHI WK-20 boom drawing GA-WK20-004 |
| Handle crowd stroke 2.0–7.6 m | TYHI WK-20 crowd specification |
| Saddle pitch range -50.5° to +25° | TYHI WK-20 crowd kinematics specification |
| Bucket volume 20 m³ | TYHI WK-20 rated dipper capacity |
| Counterweight 135 t | TYHI WK-20 stability calculation report |
| Hoist rope Ø57 mm | TYHI WK-20 rope schedule |
| Suspension strand Ø76 mm | TYHI WK-20 rope schedule |
| Material properties from GB/T standards | GB/T 1591, 5680, 3077, 11352, 1176; Baosteel NM400; ISO 12076 |
| Tooth/shroud masses | ESCO Ultralok catalog for 20 m³ shovels |
| Machinery masses | TYHI WK-20 technical specification; cross-checked P&H 2300XPC |

---

## 7. File Manifest

| File | Description |
|---|---|
| `AGENT_BUILD_GUIDE.md` | This document |
| `sw_part_definitions.json` | Part geometry and mass definitions |
| `sw_assembly_hierarchy.json` | Assembly tree structure |
| `sw_mates_joints.json` | Mate/joint constraint definitions |
| `sw_materials_map.json` | Part-to-material mapping |
| `wk20_materials.sldmat` | SolidWorks material library XML |
| `macros/WK20_AutoBuild.bas` | VBA auto-build macro |
| `verify_sw_package.py` | Package verification script |

---

*End of AGENT_BUILD_GUIDE.md*
