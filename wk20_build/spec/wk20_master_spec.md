# TYHI WK-20 Electric Rope Mining Shovel — Master Engineering Specification

**Baseline Machine:** Taiyuan Heavy Industry Co., Ltd. (TYHI / TZ) **WK-20** (NCL Amlohri 2016 Field Build, Project MT-189)
**Schema Companion:** `wk20_master_spec.json` (`v2.0.0`, Leaf-Envelope Schema)
**Date:** 2026-11-26

---

## 1. Machine Variants & Identification

| Variant ID | Designation | Operating Weight | Key Distinctions | Source |
|---|---|---:|---|---|
| `V1_AMLOHRI_2016` | NCL Amlohri 2016 Baseline | `779,000 kg` (`1321 mm`) / `792,000 kg` (`1778 mm`) | CRRC Yongji `YJ56B1` (`2x600 kW`)/`YJ80A1` (`2x260 kW`) 690 VAC, Siemens S120 VFD, `135 t` counterweight, `2.17 m` sheave, `10.17 x 8.713/9.170 m` crawlers, `9.34 m` tail swing | `[WS-1]`, `[WS-2]` |
| `V2_K1606_00SM` | TYHI `K1606.00SM` | `731,000–740,000 kg` | Domestic catalog: `2x560 kW` hoist, `2.16 m` sheave, `11.00 x 9.71 m` crawlers, `9.696 m` eff (`11.45 m` overall) handle, `8.484 m` (alt `7.80 m`) tail swing, `245 kPa`, `20.30 m` (`K1606`) / `21.02 m` (`tyhi.com`) dig R, `14.40 m` cut H, `9.10 m` dump H | `[CN-1]`, `[CN-2]`, `[CN-3]` |
| `V3_WK20A` | TYHI `WK-20A` | `792,000 kg` | Reinforced heavy-duty structural package (`36 t` nominal payload, `2x560 kW` hoist) | `[CN-3]`, `[WEB-OK-WK20A]` |
| `V4_WK20C` | TYHI `WK-20C` | `845,000 kg` | Cold-climate (`-40°C`, `Q345E`), `145 t` counterweight, `20–37 m³` (`45 t` payload), `21.50 m` max digging radius | `[WEB-1]`, `[WEB-2]` |

*Note on Dipper Handle Length Reconciliation:* Primary OEM specs report `9.70 m` effective (`9,696 mm` in `K1606.00SM`), corresponding to `11.45 m` overall (`9.70 + 1.75 m` rear saddle engagement per `ASSUMP_048`). Prior unverified `15.50 m` overall handle estimates are excluded.

---

## 2. Coordinate Frames `{0}`–`{7}` & MATLAB Mapping

Right-handed Cartesian convention (`PROJECT.md`): Origin `{0}` at ground plane on swing axis; `+X` forward (boom azimuth at slew `q1 = 0°`), `+Y` port (left), `+Z` vertically upward.

| Frame | Subsystem / Joint | Origin in `{0}` (m) | Origin in `{1}` (m) | Origin in `{0}` (mm) | Provenance |
|---|---|---|---|---|---|
| `{0}` | Lower Works / Ground Center | `(0.000, 0.000, 0.000)` | — | `(0, 0, 0)` | `[PRIMARY]` |
| `{1}` | Upper Revolving Frame | `(0.000, 0.000, 2.250)` | `(0.000, 0.000, 0.000)` | `(0, 0, 2250)` | `[ASSUMED]` (`ASSUMP_101`) |
| `{2}` | Boom Foot Pin Axis | `(3.415, 0.000, 3.955)` | `(3.415, 0.000, 1.705)` | `(3415, 0, 3955)` | `[DERIVED]` |
| `{3}` | Gantry Apex Equalizer Axis | `(2.000, 0.000, 11.000)` | `(2.000, 0.000, 8.750)` | `(2000, 0, 11000)` | `[ASSUMED]` (`ASSUMP_095`) |
| `{4}` | Shipper Shaft / Saddle Block | `(8.365, 0.000, 8.905)` | `(8.365, 0.000, 6.655)` | `(8365, 0, 8905)` | `[DERIVED]` (`ASSUMP_094`, `L_b1=7.000 m`) |
| `{5}` | Boom Point Sheave Axis | `(14.375, 0.000, 14.915)` | `(14.375, 0.000, 12.665)` | `(14375, 0, 14915)` | `[DERIVED]` |
| `{6}` | Dipper Bail / Padlock (nom.) | `(15.765, 0.000, 10.355)` | `(15.765, 0.000, 8.105)` | `(15765, 0, 10355)` | `[DERIVED]` (`q3=0°, d4=6.500 m`) |
| `{7a}` | Hoist Drum Axis | `(-2.000, 0.000, 4.300)` | `(-2.000, 0.000, 2.050)` | `(-2000, 0, 4300)` | `[ASSUMED]` (`ASSUMP_102`) |
| `{7b}` | Swing Pinion Axes (`×2`) | `(-1.800, ±1.800, 2.250)` | `(-1.800, ±1.800, 0.000)` | `(-1800, ±1800, 2250)` | `[ASSUMED]` (`ASSUMP_103`) |

