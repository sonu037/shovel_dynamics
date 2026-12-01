# TECHNICAL DATA QUESTIONNAIRE — OEM VERIFIED BENCHMARK DATASET
## CMPDI / Coal India Limited Project MT-189 | IIT/SRIC/R/AEH/2026/104
### Department of Mining Engineering, Indian Institute of Technology Kharagpur
**Status:** Pre-filled with certified data from primary OEM manuals:
1. **P&H 4100XPC Spec Sheet (XS-3923-1)** & **P&H 4100XPC Assembly Procedure Manual (XS-4222)**
2. **Bucyrus 495HR Service Manual No. 10213** & **Cat 7495 Product Specifications**

---

# PART 1: CATERPILLAR (CAT 7495 / BUCYRUS 495HR)

### 1.1 Machine Identification
* Equipment Model / Series: `[ Bucyrus 495HR / Caterpillar 7495 with Rope Crowd ]`
* Operating Weight: `[ Bucyrus 495HR: 1,219.3 tonnes (2,688,000 lbs) | Cat 7495: 1,386 tonnes (3,056,000 lbs) ]`
* Nominal Dipper Payload: `[ 109 to 120 metric tonnes (120 tons US) ]`
* Nominal Dipper Volumetric Capacity: `[ SAE Struck: 30.6 to 62.7 m³ (40 to 82 yd³) | Baseline 46 m³ (60 yd³) ]`

### 1.2 Kinematics & Principal Pin Centers
* Boom Pin-to-Pin Chord Length: `[ 20.422 m (67 ft 0 in) ]` (Bucyrus 10213 p.41)
* Boom Fixed Operating Angle: `[ 45.0 deg ]` (Bucyrus 10213 p.41)
* Boom Point Sheave Pitch Diameter: `[ 2.438 m (96 in / 243.84 cm) ]` (Bucyrus 10213 p.40)
* Shipper Shaft Sheave Pitch Diameter: `[ 1.829 m (72 in / 182.88 cm) ]` (Bucyrus 10213 p.40)
* Dipper Handle Effective Operating Stroke: `[ 10.922 m (35 ft 10 in) ]` (Bucyrus 10213 p.41)
* Dipper Handle Total Girder Length: `[ 14.326 m (47 ft 0 in) ]` (Bucyrus 10213 p.41)
* Boom Foot Pin Height Above Ground: `[ ~3.30 m to revolving frame + pintle clearance ]`
* Clearance Height @ Boom Point Sheaves: `[ 20.9 m (68 ft 6 in) ]`
* Clearance Radius @ Boom Point Sheaves: `[ 19.02 m (63 ft 1 in) ]`
* Cutting Height Maximum: `[ 18.1 m (59 ft 3 in) ]` | Cutting Radius Maximum: `[ 23.83 m (78 ft 2 in) ]`

### 1.3 Masses, Centers of Gravity & Inertia
* Boom Assembly (Bare): `[ 62,822 kg (138,500 lbs) ]` (Bucyrus 10213 p.44)
* Boom Point Sheave Assembly: `[ 3,130 kg (6,900 lbs) ]` | Shafts (2): `[ 472 kg (1,040 lbs) each ]`
* Bare Dipper Body Empty Mass: `[ 45,255 kg (99,771 lbs) | with liners: 47,717 kg (105,200 lbs) ]`
* Dipper Door Assembly: `[ 10,801 kg (23,814 lbs) ]`
* Dipper Handle Weldment (Girder): `[ 21,278 kg (46,910 lbs) ]` (Bucyrus 10213 p.45)
* Shipper Shaft: `[ 2,213 kg (4,880 lbs) ]` (Bucyrus 10213 p.44)
* Saddle Block Assembly (w/o shaft): `[ 2,313 kg (5,100 lbs) ]` (Bucyrus 10213 p.44)
* Counterweight Ballast: `[ 318,200 kg (700,000 lbs) ]` (Bucyrus 10213 p.40)
* Revolving Frame (Upper): `[ 74,162 kg (163,500 lbs) ]` (Bucyrus 10213 p.44)
* Truck Frame (Lower): `[ 86,183 kg (190,000 lbs) ]` (Bucyrus 10213 p.42)

