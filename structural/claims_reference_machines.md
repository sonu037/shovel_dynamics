# claims_reference_machines.md: Parameter ledger for reference machines C1 and C2

Created 2026-11-23. New file; nothing existing was changed.

## Rules

- **Machine C1 = Bucyrus 495HR** (rope crowd, tubular handle). **Machine C2 = P&H 4100XPC** (rack and pinion, twin-leg box handle).
- C1 and C2 are reference machines for method work only. **No value in this file may be copied or scaled into the WK-20 (Machine B) or P&H 2100 (Machine A) parameter files.** A comparison with the WK-20 is allowed only as a labelled plausibility check.
- Status codes:
  - **V**: read directly in the OEM document named in the row.
  - **D**: derived from V values; the formula is given.
  - **EST**: estimated; the method and uncertainty are given.
  - **U**: not available in any document we hold.
- Weights in the P&H documents are stated as approximate (±10 %). Bucyrus weights are given in pounds and converted here with 1 lb = 0.45359237 kg.
- The documents are copies of OEM manuals obtained from Scribd and uploaded to the project on 23 Nov 2026. Before publishing any number, cite the manual by its number and ask the manufacturer.

## Sources

| Tag | Document | Pages used |
| --- | --- | --- |
| [B1] | Bucyrus International, *495HR Electric Mining Shovel*, Manual No. 10213, Section 1, August 2003 | 1-35 (boom), 1-37 (saddle block), 1-40 (typical specifications), 1-41 (dimensions and working ranges), 1-44 and 1-45 (component weights) |
| [K1] | Caterpillar, *7495 with Rope Crowd Electric Rope Shovel Specifications*, AEHQ6517-01 (02-13) | Cross-check of C1 only. **Source is text pasted into the conversation on 23 Nov 2026; the PDF is not yet in the repo.** Archive it under `reference/` before any [K1] value is cited. |
| [K2] | Caterpillar, *Product Specifications for 7495 With Rope Crowd*, print of the cat.com product page, uploaded 23 Nov 2026 | No structural data. Its "120 t" payload is 120 US tons (109 tonnes); dipper basis 56 m³; working weight 3,056,000 lb |
| [P1] | P&H Mining Equipment, *4100XPC Electric Mining Shovel, C-Series, Digital DC Drive Control*, form **XS-3923-1** (bottom left of p. 4) | pp. 1 to 3 |
| [P2] | P&H MinePro Services, *Assembly Procedure 4100XPC*, XS-4222 | p. 3 (crawler, carbody, revolving frame, dipper and counterweight-box figure); p. 4 (boom, handle and counterweight-slab figure); pp. 6 and 8 (component lists) |

Notes on [B1]:
- Page 1-40 describes "a standard Bucyrus International, Inc. 495B IGBT Acutrol controlled machine" under a 495HR page header, and the machine on the p. 1-41 drawing (mdim1113) is stencilled "495B II". Record the machine as "495HR (text and drawing say 495B / 495B II)" until resolved.
- Page 1-41 item H prints 63 ft 1 in (= 19.23 m) beside 19.02 m, a 0.21 m inconsistency in the OEM page. The other items (B, C, D, G, I) convert consistently.

---

## Machine C1: Bucyrus 495HR

### Configuration and geometry