### Mapping from `M1/scripts/shovel_params_wk20.m`
- Planar MATLAB origin `O_3 = [0; 0]` maps identically to Frame `{4}` Shipper Shaft `(8.365, 0.000, 8.905) m` in `{0}`: `[X_0; Y_0; Z_0] = [X_4; 0; Z_4] + [x_fwd; 0; y_up]` at `q1 = 0`.
- Reconciled updates applied here: `L_b1 = 7.000 m` (inline point sheave offset `0.000 m`), heel-datum `d4_max = 9.700 m` + tooth offset `(2.903, -1.150) m`, `58 mm` tender hoist rope, and exclusion of unverified legacy drivetrain gear ratios.
- **Coupled Anti-Two-Blocking Workspace Constraint:** Although independent actuator box bounds are `q3 in [-52.40, +26.70] deg` and `d4 in [4.20, 9.70] m`, feasible motion additionally requires coupled clearance `L_56(q3, d4) = ||p_5 - p_6(q3, d4)||_2 >= 1.851 m` (`L_rope >= 1.500 m`, strictly exceeding `r_point(1.085) + r_padlock(0.580) = 1.665 m`). The non-operational high-pitch retracted corner (`q3 = +26.70 deg`, `d4 = 7.15 m`, `L_56 = 1.219 m`) is excluded by PLC limit, while all 5 OEM operational boundary poses maintain `L_rope >= 2.529 m` (`L_56 >= 2.752 m`).

---

## 3. Working Ranges & Undercarriage Summary

| Parameter | Value | Unit | Provenance |
|---|---:|---|---|
| Dipper Capacity (SAE struck / range) | `20.0` (`16–34`) | m³ | `[PRIMARY]` |
| Rated Payload | `36,000` | kg | `[PRIMARY]` |
| Max Digging Radius | `21.02` | m | `[PRIMARY]` |
| Max Height of Cut | `13.54` | m | `[PRIMARY]` |
| Floor-Level Digging Radius | `13.77` | m | `[PRIMARY]` |
| Max Dumping Radius / Max Dump Height | `17.50` / `9.07` | m | `[PRIMARY]` |
| Dumping Radius at Max Height | `17.30` | m | `[PRIMARY]` |
| Boom Length / Angle | `15.50` @ `45.0°` | m / deg | `[PRIMARY]` |
| Boom Point Sheave Diameter / Clearance | `2.17` / `(15.46 R, 16.00 H)` | m | `[PRIMARY]` |
| Crawler Overall Length | `10.17` | m | `[PRIMARY]` |
| Crawler Width (`1321 mm` / `1778 mm`) | `8.713` / `9.170` | m | `[PRIMARY]` |
| Track Centerline Gauge / Ground Contact Length | `7.392` / `7.360` | m | `[DERIVED]` |
| Ground Pressure (`1321 mm` / `1778 mm`) | `393` / `297` | kPa | `[PRIMARY]` |

---

## 4. Electrical & Mechanical Drive Systems

- **Supply:** `6.6 kV` nominal (`3–11 kV`), 3-phase, `50/60 Hz`, `16 MVA` min short-circuit, `2,000 kVA` min supply transformer, `300 m` trailing cable (`3×70+2×35+1×35 mm²`, `12 kV` insulation), `150 MVA` field VCB, `PF >= 0.9` lag.
- **VFD & PLC:** Siemens `SINAMICS S120` (`6SL3352-1AG35-8CA1 / 8EA1`, `690 VAC` motor bus, `675–1080 VDC` link) + `SIMATIC S7-300/400 CPU 319-3 PN/DP`, `PROFIBUS DP` (`12 Mbps`), distributed `ET200` I/O, `110 VAC` control, `PS 307` (`24 VDC / 10 A`).
- **Hoist:** `2 × 600 kW` (`2 × 750 kW` peak) CRRC Yongji `YJ56B1` (`690 V`, `628 A`, `25.4 Hz`, `4,850 kg` each, bearings `NU332 ECM/C4VA301` DE / `NJ320 ECM/C4VA3091` NDE), `1,540 kN` max force, `1.58 m/s` max speed, twin `58 mm` `6×36SW+IWR-1770` ropes.
- **Crowd:** `1 × 350 kW` (`437.5 kW` peak) CRRC Yongji, `745 kN` max force, `0.54 m/s` max speed.
- **Swing:** `2 × 260 kW` (`2 × 325 kW` peak) CRRC Yongji `YJ80A1` (`690 V`, `281 A`, `53.0 Hz`, `1,955 kg` each, bearings `NU324 ECM/C3 VL0241` DE / `NU224 ECM/C3` NDE).
- **Propel:** `2 × 450 kW` (`2 × 562.5 kW` peak) CRRC Yongji, `3,734 kN` max dragging force, `1.25 km/h` max speed.
- **Auxiliary Transformer:** Hainan Jinpan `ZLSC-300/6.6` (`300 kVA`, `6600/415 V`, `2,350 kg`).