### 1.4 Boom & Handle Structural Cross-Sections
* Boom Construction: `[ Welded impact-resistant steel twin box girder with open inspection manholes ]`
* Dipper Handle Construction: `[ One-piece, forged, seamless tubular cylindrical dipper handle ]` (Cat 7495 p.3)
* Dipper Handle Outside Diameter: `[ 86.36 cm (34.0 in) ]` (Bucyrus 10213 p.40)
* Dipper Handle Wall Thickness: `[ 7.62 cm (3.0 in nominal) ]` (Bucyrus 10213 p.40)
* Dipper Handle Area ($A_h$): `[ \pi (R_o^2 - R_i^2) = \pi (0.4318^2 - 0.3556^2) = 0.1884 m² ]`
* Dipper Handle Moment of Inertia ($I_h$): `[ \frac{\pi}{4}(R_o^4 - R_i^4) = 0.01476 m^4 ]`
* Dipper Handle Section Modulus ($Z_h$): `[ I / R_o = 0.01476 / 0.4318 = 0.03418 m³ ]`

### 1.5 Drive Motors & Electrical Systems
* Electrical Drive: `[ IGBT Acutrol Drive System ]` (Cat 7495 p.2)
* Supply Voltage: `[ 3-phase, 50/60 Hz, 7,200 V nominal (6,000V / 6,600V / 7,200V / 11,000V) ]`
* Peak Power Demand: `[ 3,737 kW ]` | Average Power Demand: `[ 934 to 1,308 kW ]`
* Hoist Motor: `[ 6,804 kg (15,000 lbs) ]` | Hoist Drum: `[ 13,925 kg (30,700 lbs) ]`
* Hoist Planetary Gearcase: `[ 11,340 kg (25,000 lbs) ]`
* Crowd Motor: `[ 1,814 kg (4,000 lbs) ]` | Crowd Drum: `[ 5,806 kg (12,800 lbs) ]`
* Swing Motors (2 used): `[ 2,087 kg (4,600 lbs) each ]` | Swing Planetary Gearcase: `[ 4,990 kg (11,000 lbs) each ]`
* Ropes:
  * Hoist: `[ 2 ropes, 69.88 mm (2-3/4 in) dia, Twin Dual, 6x37 ]`
  * Crowd: `[ 1 rope, 63.5 mm (2-1/2 in) dia, Single Dual, 6x37 ]`
  * Retract: `[ 1 rope, 63.5 mm (2-1/2 in) dia, Single Dual, 6x37 ]`
  * Suspension: `[ 4 ropes, 82.6 mm (3-1/4 in) dia, Equalized Structural Strand ]`

---

# PART 2: TAIYUAN HEAVY INDUSTRY WK-20 (TZ / NCL AMLOHRI TARGET)

> **ISOLATION GUARD:** No parameters borrowed from P&H 4100XPC or Cat 7495. Retained strictly from TYHI docx.

### 2.1 Machine Identification
* Equipment Model: **WK-20 Electric Mining Shovel**
* Operating Mine: **NCL Amlohri Opencast Project, Singrauli (Coal India Ltd.)**
* Machine Fleet Serial / Unit Identification: `[ __________________________________________________ ]`
* Operating Weight: `[ Certified: 779 / 792 tonnes for 1321 mm / 1778 mm crawlers ]`
* Struck Dipper Capacity: `[ Certified: 20 m³ (working range 16 to 34 m³) ]`
* Certified Dynamic Payload: `[ Certified: 36 tonnes ]`