| Parameter | Value | Units | Source | Status | Note |
| --- | --- | --- | --- | --- | --- |
| Crowd type | Rope crowd (crowd and retract ropes) | — | [B1] 1-40 | V | |
| Dipper handle | Tube, 34 in outer diameter, 3 in nominal wall | — | [B1] 1-40 | V | Same in [K1] |
| Handle outer diameter | 0.8636 | m | [B1] 1-40 | V | |
| Handle wall thickness (nominal) | 0.0762 | m | [B1] 1-40 | V | |
| Effective handle length | 10.9 | m | [B1] 1-41 | V | Same in [K1] |
| Overall handle length | 14.3 | m | [B1] 1-41 | V | Same in [K1] |
| Boom length | 20.4 | m | [B1] 1-41 | V | Same in [K1] |
| Boom angle | 45 | deg | [B1] 1-41 | V | |
| Boom construction | Twin box girders joined at the boom point and between shipper shaft and boom feet; heavier outside skin plates; few internal diaphragms; full-penetration, UT-quality welds at main splices | — | [B1] 1-35 | V | Descriptive only |
| Boom cross-section dimensions | — | — | — | U | |
| Boom-point sheave diameter | 2.4384 | m | [B1] 1-40 | V | |
| Shipper-shaft sheave diameter | 1.8288 | m | [B1] 1-40 | V | Crowd/retract rope sheaves |
| Saddle block | Between boom girders at mid-section; pivots on manganese-bronze bushings about the shipper shaft; free-floating handle, "eliminates handle torsion" | — | [B1] 1-37 | V | Descriptive |
| Shipper-shaft position along boom | — | m | — | U | To be scaled from [B1] 1-41 drawing (see SS-01 step 0) |
| Crowd stroke (min, max) | — | m | — | U | Same |
| Boom-foot position from swing centre (x, z) | (3.38, 5.26) | m | D from [B1] 1-41 G and H | EST | Assumes clearance height is to the top of the sheave and clearance radius to its outer edge. Using the page's imperial H (63 ft 1 in = 19.23 m) gives x = 3.58 m. With [K1] values (20.87, 19.65) the result is (4.01, 5.23). Range of x across these readings: 3.38 to 4.01 m |
| Hoist rope reeving | Two hoist ropes; each runs from the drum over a boom-point sheave, through a padlock sheave and back over the boom-point sheave to the drum, so 4 rope parts carry the dipper | — | [B1] 1-36 | V | |
| Hoist rope attachment | Padlocks connect the hoist ropes to the outer edges of the dipper (no bail) | — | [B1] 1-39 | V | For C1, d₄ is measured to the padlock pin, not a bail |
| Crowd and retract rope attachment | Crowd rope half-sheave at the rear end of the handle; hydraulic rope take-up at the dipper end | — | [B1] 1-37 | V | Crowd force acts at the rear end; retract force at the front end |
| Dipper-to-handle connection | Handle pins plus adjustable pitch braces | — | [B1] 1-38 drawing, 1-45 | V | Moment-carrying connection |

### Working ranges ([B1] 1-41)

| Item | Value (m) | Status |
| --- | --- | --- |
| A Dumping height | 10.6 | V |
| A1 Dumping height at maximum radius | 8.61 | V |
| B Dumping radius, maximum | 20.34 | V |
| C Cutting height, maximum | 18.1 | V |
| D Cutting radius, maximum | 23.83 | V |
| E Radius of level floor | 17.1 | V |
| F Depth below ground level, maximum | 3.20 | V |
| G Clearance height at boom-point sheaves | 20.9 | V |
| H Clearance radius at boom-point sheaves | 19.02 | V |
| I Clearance radius at revolving frame | 9.02 | V |
| J Clearance, revolving frame to ground | 3.3 | V |
| K Height of A-frame | 13.51 | V |
| N Operator's eye level | 8.84 | V |

### Weights

| Item | lb (as printed) | kg | Source | Status |
| --- | --- | --- | --- | --- |
| Working weight with dipper | 2,688,000 | 1,219,300 (printed) | [B1] 1-40 | V |
| Dipper, 60 yd³ (46 m³) | 138,000 | 62,600 (printed) | [B1] 1-40 | V |
| Ballast | 700,000 | 318,200 (printed) | [B1] 1-40 | V |
| Boom, bare | 138,500 | 62,823 | [B1] 1-44 | V |
| Boom-point sheave assembly | 6,900 | 3,130 | [B1] 1-44 | V |
| Boom-point sheave (each of 2) | 4,230 | 1,919 | [B1] 1-44 | V |
| Saddle block assembly, without shaft | 5,100 | 2,313 | [B1] 1-44 | V |
| Shipper shaft | 4,880 | 2,214 | [B1] 1-44 | V |
| Handle weldment | 46,910 | 21,278 | [B1] 1-45 | V |
| Dipper body with liners | 105,200 | 47,718 | [B1] 1-45 | V |
| Dipper door | 23,814 | 10,802 | [B1] 1-45 | V |
| Padlock (each of 2) | 9,270 | 4,205 | [B1] 1-45 | V |
| Hoist rope, pair | 10,400 | 4,717 | [B1] 1-44 | V |
| Suspension rope (each of 4) | 2,750 | 1,247 | [B1] 1-44 | V |
| Crowd / retract rope (each of 2) | 2,100 | 953 | [B1] 1-44 | V |

**Hardware on the handle and dipper connection ([B1] 1-45).** These were missing from the first version of this ledger (fixed 23 Nov 2026).

