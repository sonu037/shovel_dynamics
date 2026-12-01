# TYHI WK-20 (V1_AMLOHRI_2016) — SolidWorks 2024/2026 Agent Build Guide

**Document ID:** WK20-SW-BUILD-92-V1  
**Target Platform:** SolidWorks 2024 SP5+ / 2026 (MMGS Unit System)  
**Canonical Scope:** 92 BOM parts (`M01-01`..`M08-08`), 8 subassemblies (`M01`..`M08`), 34 material grades in `wk20_materials.sldmat`

---

## 1. Key Machine Envelope & Parity Targets

| Parameter | Baseline Value | Notes |
|---|---|---|
| Operating Mass (1,321 mm shoes) | **779,000 kg (779 t)** | 393 kPa ground bearing pressure; 92-part BOM total 778,988.4 kg |
| Operating Mass (1,778 mm shoes) | **792,000 kg (792 t)** | Soft-ground option, 297 kPa |
| Dipper Capacity / Payload | **20 m³ / 36 t** | 6 teeth @ 680 mm pitch, 3600 mm ZGMn13Cr2 lip |
| Single-Box Boom | **15.50 m (15,500 mm) @ 45.0 deg** | Boom point twin sheave outer rim at Z = 16.00 m (16,000 mm) |
| Twin-Beam Dipper Handle | **9.70 m eff / 11.45 m overall** | 9,700 mm effective / 11,450 mm overall; rack-and-pinion crowd d4 in [3.00, 7.65] m |
| Crawler Track Undercarriage | **10.17 m long x 7.392 m gauge** | 100 ZGMn13 shoes (50/side) |
| Tail Swing / House / Roof | **9.34 m R / 8.53 m W / 7.30 m H** | 135,000 kg ballast |

---

## 2. Coordinate Frames (`{0}..{7b}`) & Mates

All assemblies use **MMGS** (`+X` forward, `+Y` port/left, `+Z` vertically upward):

1. `{0}` **Ground Center** `(0, 0, 0) mm` — Anchors `M01-01` Carbody.
2. `{1}` **Revolving Frame** `(0, 0, 2250) mm` — Slew revolute `q1` (`360 deg`) on lower rail `M01-04` (`Z=[1840,2180]`) -> upper rail `M02-06` (`Z=[2185,2445]`, `5.0 mm` axial clearance).
3. `{2}` **Boom Foot** `(3415, 0, 3955) mm` — `M04-01` boom box fixed at `45.0 deg` elevation via foot pins `M04-04`.
4. `{3}` **Gantry Apex Equalizer** `(2000, 0, 11000) mm` — Front (`M03-01`) and rear (`M03-02`) gantry legs joined by apex beam `M03-03` & pins `M03-05`.
5. `{4}` **Shipper Shaft / Saddle** `(8365, 0, 8905) mm` — Pitch revolute `q3` + prismatic crowd `d4` (`[3000, 7650] mm`) of `M05-01` inside `M05-05`, governed by anti-two-blocking (`L_56 >= 1851 mm`, `L_rope >= 1500 mm`).
6. `{5}` **Boom Point Sheaves** `(14375, 0, 14915) mm` — Twin 2,170 mm sheaves `M08-01` on axle `M08-02`.
7. `{6}` **Dipper Wrist / Bail** `(15765, 0, 10355) mm` (nominal) — `M06-01` dipper mated to `M05-04`; hinged door `M06-12`.
8. `{7a}` **Hoist Winch Drum** `(-2000, 0, 4300) mm` — 2,500 mm drum `M07-05` driven by twin 600 kW `YJ56B1` motors `M07-01`.
9. `{7b}` **Swing Output Pinions** `(-1800, +/-1800, 2250) mm` — Twin 260 kW `YJ80A1` swing drives `M07-11..13`.

---

## 3. Subassembly Hierarchy (`WK20_TOP_ASM`)

