# WK-20 electrical system, and audit of the CAD dimensions and materials

Written by Claude (AI) on 2026-11-27 for project MT-189. It answers the user's request of the same day:
- go through the NCL WK-20 specification;
- use the P&H 4100 and Cat documents where they help;
- give the real input electric power, circuits, cables, sensors and actuators, ready for stress analysis;
- audit the CAD dimensions and material properties.

**Not for publication.** Many CAD values are still assumed (A).

## 0. Summary

1. **No wiring schematic of the WK-20 exists in any source we hold, and none is public.**
   - The NCL specification is one page of tables.
   - The OEM files of other machines are brochures and an operator manual, not wiring diagrams.
   - So this note gives a **system-level** circuit: the power path, drive circuits, auxiliary and control circuits, cables, sensors and actuators. Every item is tagged with its source.
   - The real wiring needs the TZ electrical drawing set from NCL Amlohri (list in section 10).
2. **The P&H 4100XPC document is a DC machine; the WK-20 is AC.**
   - The XS-3923-1 sheet is headed "Digital DC Drive Control". It lists thyristor armature converters at 600 V DC, field converters and capacitor banks for reactive power.
   - The WK-20 uses Siemens S120 AC variable-frequency drives with 690 V induction motors.
   - So P&H is used only for the house layout (collectors, HV cabinet, transformers, motor control center, brakes, air, lubrication). The drive circuits follow the AC machines (Cat 7495, Bucyrus 495HR) and the S120 structure.
   - No number from P&H, Cat or Bucyrus enters a WK-20 parameter (Audit Rule V28).
3. **For stress analysis the CAD cannot be used as it is.**
   - Its solid bodies weigh **3884 t against the specified 779 t**, and the counterweight weighs **650 t against 135 t**. The house, deck, boom and cabinets are solid blocks, not plate structures.
   - The dipper envelope is also off by about 2 m (reach -2.2 m, height of cut -1.9 m, floor radius +2.0 m).
   - Both trace to A values (sections 8 and 9).
4. **Electrical limits give the design loads, and they mostly agree with the spec.**
   - The crowd force of 745 kN is exactly the peak crowd power at the maximum crowd speed, at 92 % efficiency.
   - The hoist data disagree: the M1 hoist motor speed (762 rpm) does not fit the spec hoist speed. A 6-pole motor (508 rpm) does fit (section 7).
5. **Three new findings against the project files:**
   - the auxiliary transformer has a 690 V winding that M1 omits;
   - the hoist motor plate shows no speed, so M1's pole count is unverified;
   - several photo captions in `reference/media_asset_utilization_plan.md` describe other things (see `v04_scope_notes.md`).

Tags used below:
- **V**: NCL specification sheet, a nameplate, or a site photo or video, read for this note.
- **M1**: in `M1/scripts/shovel_params_wk20.m`, not confirmed by the spec or a photo.
- **T**: arrangement (topology) seen on an AC rope shovel (Bucyrus 495HR manual, Cat 7495 sheet) or in the house layout of the P&H 4100XPC. Never a number.
- **A**: assumed by engineering practice; to be replaced from TZ documents.
- **D**: derived here by calculation from V values.

## 1. Sources read