| Item | Position (from [B1] 1-37) | lb | kg | Status |
| --- | --- | --- | --- | --- |
| Crowd take-up mechanism (includes crowd half-sheave 2,280 lb, screw rod 4,520 lb, guide 2,160 lb, worm gear and housing) | Rear end of handle | 10,500 | 4,763 | V |
| Retract spreader and stop | Front end | 2,100 | 953 | V |
| Retract take-up guide | Front end | 500 | 227 | V |
| Retract take-up cylinders (2 × 145) | Front end | 290 | 132 | V |
| Handle-to-dipper pins (2 × 430) | Front end | 860 | 390 | V |
| Pitch-brace pins (4 × 280) | Dipper connection | 1,120 | 508 | V |
| Adjustable pitch braces (2 × 2,930) | Dipper connection | 5,860 | 2,658 | V |
| Padlocks (2 × 9,270) | Dipper outer edges | 18,540 | 8,410 | V |

Handle-mounted hardware: 4,763 + 953 + 227 + 132 + 390 + 508 = **6,973 kg**, of which 4,763 kg sits at the rear end.

**Open question on the dipper weight.** Page 1-40 gives the 60 yd³ dipper as 62,600 kg. Page 1-45 gives dipper body with liners 47,718 kg plus door 10,802 kg = 58,520 kg, before teeth, adapters, shrouds, pitch braces and padlocks. Whether 62,600 kg includes the padlocks (8,410 kg) and pitch braces (2,658 kg) is not stated. SS-01 runs both bounds: 62.6 t and 62.6 + 8.41 + 2.66 + 0.51 = 74.2 t.

### Ropes ([B1] 1-40)

| Rope | Number | Diameter | Construction | Status |
| --- | --- | --- | --- | --- |
| Hoist | 2 | 69.88 mm (2 3/4 in) | Twin dual, 6×37 | V |
| Crowd | 1 | 63.5 mm (2 1/2 in) | Single dual, 6×37 | V |
| Retract | 1 | 63.5 mm (2 1/2 in) | Single dual, 6×37 | V |
| Dipper trip | 1 | 15.9 mm (5/8 in) | 6×37 | V |
| Boom suspension | 4 | 82.6 mm (3 1/4 in) | Structural strand | V |

[K1] gives 8×37 construction and a 19.1 mm trip rope: an edition difference.

### Derived handle section (D)

Inner diameter d = 0.8636 − 2 × 0.0762 = 0.7112 m.

| Quantity | Formula | Value |
| --- | --- | --- |
| Area A | π/4 (D² − d²) | 0.18850 m² |
| Second moment I | π/64 (D⁴ − d⁴) | 0.014745 m⁴ |
| Section modulus Z | I / (D/2) | 0.034148 m³ |
| Polar constant J | 2I | 0.029490 m⁴ |
| Mass per metre (ρ = 7,850 kg/m³, assumed) | ρA | 1,479.7 kg/m |
| Tube mass over 14.3 m | ρAL | 21,160 kg |

**Check:** 21,160 kg against the listed handle weldment of 21,278 kg is −0.6 %. The mass-from-section calculation agrees with the OEM weight.

### Not available for C1 (U)

Handle and dipper centres of gravity and inertias; bail and tooth offsets; maximum hoist pull and crowd force; motor ratings, gear ratios, line speeds; steel grades; weld details; boom cross-sections; nominal payload in [B1] (the [K1] sheet gives 100 t standard, up to 109 t when specified).

---

## Machine C2: P&H 4100XPC

### Configuration and performance

| Parameter | Value | Units | Source | Status | Note |
| --- | --- | --- | --- | --- | --- |
| Crowd and handle | "Twin leg dipper handle with torsion box and rack and pinion drive" | — | [P1] p. 2 | V | Same architecture class as the WK-20 and P&H 2100 |
| Nominal payload | 104.3 | t | [P1] p. 1 | V | |
| Dipper capacity, SAE struck / SAE 2:1 | 58.6 / 64.8 | m³ | [P1] p. 1 | V | |
| Rated suspended load | 188 | t | [P1] p. 1 | V | |
| Hoist motors (2), continuous / peak total | 1,887 / 2,770 | kW | [P1] p. 2 | V | Continuous at 600 V |
| Swing motors (3), continuous / peak total | 1,119 / 1,340 | kW | [P1] p. 2 | V | |
| Crowd motor (1), continuous | 537 | kW | [P1] p. 2 | V | Peak value not legible in the copy |
| Hoist drum diameter | 68 in (1.727 m) | — | [P1] p. 2 | V | |
| Hoist rope | 70 mm standard (73 mm optional) | — | [P1] p. 2 | V | |
| Suspension rope | 102 mm bridge strand | — | [P1] p. 2 | V | |
| Dipper trip rope | 19 mm | — | [P1] p. 2 | V | |