### 2.2 Kinematics & Principal Pin Centers
* Boom Fixed Chord Length: `[ Certified: 15.50 m ]` (TYHI OEM Spec Sheet)
* Boom Fixed Operating Angle: `[ Certified: 45.0 deg ]` (TYHI OEM Spec Sheet)
* Boom Point Sheave Pitch Diameter: `[ Certified: 2.17 m ]` (TYHI OEM Spec Sheet)
* Dipper Handle Effective Stroke Reach: `[ Certified: 9.70 m ]` (TYHI OEM Spec Sheet)
* Shipper Shaft Crowd Pinion Pitch Radius: `[ 410 mm ]` (Study Notebook Ch 7)
* Hoist Wire Rope Diameter: `[ 52 to 64 mm twin hoist ropes ]`
* Peak Hoist Bail Pull: `[ Certified: 1,540 kN ]` (TYHI OEM Spec Sheet)
* Peak Crowd Push Effort: `[ Certified: 745 kN ]` (TYHI OEM Spec Sheet)
* Hoist Winch Gearbox Ratio: `[ 31.5 : 1 ]` | Crowd Reducer Ratio: `[ 44.8 : 1 ]`
* Counterweight Ballast: `[ Certified: 135 tonnes ]` (TYHI OEM Spec Sheet)

### 2.3 Open Site Parameters (Gaps 1–3)
* Boom / Handle Base Steel Grade (Gap 1): `[ Awaiting NCL Drawing: Q355 vs Q690 ]`
* Handle Box Girder Outer H × B, Plate Thicknesses (Gap 2): `[ Awaiting Site UT Measurement ]`
* Shipper Shaft Journal & Pinion Diameters (Gap 3): `[ Awaiting NCL Stores / Bushing ID ]`

---

# PART 3: P&H 4100XPC (CERTIFIED ULTRA-CLASS BENCHMARK)

### 3.1 Machine Identification
* Equipment Model: **P&H 4100XPC Electric Mining Shovel**
* Original Equipment Manufacturer: **P&H Mining Equipment / Joy Global / Komatsu**
* Reference Manuals: **XS-3923-1 (Specs) & XS-4222 (Assembly Procedure)**
* Working Operating Weight: `[ 1,459,200 kg (3,217,000 lbs) on 76 in shoes | 1,463,800 kg on 87 in shoes ]`
* Nominal Dipper Payload: `[ 104.3 metric tonnes (115 short tons) ]`
* Nominal Dipper Capacity: `[ SAE Struck: 58.6 m³ (77.0 yd³) | SAE 2:1: 64.8 m³ (84.7 yd³) ]`
* Rated Suspended Load: `[ 188 metric tonnes (208 short tons) ]`

### 3.2 Kinematics & Major Dimensions
* Boom Pin-to-Pin Chord Length: `[ 20.726 m (68 ft 0 in) ]` (XS-4222 p.4)
* Boom Foot Spread Width: `[ 4.242 m (13 ft 11 in) ]` (XS-4222 p.4)
* Boom Mid-Span Depth at Shipper / Gantry: `[ 2.870 m (9 ft 5 in) ]` (XS-4222 p.4)
* Dipper Handle Total Girder Length: `[ 12.471 m (40 ft 11 in) ]` (XS-4222 p.4)
* Dipper Handle Width Across Twin Legs: `[ 3.200 m (10 ft 6 in) ]` (XS-4222 p.4)
* Dipper Handle Rear-to-Shipper Distance: `[ 4.369 m (14 ft 4 in) ]` (XS-4222 p.4)
* Dipper Handle Pivot Head Height: `[ 2.311 m (7 ft 7 in) ]` (XS-4222 p.4)
* Machine Overall Width: `[ 14.4 m (47 ft 1 in) ]` | Length: `[ 15.0 m (49 ft 4 in) ]`
* Height Over Gantry: `[ 14.7 m (48 ft 3 in) ]`
* Cutting Height Maximum: `[ 16.8 m (55 ft 2 in) ]` | Cutting Radius Maximum: `[ 23.9 m (78 ft 8 in) ]`
* Floor Level Radius: `[ 16.0 m (52 ft 6 in) ]` | Dumping Height (door open): `[ 9.5 m (31 ft 0 in) ]`