| Source | What it gave | Limits |
|-|-|-|
| `reference/3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications (1).docx` (NCL spec) | Supply, field switch, trailing cable, control voltage, motor powers, forces, speeds, ranges, dimensions, PLC, fieldbus, remote I/O, compressor, lubrication | One page of tables; no drawings, ratios, masses of parts or materials |
| Hoist motor plate, IMG20261009104119 (read for this note) | CRRC YJ56B1, variable-frequency three-phase induction motor, 600 kW, 690 V, 628 A, 25.4 Hz, 4850 kg, bearings NU332 / NJ320, 2016-09 | **No speed or pole count on the plate** |
| Auxiliary transformer plate, IMG20261009111026-111030 | Hainan Jinpan ZLSC-300/6.6, cast resin; 6600 V 300 kVA 26.2 A / 690 V 50 kVA 41.8 A / 415 V 250 kVA 347 A | Connection symbol not legible |
| Drum video VID20261009112113 | Drum in the house, 2 ropes up through a roof slot, large disc beside the drum, small winch | Layout only |
| TZ product page (search snippet; the page itself failed to load: certificate error) | "整流/回馈公用直流母线变频调速系统, 控制上以PLC为核心" (rectifier/regenerative common DC bus variable-frequency drive, PLC-centred). Elsewhere: "上位综合监控系统 + PLC + AFE整流回馈单元" (supervisory monitoring + PLC + AFE rectifier-regeneration unit). Power factor close to 1. | Snippet only |
| Taiyuan Daily, 2026-07-22 (baijiahao) | A 20-year-old WK-20 had its imported drive replaced by a TZ-made drive with zero-speed hold and regeneration | Model of the original drive not named; NCL's machine may differ |
| WK-35 S120 article, 中国设备工程 2021 (paywalled after the intro) | WK-35 hoist: **2 motors rigidly coupled to one gearcase, run as a synchronised pair on S120** | Sister model; topology only |
| Bucyrus 495HR manual 10213, pp. 1-21, 1-22, 1-32 (AC shovel) | Collector rings: HV phases 1-3 plus a ground ring, lightning arrestors, **propel rings carrying power back down**, low-voltage rings. Deck: two drive power transformers, power skid control cabinet, HV cabinet, auxiliary transformer, motor control centers, blowers on every motor, bearing temperature panel, fire protection panel, lube room. Air system: rotary screw compressor, receiver, **all motion brakes air-operated**, air swivel at the centre pintle | T only |
| Cat 7495 sheet AEHQ6517 (AC, scanned) | IGBT drive; automatic lube room; hoist via planetary gearbox with dual output pinions | T only |
| P&H 4100XPC XS-3923-1 (DC) | House plan: converter, transfer, reactive power, ground fault, field breaker, HV cabinet with isolators, auxiliary transformer, 120 V AC load center, motor control center, high and low voltage collectors. **Spring-set, air-release disc brake on every motor.** Profibus I/O with 24 V DC drops and open or short-circuit detection | DC drive: house layout only |

## 2. Input electric power

| Quantity | Value | Tag |
|-|-|-|
| Supply | 6.6 kV nominal (3-11 kV range), 3-phase, 50/60 Hz | V |
| Minimum short-circuit capacity at the machine | 16 MVA, which is 1.40 kA at 6.6 kV | V, D |
| Minimum supply transformer | 2000 kVA, which is 175 A at 6.6 kV | V, D |
| Power factor | ≥ 0.9 lagging (TZ: AFE drive, close to 1) | V |
| Field switch | Skid-mounted 6.6 kV vacuum circuit breaker, 150 MVA rupturing (13.1 kA at 6.6 kV) | V, D |
| Trailing cable | 300 m, 6.6 kV, 6 cores: 3 × 70 mm² power, 2 × 35 mm² earth, 1 × 35 mm² pilot; 12 kV insulation | V |
| Control circuit | 110 V, single-phase, 50 Hz, earthed neutral | V |
| PLC supply | Siemens PS 307: 24 V DC, 10 A, from 110/230 V AC | V |
| Installed motor power, rated / peak | 2970 / 3712.5 kW (all four motions) | D from V |
| Digging motions together (hoist + crowd + swing), rated / peak | 2070 / 2587.5 kW | D |
| Line current while digging, peak (motor power / 0.95 drive and motor efficiency, PF 0.95) | about 250 A at 6.6 kV; rated digging about 200 A | D |
| Propel alone, peak | 1125 kW, about 110 A at 6.6 kV | D |

Propel and digging do not run at the same time on a rope shovel, so the supply sees the digging peak (2.6 MW) at most. The specified 2000 kVA minimum transformer is below that peak. That works because the AFE drive returns energy from lowering and swing braking to the shared DC link, and the peaks last seconds.