### Working ranges and overall dimensions ([P1] pp. 1 and 3)

| Item | Value (m) | Status |
| --- | --- | --- |
| Height of cut | 16.8 | V |
| Radius of cut | 23.9 | V |
| Dumping height, door open (bail-type dipper) | 9.5 | V |
| Floor level radius | 16.0 | V |
| Tail swing radius | 9.8 | V |
| Operator eye level | 10.1 | V |
| Overall width / length / height over gantry | 14.4 / 15.0 / 14.7 | V |
| Width of crawlers / length of crawlers | 10.5 / 11.7 | V |

### Weights ([P2], approximate ±10 %; kg as printed)

| Item | lb | kg | Source | Status |
| --- | --- | --- | --- | --- |
| Boom, bare | 146,000 | 66,226 | [P2] p. 4 figure | V |
| Boom, fully dressed (boom point assembly, crowd machinery, rope guide, trip machinery, catwalks) | 247,500 | 112,266 | [P2] p. 4 figure | V |
| Bare boom hitch loads, foot end / point end | 63,500 / 82,500 | 28,804 / 37,422 | [P2] p. 4 figure | V |
| Boom assembly (component list) | 148,000 | 67,133 | [P2] p. 6 component list | V; differs from the 146,000 lb on the p. 4 figure by 2,000 lb |
| Boom overall length (as dimensioned) | 68 ft 0 in | 20.73 m | [P2] p. 4 figure | V |
| Dipper handle (figure) | 97,500 | 44,226 | [P2] p. 4 figure | V |
| Dipper handle (component list) | 99,870 | 45,301 | [P2] component list | V |
| Handle overall length / width across legs | 40 ft 11 in / 10 ft 6 in | 12.47 m / 3.20 m | [P2] p. 4 figure | V |
| Handle centre of gravity from front lifting point | 14 ft 4 in | 4.36 m | [P2] p. 4 figure | V |
| Handle lifting loads, rear / front | 36,170 / 61,330 | 16,407 / 27,819 | [P2] p. 4 figure | V |
| Saddle block (each of 2) | 11,500 or 12,000 | 5,216 or 5,443 | [P2] pp. 6 and 8 (two revisions of the list) | V |
| Shipper shaft | 16,600 | 7,530 | [P2] pp. 6 and 8 | V |
| Shipper shaft gear | 7,600 | 3,447 | [P2] p. 6 | V |
| Shipper shaft pinions | 4,610 | 2,091 | [P2] p. 6 | V |
| Boom foot pin assembly | 2,226 | 1,010 | [P2] pp. 6 and 8 | V |
| Boom point sheave assembly | 13,500 | 6,124 | [P2] pp. 6 and 8 | V |
| Hoist cable (each of 2) | 6,240 | 2,830 | [P2] pp. 6 and 8 | V |
| Dipper, 76 yd³ (58.1 m³) bail type, "typical values only" | 175,000 | 79,380 | [P2] p. 3 figure | V |

### Derived checks (D)

- Handle lifting span = 44,226 × 4.36 / 16,407 = **11.75 m**, consistent with the 12.47 m overall length.
- Bare boom centre of gravity lies at 37,422 / 66,226 = **0.565** of the hitch span from the foot-end hitch. The hitch span is not dimensioned (U).

### Not available for C2 (U)

Handle and boom cross-sections and plate thicknesses; boom angle and boom-foot, shipper-shaft and sheave coordinates (to be read from the metric-grid drawing on [P1] p. 1, EST ±0.3 m); gear ratios; line speeds; maximum hoist pull and crowd force; steel grades; weld details.

---

## Literature values not used

Frimpong & Li (2007, P&H 4100A) give boom 164,000 kg, handle 65,800 kg and dipper 24,500 kg. For the same machine class [P2] gives boom 66,226 kg bare (112,266 kg dressed), handle 44,226 to 45,301 kg and dipper 79,380 kg. The machines differ in generation, but the dipper differs more than threefold. Frimpong & Li masses are not used as benchmark inputs.