| Subassembly | Subsystem Group | Frame | BOM Lines | Mass (kg) | STEP Import |
|---|---|---|---:|---:|---|
| `M01_ASM` | `M01_undercarriage_crawlers` | `{0}` | 16 | 224,515.9 | `cad/step/M01_undercarriage_crawlers.step` |
| `M02_ASM` | `M02_revolving_frame_house` | `{1}` | 18 | 343,036.4 | `cad/step/M02_revolving_frame_house.step` |
| `M03_ASM` | `M03_gantry` | `{3}` | 5 | 21,859.3 | `cad/step/M03_gantry.step` |
| `M04_ASM` | `M04_boom` | `{2}` | 8 | 44,111.6 | `cad/step/M04_boom.step` |
| `M05_ASM` | `M05_dipper_handle` | `{4}` | 9 | 26,443.6 | `cad/step/M05_dipper_handle.step` |
| `M06_ASM` | `M06_dipper_bucket` | `{6}` | 14 | 37,633.0 | `cad/step/M06_dipper_bucket.step` |
| `M07_ASM` | `M07_machinery_drives` | `{7a}` | 14 | 68,391.6 | `cad/step/M07_machinery_drives.step` |
| `M08_ASM` | `M08_sheaves_ropes` | `{5}` | 8 | 12,997.0 | `cad/step/M08_sheaves_ropes.step` |

---

## 4. SolidWorks Material Database (`wk20_materials.sldmat` — 34 Grades)

1. Copy `solidworks/wk20_materials.sldmat` into your SolidWorks Custom Materials directory.
2. Add the folder under **Tools -> Options -> System Options -> File Locations -> Material Databases**.
3. Apply exact `sw_material_name` from `sw_materials_map.json` (SI `kg/m^3` and `N/m^2`):