## 3. Circuits (system level)

### 3.1 Medium-voltage power path

1. Mine substation and supply transformer (≥ 2000 kVA, ≥ 16 MVA short-circuit) [V].
2. Field switch: skid-mounted 6.6 kV vacuum breaker, 150 MVA [V]. Earth-continuity monitoring through the pilot core of the cable [pilot core V; function A, the usual mine practice].
3. Trailing cable, 300 m [V], entering a junction box on the truck frame [T].
4. Lightning (surge) arrestors, one per phase, at the truck frame [T].
5. **Collector rings at the swing centre** [T]:
   - 3 HV phase rings and 1 ground ring;
   - **propel rings** (2 motors × 3 phases), because the propel drives sit in the house and the motors in the lower works;
   - low-voltage rings (control, propel brake valves, lights, sensors in the lower works);
   - an air swivel for the propel brakes (section 6).
6. HV cabinet in the house: isolator, main breaker, earth-fault relay, surge suppression [T].
7. Two branches:
   - **Drive branch:** drive transformer(s) 6.6 kV / 690 V [needed, not photographed: A rating; T: two on the Bucyrus 495HR] → S120 Active Line Module (AFE, regenerative) [V: S120 on the spec; AFE on TZ's page] → common DC link 1050 V DC, range 675-1080 V [M1].
   - **Auxiliary branch:** auxiliary transformer ZLSC-300/6.6, 6600 / 690 / 415 V [V].

### 3.2 Drive circuits (690 V AC, one S120 Motor Module per motor) [V: S120; M1: module data]

| Motion | Motors | Rating per motor | Current per motor | Arrangement |
|-|-|-|-|-|
| Hoist | 2 | 600 kW (750 peak), 690 V, 25.4 Hz | 628 A [V, plate] | both motors on one gearcase and drum: rigidly coupled, run as a synchronised pair, as on the WK-35 [T]; spring-set air-release disc brake per motor [T] |
| Crowd | 1 | 350 kW (437.5 peak) | about 366 A [D, with the hoist plate's efficiency × power factor of 0.80] | on the boom; brake [T] |
| Swing | 2 | 260 kW (325 peak), 690 V, 53 Hz | 281 A [M1, from the swing motor plate photo; not re-read for this note] | vertical, each through a planetary gearcase to a pinion on the swing rack; brake per motor [T] |
| Propel | 2 | 450 kW (562.5 peak) | about 471 A [D] | fed down through the propel collector rings to the lower works; brake per motor [T] |
| Braking chopper and resistor | - | - | - | [A]: with an AFE most energy goes back to the supply. A chopper is often still fitted for supply loss; not confirmed |

Motor cables: shielded, symmetrical 3-core plus earth, as required for VFD motors [A]. The size follows the currents above. For example, the 628 A hoist motor needs parallel conductors (about 2 × 3 × 185 mm² Cu at 690 V) [A; replace with the TZ cable schedule].

### 3.3 Auxiliary circuits

| Supply | Loads | Tag |
|-|-|-|
| 415 V winding, 250 kVA, through a motor control center (MCC) | air compressor Ingersoll Rand UP5-18-14 [V]; lubrication pumps, double-line, PLC-monitored [V]; motor cooling blowers, one per main motor [T]; dipper trip winch motor [A, winch seen in the drum video]; cab air conditioning and heaters [A]; house pressurisation fans [T]; lights, sockets, welding outlet [A] | V/T/A |
| 690 V winding, 50 kVA | Use not documented. Likely the drive auxiliaries (cabinet fans, pre-charge) | A |
| 110 V single-phase, earthed neutral | control circuit: contactor coils, brake solenoid valves, relays, PS 307 input [V] | V |
| 24 V DC (PS 307) | PLC, ET200 I/O, sensors | V |

### 3.4 Control network

- **PLC:** Siemens S7-300 / S7-400 with CPU 319-3 PN/DP [V].
- **Fieldbus:** PROFIBUS DP at 12 Mbit/s [V]. At that rate a copper segment is limited to about 100 m, which is ample inside the machine [A, PROFIBUS rule].
- **Remote I/O:** ET200 stations in the cab, lube room, auxiliary cabinet, inverter cabinet, and upper and lower works [V]. The lower-works station is reached through the low-voltage collector rings [T].
- **Drive control:** Siemens CU320-2 units [M1], speed and torque (vector) loops in each Motor Module. The hoist pair runs as master and follower or with torque sharing [T, WK-35].
- **Supervisory monitoring** (上位综合监控系统) over the PLC [V, TZ page].

## 4. Cables

| Cable | Route | Size / type | Tag |
|-|-|-|-|
| Trailing cable | substation to truck frame | 3 × 70 + 2 × 35 earth + 1 × 35 pilot mm², 6.6 kV, 12 kV insulation, 300 m | V |
| HV, collector to HV cabinet | through the centre pintle | 6.6 kV, matched to the trailing cable | A |
| Transformer primaries | HV cabinet to transformers | 6.6 kV | A |
| Transformer secondary to ALM | inside the house | 690 V, sized for about 2.6 MW (about 2200 A total at 690 V): bus bars or parallel cables | D/A |
| DC link | ALM to Motor Modules | bus bars in the cabinet line-up | A |
| Motor cables | Motor Modules to motors (propel through rings) | shielded symmetrical VFD cable, sized from section 3.2 | A |
| Auxiliary 415 V | MCC to loads | per load | A |
| 110 V control, 24 V DC | everywhere | per I/O list | A |
| PROFIBUS DP | PLC to ET200 and drives | purple 2-wire PROFIBUS cable, ≤ 100 m per segment at 12 Mbit/s | V (bus), A (cable) |
| Encoder cables | motor to Motor Module | per S120 encoder type | A |

## 5. Sensors

| Sensor | Where | What it gives the stress analysis | Tag |
|-|-|-|-|
| Motor speed encoders | each main motor | joint speed, hence the speed of every motion | A (vector control needs speed feedback; usual on hoist and crowd) |
| Motor current and torque (inside the drive) | every Motor Module | **joint load**: rope pull, crowd force and swing torque through the gear ratios | V (drive feature; signal list in the M5 work) |
| DC link voltage, line power | ALM | energy per cycle | M1 |
| Hoist over-hoist and over-lower limits, slack-rope detection | drum and boom | load-path state | A |
| Crowd end limits (retract and extend) | crowd drive | handle travel limits | A |
| Dipper trip and door status | trip winch | door state | A |
| Brake released and applied (pressure switches) | each brake | holding loads | A (T: air brakes) |
| Air receiver pressure | air system | brake availability | T |
| Motor winding (PT100) and bearing temperatures | motors | duty and thermal limits | T (Bucyrus bearing temperature panel) |
| Transformer temperature and humidity controllers | transformer cabinets | - | V (two KS-3-2B(TH) controllers in IMG20261009111046) |
| Lubrication pressure and end-of-line switches | lube system | - | V (spec: PLC-monitored double-line system) |
| Earth fault and pilot-core earth check | HV cabinet and field switch | - | A |
| Cab master switches, foot pedals, dig / propel selector | cab | operator commands | A |

**For stress analysis, the best measured inputs are the motor torque and speed signals from the drives.** They turn into joint loads through the gear ratios, which are still priors (section 7). Strain gauges on the boom and handle (not on the machine now) would check them.

## 6. Actuators

| Actuator | Count | Tag |
|-|-|-|
| Main motors: hoist 2, crowd 1, swing 2, propel 2 | 7 | V |
| Dipper trip winch motor | 1 | A (small winch in the drum video) |
| Motion brakes: spring-set, air-released disc brake on each main motor, each with a solenoid valve | 7 | T (P&H, Bucyrus; the WK-20 has the air compressor that supplies them) |
| Air compressor (Ingersoll Rand UP5-18-14), receiver, air swivel at the centre pintle for the propel brakes | 1 set | V (compressor), T (rest) |
| Lubrication pumps, double-line, PLC-monitored | set | V |
| Cooling blowers | one per main motor | T |
| House pressurisation, cab heating and cooling, lights, signal lights | sets | T/A |

## 7. Loads for stress analysis, from the electrical limits

All forces and speeds below are V (NCL spec). The gear ratios and drum and pinion radii are M1 Table II priors, not OEM-verified.

| Motion | Spec | Check | Result |
|-|-|-|-|
| Crowd | 745 kN, 0.54 m/s | peak power 437.5 kW × 0.92 / 0.54 m/s = **745 kN** | Exact: the spec force is peak power at maximum speed. Motor speed 0.54 / 0.34 × 48.6 = 77.2 rad/s (737 rpm) = M1 base 77 rad/s. Consistent. |
| Crowd torque | | 745 kN × 0.34 m / 48.6 / 0.92 = 5.66 kN·m at the motor | 1.24 × rated (4.55 kN·m). Plausible |
| Hoist speed | 1.58 m/s | 1.58 / 0.985 × 32.4 = **52 rad/s = 496 rpm** at the motor (one rope part per line) | Synchronous speeds at 25.4 Hz: 762 (4-pole), **508 (6-pole)**, 381 (8-pole). Only 6-pole fits (2.4 % slip). **M1 uses 2 pole pairs (762 rpm), which gives 2.4 m/s rope speed and does not match the spec.** The plate shows no speed, so either the pole count or the ratio and drum radius in M1 is wrong. |
| Hoist force | 1540 kN | drum torque 1540 × 0.985 = 1517 kN·m; at the motors 1517 / 32.4 / 0.93 = 50.3 kN·m, so 25.2 kN·m per motor | 2.2 × rated at 496 rpm (11.6 kN·m). Short-time stall torque in the usual VFD range. With M1's 762 rpm it would be 3.4 × rated, which is not credible. |
| Hoist power | | 1540 kN × 1.58 m/s = 2.4 MW > 1.5 MW peak | Full force only up to about 0.9 m/s; above that, constant power. **Load cases: 1540 kN at low speed, about 880 kN at 1.58 m/s.** |
| Propel | 3734 kN drag, 1.25 km/h | 3734 kN × 0.347 m/s = 1.3 MW > 1.125 MW | Full drag force only at low speed, as expected |
| Swing | 2 × 260 kW, 30 s cycle with 90° swing | no swing ratio or inertia known | **Swing torque cannot be derived yet**: needs the swing gear ratio |
| Hoist rope | 52 mm (A) | per line 1540 / 2 = 770 kN if 2 lines carry the dipper (or 385 kN if 4); minimum breaking force of a 52 mm 6×36 IWRC rope, 1960 grade, about 0.356 × 52² × 1960 = 1.89 MN | Factor 2.45 at stall with 2 lines, 4.9 with 4. **The rope size and the reeving (2 or 4 lines; the photo shows 4 rope lines) must be settled**: they halve or double the rope load and the sheave and boom-point loads |

## 8. Dimension audit

### 8.1 V dimensions in the CAD (all measured on the built model, v04 checks file)

All 14 OEM dimensions are reproduced to within 0.5 mm:
- crawler length 10170 and width 8713;
- ground clearance 670;
- house width 8530 and height 7300;
- rear end radius 9340;
- operator eye 8450;
- boom 15500 at 45°;
- sheave diameter 2170, sheave top 16000 and front 15460;
- handle 9700.

### 8.2 Working ranges (CAD front end vs spec)

| Range | Spec (V) | CAD (A front end) | Difference |
|-|-|-|-|
| Maximum digging radius | 21.02 m | 18.82 m | **-2.20 m** |
| Maximum height of cut | 13.54 m | 11.60 m | **-1.95 m** |
| Floor level radius | 13.77 m | 15.73 m | **+1.96 m** |
| Maximum dumping radius | 17.50 m | not checked | - |
| Maximum dumping height, door open | 9.07 m | not checked | - |
| Dumping radius at maximum height | 17.30 m | not checked | - |
| Ground to operator eye | 8.45 m | 8.45 m | 0 |

The front end is controlled by four A values:
- `A_shipper_along` = 5500, an M1 estimate;
- the crowd stroke, 4200-8800;
- `A_bail_s_off`;
- the dipper offsets.

**These must be fixed before any front-end stress analysis**, because the handle and boom moments scale with them. Fitting the three spec ranges gives three equations for these unknowns. That is a well-posed fit, but it should wait for the OEM GA drawing if NCL can supply it.

### 8.3 What stress analysis needs that the CAD does not have

| Need | CAD now | Source needed |
|-|-|-|
| Boom, handle, dipper, A-frame, revolving frame, carbody: plate thicknesses, stiffeners, box sections | solid envelopes (A) | TZ structural drawings, or site measurement of plate thicknesses (ultrasonic gauge) |
| Steel grades | ASTM A36 stand-in | TZ drawings (Chinese welded machinery usually uses GB/T 1591 grades such as Q345/Q355 or higher; to be confirmed) |
| Pin diameters (foot, shipper, bail, equalizer, handle) | A | TZ parts book |
| Gear ratios (hoist, crowd, swing, propel), drum and pinion radii | M1 priors | TZ drawings or the S120 commissioning file (gear factors) |
| Hoist rope diameter, construction, breaking force; reeving | 52 mm A; 2 or 4 lines unresolved | rope certificate from the mine store |
| Component masses (dipper, handle, boom, house) | not modelled (solids) | TZ mass list |

### 8.4 Errors found in project files

| File | Item | Finding |
|-|-|-|
| `M1/scripts/shovel_params_wk20.m` | auxiliary transformer | records 6600 / 415 V only; the plate shows three windings, 6600 / 690 / 415 V (50 and 250 kVA) |
| `M1/scripts/shovel_params_wk20.m` | hoist motor `p_poles = 2`, so 762 rpm | not on the plate; 6-pole fits the spec hoist speed (section 7) |
| `M1/scripts/shovel_params_wk20.m` | S120 drive, PLC, PROFIBUS tagged V "from photos" | confirmed by the NCL spec, not by the photos named |
| `reference/media_asset_utilization_plan.md` | captions of IMG20261008113831-841, 115639-730, IMG20261009111046 and 111054; "480 rpm" for the hoist plate | the pictures show other things; the plate has no speed (see `v04_scope_notes.md`, step 3) |

## 9. Material and mass audit

### 9.1 Materials in the CAD (SolidWorks library values, read from `solidworks materials.sldmat`)

| Material (CAD) | Used for | E (GPa) | ν | ρ (kg/m³) | Yield (MPa) | Tensile (MPa) | Verdict for stress analysis |
|-|-|-|-|-|-|-|-|
| ASTM A36 Steel | all welded structure (boom, handle, house, frames, dipper body) | 200 | 0.26 | 7850 | 250 | 400 | E and ρ fine. **Yield too low if the real grade is a Chinese structural steel (Q345 class: 345 MPa or more).** Replace once TZ grades are known. Fatigue of welds is by detail category, not by grade |
| Plain Carbon Steel | keeper plates, cabinets, plinths | 210 | 0.28 | 7800 | 221 | 400 | fine for secondary parts |
| Alloy Steel | **bolts (class 10.9)**, wire ropes, swing rack, roller path, brakes | 210 | 0.28 | 7700 | 620 | 724 | **Bolts: class 10.9 is 940 MPa yield and 1040 MPa tensile, so use those. Ropes: model as cables with the rope's own axial stiffness (M1 EA), not as solid steel with E = 210 GPa** |
| AISI 4340, normalized | pins, shafts, axles, pintle | 205 | 0.32 | 7850 | 710 | 1110 | correct class. Real pins are usually quenched and tempered (higher yield; Chinese equivalent 40CrNiMoA); confirm |
| Cast Alloy Steel | teeth, adapters, shrouds, lip, shoes, tumblers, idlers | 190 | 0.26 | 7300 | 241 | 448 | class correct; real wear parts are harder (Mn steel or Cr-Mo cast). Density 7300 is low for cast steel (about 7800) |
| Cast Carbon Steel | sheaves, gearcases, drum, bail, equalizer | 200 | 0.32 | 7800 | 248 | 483 | fine as class |
| Gray Cast Iron | counterweight, motor frames | 66 | 0.27 | 7200 | - | 152 | counterweight is ballast, so only its mass matters. Motor frames: use the nameplate masses |
| Galvanized Steel | walkways, stairs, railings | 200 | 0.29 | 7870 | 204 | 357 | non-structural |
| Copper | collector rings | 110 | 0.37 | 8900 | 259 | 394 | fine |
| Glass, Rubber | cab windows, trailing cable | - | - | - | - | - | non-structural |

### 9.2 Masses: CAD (body volume × library density) vs spec and nameplates

| Group | CAD mass (t) | Real (V) | Comment |
|-|-|-|-|
| Whole machine | **3884** | **779** (1321 mm shoes) | 5 × too heavy: solid envelopes |
| Counterweight | **650** | **135** | the counterweight box is a solid of cast iron; the real one is a steel box with ballast. Scale its density or size it from 135 t |
| House, deck, cab, gantry | 1752 | - | the deck is a 1 m solid slab; the house rear and raised section are solid |
| Boom, sheaves, shipper shaft | 301 | - | solid box |
| Lower works | 570 | - | solid carbody and frames |
| Track shoes, tumblers, idlers | 136 | - | closest to real (cast parts) |
| Drives and electrical | 374 | - | solid motors and cabinets |
| Hoist motor (one) | 13.7 | **4.85** (plate) | 2.8 × |
| Swing motor (one) | 4.7 | **1.955** (M1, from the plate) | 2.4 × |
| Auxiliary transformer enclosure | 26.1 | **2.35** (M1) | 11 × |

Ground-pressure cross-check: 779 t on two 1.321 m shoes at 393 kPa (V) implies an effective bearing length of 7.36 m per crawler. The CAD's flat run between tumbler and idler centres is 8.07 m, which is consistent.

**For stress analysis**: use the CAD for geometry and joint positions only. Assign masses from the spec and nameplates as lumped masses. Build the boom, handle, dipper and revolving frame as plate (shell) models once plate thicknesses are known.

## 10. What to ask NCL Amlohri for (to get the real circuits and structure)

1. The TZ electrical drawing set for this WK-20: the 电气原理图 (circuit diagrams), the one-line diagram, the cable schedule, and the PLC I/O list.
2. The S120 commissioning files (STARTER / Startdrive project) or a parameter printout: motor data (speed, poles), gear factors, current and torque limits.
3. TZ structural drawings, or at least the plate thicknesses and steel grades of the boom, handle, dipper, A-frame and revolving frame.
4. The gear ratios of hoist, crowd, swing and propel, and the drum and pinion pitch diameters.
5. The hoist rope certificate (diameter, construction, minimum breaking force) and the reeving.
6. The component mass list (dipper, handle, boom, counterweight, house).
7. The rated speed from the swing and crowd motor plates (the hoist plate has none).

## 11. Next steps

1. Correct M1 for the three findings in 8.4. This needs the user's go-ahead: M1 is outside the CAD folder.
2. Fit the front-end A values to the three spec ranges, or replace them from the GA drawing.
3. Add the 2 × 3 propel rings and the low-voltage rings to the CAD collector, set nameplate masses on the motors, and make the counterweight 135 t.
4. Start stress analysis with lumped masses and spec loads (section 7) on a beam or shell model of the front end, while the plate data are requested.