### 3.3 Certified Structural Component Masses
* Bare Welded Boom: `[ 66,226 kg (146,000 lbs) ]` (Foot reaction 28,804 kg, Point reaction 37,422 kg)
* Fully Dressed Boom: `[ 112,266 kg (247,500 lbs) ]` (XS-4222 p.4)
* Boom Assembly (Shop): `[ 67,133 kg (148,000 lbs) ]` (XS-4222 Table 1 row 19)
* Boom Point Sheave Assembly: `[ 6,124 kg (13,500 lbs) ]` (XS-4222 Table 1 row 67)
* Boom Foot Pin Assembly: `[ 1,010 kg (2,226 lbs) ]` (XS-4222 Table 1 row 127)
* Dipper Handle Assembly: `[ 44,226 kg (97,500 lbs) ]` (Rear reaction 16,407 kg, Dipper reaction 27,819 kg)
* Dipper Handle Body (Packing List): `[ 45,301 kg (99,870 lbs) ]` (XS-4222 Table 1 row 23)
* Dipper Assembly (76 yd³ / 58.1 m³ Bail Type): `[ 79,380 kg (175,000 lbs) ]` (XS-4222 p.3)
* Saddle Blocks (pair): `[ 10,432 to 10,886 kg (23,000 to 24,000 lbs total / 5,216 to 5,443 kg each) ]`
* Shipper Shaft: `[ 7,530 kg (16,600 lbs) ]` (XS-4222 Table 1 row 90)
* Shipper Shaft Bushings: `[ 1,209 kg (2,665 lbs) ]` (XS-4222 Table 2)
* Shipper Shaft Pinions: `[ 2,105 kg (4,640 lbs) ]` (XS-4222 Table 1 row 59)
* Shipper Shaft Bull Gear: `[ 3,447 kg (7,600 lbs) ]` (XS-4222 Table 1 row 110)
* Hoist Drum Assembly: `[ 24,041 kg (53,000 lbs) ]` (XS-4222 Table 1 row 73)
* Hoist Gearcase Assembly: `[ 16,783 kg (37,000 lbs) ]` (XS-4222 Table 1 row 24)
* Carbody: `[ 89,493 kg (197,300 lbs) ]` (XS-4222 p.3)
* Revolving Frame w/ Sidestand: `[ 96,617 kg (213,000 lbs) ]` (XS-4222 p.3)
* Counterweight Box: `[ 43,568 kg (96,050 lbs) ]` (XS-4222 p.3)
* Counterweight Slabs Total: `[ 180,452 kg (397,840 lbs) across 7 slabs ]` (XS-4222 p.4)

### 3.4 Drive Systems & Dynamic Capacities
* Hoist Motors: `[ 2 motors, continuous 1,887 kW (2,530 hp) @ 600V | Peak 2,770 kW (3,713 hp) ]`
* Swing Motors: `[ 3 motors, continuous 1,119 kW (1,500 hp) @ 550V | Peak 1,340 kW (1,796 hp) ]`
* Crowd Motor: `[ 1 motor, continuous 537 kW (720 hp) @ 550V | Peak 530 kW (710 hp) ]`
* Propel Motors: `[ 2 motors, continuous 1,074 kW (1,440 hp) @ 550V | Peak 1,434 kW (1,922 hp) ]`
* Hoist Winch Drum Diameter: `[ 1.727 m (68 in) ]` (XS-3923-1 p.2)
* Wire Ropes:
  * Hoist Wire Rope: `[ 70 mm (2.75 in) std | 73 mm (2.87 in) opt ]`
  * Suspension Bridge Strand: `[ 102 mm (4.00 in) ]`
  * Dipper Trip Wire Rope: `[ 19 mm (0.75 in) ]`