| Material ID | SW Material Name | Grade | Standard | Density (kg/m³) | E (GPa) | Yield (MPa) | UTS (MPa) |
|---|---|---|---|---:|---:|---:|---:|
| `MAT_Q345B` | `TYHI_Q345B` | Q345B | GB/T 1591-2018 (Q355B eq.) | 7850 | 206.0 | 345.0 | 510.0 |
| `MAT_Q345D` | `TYHI_Q345D` | Q345D | GB/T 1591-2018 (Q355D eq.) | 7850 | 206.0 | 345.0 | 510.0 |
| `MAT_Q345E` | `TYHI_Q345E` | Q345E | GB/T 1591-2018 (Q355E eq.) | 7850 | 206.0 | 345.0 | 510.0 |
| `MAT_Q460D` | `TYHI_Q460D` | Q460D | GB/T 16270-2009 / GB/T 1591-2018 | 7850 | 206.0 | 460.0 | 610.0 |
| `MAT_Q550D` | `TYHI_Q550D` | Q550D | GB/T 16270-2009 | 7850 | 206.0 | 550.0 | 700.0 |
| `MAT_Q690D` | `TYHI_Q690D` | Q690D | GB/T 16270-2009 | 7850 | 206.0 | 690.0 | 820.0 |
| `MAT_NM400` | `TYHI_NM400` | NM400 | GB/T 24186-2009 | 7850 | 205.0 | 1000.0 | 1250.0 |
| `MAT_NM450` | `TYHI_NM450` | NM450 | GB/T 24186-2009 | 7850 | 205.0 | 1100.0 | 1350.0 |
| `MAT_ZGMN13` | `TYHI_ZGMn13` | ZGMn13 | GB/T 5680-2010 | 7880 | 190.0 | 350.0 | 650.0 |
| `MAT_ZGMN13CR2` | `TYHI_ZGMn13Cr2` | ZGMn13Cr2 | GB/T 5680-2010 / JB/T 6404 | 7880 | 190.0 | 410.0 | 735.0 |
| `MAT_42CRMO` | `TYHI_42CrMo` | 42CrMo | GB/T 3077-2015 | 7850 | 210.0 | 930.0 | 1080.0 |
| `MAT_40CR` | `TYHI_40Cr` | 40Cr | GB/T 3077-2015 | 7850 | 208.0 | 785.0 | 980.0 |
| `MAT_20CRMNTI` | `TYHI_20CrMnTi` | 20CrMnTi | GB/T 3077-2015 | 7800 | 206.0 | 785.0 | 1080.0 |
| `MAT_ZG35CRMO` | `TYHI_ZG35CrMo` | ZG35CrMo | JB/T 6402-2018 | 7850 | 205.0 | 510.0 | 735.0 |
| `MAT_ZG30CRNIMO` | `TYHI_ZG30CrNiMo` | ZG30CrNiMo | JB/T 6402-2018 | 7850 | 205.0 | 650.0 | 850.0 |
| `MAT_ZG35SIMN` | `TYHI_ZG35SiMn` | ZG35SiMn | JB/T 6402-2018 | 7850 | 205.0 | 415.0 | 650.0 |
| `MAT_ZG40MN2` | `TYHI_ZG40Mn2` | ZG40Mn2 | JB/T 6402-2018 | 7850 | 205.0 | 375.0 | 650.0 |
| `MAT_ZCUSN10P1` | `TYHI_ZCuSn10P1` | ZCuSn10P1 | GB/T 1176-2013 | 8900 | 110.0 | 150.0 | 290.0 |
| `MAT_ZCUAL10FE3` | `TYHI_ZCuAl10Fe3` | ZCuAl10Fe3 | GB/T 1176-2013 | 7600 | 108.0 | 190.0 | 520.0 |
| `MAT_SAE660` | `TYHI_SAE660` | SAE 660 (C93200) | ASTM B505 | 8930 | 100.0 | 140.0 | 240.0 |
| `MAT_ROPE_6X36_58_1770` | `TYHI_WireRope_58_1770` | 6x36SW+IWR-58-1770 | GB/T 20118-2017 / ISO 2408 | 5204 | 110.0 | 1380.0 | 1770.0 |
| `MAT_STRAND_GALV_ASTM_A586` | `TYHI_BridgeStrand_A586` | Galv Bridge Strand Gr.1 | ASTM A586 / GB/T 20118 | 5966 | 165.0 | 1240.0 | 1570.0 |
| `MAT_ROPE_6X19_16_1770` | `TYHI_TripRope_16_1770` | 6x19S+IWR-16-1770 | GB/T 20118-2017 | 5100 | 105.0 | 1380.0 | 1770.0 |
| `MAT_CU_T2` | `TYHI_Cu_T2` | T2 Copper (C11000) | GB/T 5231-2022 | 8900 | 112.0 | 150.0 | 245.0 |
| `MAT_FR4_INSULATION` | `TYHI_FR4_Epoxy` | FR-4 Glass-Epoxy | IPC-4101 / NEMA LI 1 | 1900 | 22.0 | N/A | 310.0 |
| `MAT_Q235B_CABINET` | `TYHI_Q235B` | Q235B | GB/T 700-2006 | 7850 | 200.0 | 235.0 | 420.0 |
| `MAT_HT250` | `TYHI_HT250` | HT250 | GB/T 9439-2010 | 7200 | 115.0 | N/A | 250.0 |
| `MAT_BALLAST_HT200` | `TYHI_Ballast_HT200` | HT200 Grey Cast Iron | GB/T 9439-2010 | 7200 | 100.0 | N/A | 200.0 |
| `MAT_BALLAST_HEAVY_CONCRETE` | `TYHI_Ballast_HeavyConc` | Heavy Ballast Concrete | GB/T 50010 (C30 + Fe3O4) | 3800 | 32.0 | N/A | 3.0 |
| `MAT_MOTOR_AC_CORE` | `TYHI_Motor_AC_Core` | AC Induction Motor Assembly (Cu+Fe+Frame) | JB/T / CRRC Yongji Composite | 4500 | 160.0 | 235.0 | 400.0 |
| `MAT_TRANSFORMER_DRY` | `TYHI_Transformer_Dry` | Cast-Resin Dry Transformer Assembly | GB 1094.11 / GB/T 10228 Composite | 3600 | 95.0 | 150.0 | 250.0 |
| `MAT_VFD_CABINET_ASSY` | `TYHI_VFD_Cabinet_Assy` | S120 VFD & PLC Switchgear Cabinet Assembly | IEC 61439 / Siemens S120 Composite | 850 | 60.0 | 235.0 | 400.0 |
| `MAT_AUX_MACH_SKID` | `TYHI_Aux_Mach_Skid` | Packaged Auxiliary Machinery Skid | Industrial Skid Composite | 650 | 80.0 | 235.0 | 400.0 |
| `MAT_BALLAST_FE_CONC` | `TYHI_Ballast_Fe_Conc` | Steel-Punching + Cast-Iron Concrete Ballast | GB/T 50010 / High-Density Ballast Mix | 5000 | 45.0 | N/A | 12.0 |

---

## 5. Automated Build Execution

- **Python COM Builder (Recommended, full 92-part import + `.sldmat` assignment):**
  - Dry run: `python solidworks/macros/wk20_sw_com_autobuild.py --dry-run`
  - Live build in SolidWorks: `python solidworks/macros/wk20_sw_com_autobuild.py`
- **VBA Macro (8-subassembly quick loader):** Run `solidworks/macros/WK20_AutoBuild.bas` (`Sub Main`) via **Tools -> Macro -> Run**.
- **Zero-Warning Pre-Flight Check:** Run `python solidworks/verify_sw_package.py` before executing COM or VBA import.