---

## 5. Reconciled Mass Budget Summary

- **1,321 mm Baseline BOM Total:** `778,988.39 kg` vs. `779,000 kg` OEM (`-0.0015%`)
- **1,778 mm Wide-Shoe Total:** `791,984.08 kg` (`+12,995.69 kg` shoe/pin delta) vs. `792,000 kg` OEM (`-0.0020%`)
- **Counterweight Ballast:** `135,000.00 kg` (exact `135,000 kg` OEM)
- **Overall Empty Machine CG (`{0}`, nominal pose):** `(-457.3, 22.7, 3951.3) mm`

## Citation & Source Legend

| Tag | Authoritative Source / Document |
|---|---|
| `[WS-1]` | `reference/3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications (1).docx` (NCL Amlohri 2016 TYHI WK-20 OEM Specification Sheet) |
| `[WS-2]` | `M1/scripts/shovel_params_wk20.m` & Oct 2026 NCL Amlohri field inspection photos (`IMG20261008*`, `IMG20261009*`: `YJ56B1`, `YJ80A1`, `S120`, `ZLSC-300/6.6`, GET & winch layout) |
| `[WS-3]` | `reference/oem_specifications/Bucyrus_495HR_Electric_Mining_Shovel_Manual_10213.pdf` (Bucyrus 495HR Technical Manual No. 10213) |
| `[WS-4]` | `reference/oem_specifications/PH_4100XPC_Operating_Specification_XS-3923-1.pdf` & `PH_4100XPC_Assembly_Procedure_XS-4222.pdf` |
| `[WS-5]` | `structural/AUDIT_unsourced_parameters_2026-11-25.md` (Project MT-189 Quarantine & Claims Audit) |
| `[CN-1]` | TYHI Technical Manual `K1606.00SM` (*WK-20 Electric Mining Shovel Mechanical Instruction Manual* & *Mechanical Maintenance Manual* §6.3.4) |
| `[CN-2]` | TYHI Official Product Brochures & Catalogs (`tyhi.com` / `tyhi.com.cn`: WK-4/10B/20/20A/20C) |
| `[CN-3]` | Chinese Construction Machinery Databases (`d1cm.com`, `cehome.com`: WK-12C, WK-20, WK-20A field/spec reports) |
| `[CN-4]` | Chinese National & Machinery Standards (`GB/T 1591-2018`, `GB/T 16270-2009`, `GB/T 24186-2009`, `GB/T 5680-2010`, `GB/T 3077-2015`, `JB/T 6402-2018`, `GB/T 1176-2013`, `GB/T 20118-2017`, `GB/T 10604-2008/2017`) |
| `[CN-6]` | TYHI CNIPA Patents (`CN109706990B`, `CN102296659A`, `CN114411842B`, `CN105649133B`, `CN103628513A`, `CN114108738B`, `CN119913946B`, `CN201455343U`) & `dlztb.com` (`K1601`/`K1602`/`K1612` spares) |
| `[CN-7]` | WK-20 Tender Wire Rope Specification (`58 mm` `6x36SW+IWR-1770`, `13.75 kg/m`, `MBF = 2,124 kN`) |
| `[CN-8]` | TYHI WK-27A Product & Procurement Archives (`okorder.com`, `scribd.com`, `zgong.com`) |
| `[CN-9]` | TYHI WK-35 / WK-55 Technical Brochures & Archives (`d1cm.com`, `21-sun.com`, `cehome.com`, `baike.com`) |
| `[REF-1]`, `[REF-PH2800]` | Komatsu / P&H Mining Equipment General Specifications (`P&H 2300XPC`, `P&H 2800XPC`) |
| `[REF-2]`, `[REF-CAT7395]`, `[REF-CAT7495]` | Caterpillar / Bucyrus Electric Rope Shovel Specalogs (`Cat 7295 AEHQ6513`, `Bucyrus 295BII`, `Cat 7395`, `Cat 7495 AEHQ6517-01`) |
| `[REF-3]` | UZTM-KARTEX / IZ-KARTEX Technical Specifications (`EKG-20K`, `EKG-18R`, `EKG-20KM`, `EKG-15` Drawing 3537 series) |
| `[WEB-1]`..`[WEB-4]`, `[WEB-OK-*]`, `[WEB-ML-*]`, `[WEB-SCR-*]` | Public OEM & Industry Archives (`tyhi.com`, `okorder.com`, `meilinbj.cn`, `scribd.com`, `timken.com`, `mobil.com`, `dlztb.com`) |
| `[LIT]`, `[LIT-1]` | Peer-reviewed literature (`Hou et al. 2014`, `Huang & Liu 2014`, `Rasuli et al. 2012/2014`, `Bi et al. 2020`, `Feng et al. 2022`, `Fu et al. 2022`, `Cheng & Zhang 2022`, `Duan et al. 2021`) |
