# WK-series and 35 m3-class literature for the WK-20 front end (2026-12-01)

Written by Claude (AI) on 2026-12-01 for project MT-189 (user request: search the literature for WK-series geometry and masses,
item 5 of the no-data plan).

Audit Rule V28 applies: these are other machines. Their values are used as **bounds and proportions only**, never as WK-20
values. The scaled numbers below are computed in `mass/mass_budget.py` (`LIT`, `lit_ranges()`).

## Sources read

| Source | Machine | Read how | Status |
|-|-|-|-|
| Bi, Wang, Wang, Yao, Hall, *Energies* 13 (2020) 3118, doi 10.3390/en13123118 (co-author from Taiyuan Heavy Industry) | WK-55, 58 m3 dipper | PDF in `papers_library/` (Tables 2-4, Figure 11 read from the rendered page) | **read** |
| Wu, Zhao, Wang, Lin, *Machines* 12 (2024) 520, doi 10.3390/machines12080520 (Taiyuan University of Technology) | unnamed shovel of 35 m3 rated capacity (fill constraint 31.5-38.5 m3 at 90-110 %) | article page in the browser: Tables 1, 3, 4 and Eqs. (8), (10)-(11) read as text; metadata checked | **read** |
| Long et al., *J. Mech. Sci. Technol.* 39 (2025), doi 10.1007/s12206-025-0502-0 | WK-35 (dynamic model only); 1:7 scale WK-55 test rig | PDF in `papers_library/` (Table 6) | **read** |
| *Machinery Design & Manufacture* 2019 no. 4, pp. 1-4 (DLUT record) | WK-55 boom | record page, abstract only | abstract only: 3.5 % mass reduction, no numbers |
| Hou, Li, Gao, Wang, *Applied Mechanics and Materials* 563 (2014) 284-287, doi 10.4028/www.scientific.net/AMM.563.284 (Jilin University; Northern Heavy Industries, Shenyang) | **WK-20 dipper** (DEM structural optimisation) | page 1 only, from a ProQuest preview the user obtained (2026-12-01) | **page 1 read**: capacity 20 m3 as designed; in-service fill coefficient about 0.6; the dipper's side-profile parameters are defined (h1-h3, a, b, theta1-3, r, r1, r2) but their values are on pages 2-4. The WK-20 is said to be "researched and developed by the P&H company"; the authors' WK-20 may be Northern Heavy Industries' version, not Taiyuan's. |
| Battelle structural-stress fatigue study of an electric shovel handle weld, *J. Mech. Strength* (2020) | not known | both record hosts unreachable | **not read** (search snippet only: 44.9 % lower weld stress with a transition plate, about 4 years 5 months life) |
| Joy/P&H patents on boom strain-gauge stress and accumulated-damage monitoring (US 9315970, 9558599, 9803342, 10119251) and boom joint loads from strain transducers (US 9328483) | P&H shovels | search results only | **not read**. Prior art for any stress-monitoring paper: they use strain gauges on the boom. |

## Values extracted

| Item | Value | Machine | Where |
|-|-|-|-|
| Handle mass | 42,514 kg | WK-55 | Bi 2020, Table 4 |
| Dipper (bucket) mass | 84,421 kg | WK-55 (58 m3) | Bi 2020, Table 4 |
| Shipper shaft height above ground (Ho) | 10.14 m | WK-55 | Bi 2020, Table 3 and Fig. 11b |
| Handle axis offset above the shaft (Hh) | 1.37 m | WK-55 | Bi 2020, Table 3 and Fig. 11b |
| Shaft radius Ro, sheave radius RT | 0.368 m, 1.11 m | WK-55 | Bi 2020, Table 3 |
| Handle length, handle mass of the 1:7 model | 1.98 m, 129.38 kg (x 7 and x 7^3: 13.9 m, 44.4 t, which agrees with Bi's 42.5 t) | WK-55 model | Long 2025, Table 6 |
| Boom length L1; length below the thrust (shipper) axis L2 | 17,678 mm; 7,010 mm, so the shaft sits at 0.397 of the boom | 35 m3 | Wu 2024, Table 1 |
| Boom foot pivot: from the swing centre S2, height S3 | 3,505 mm; 4,764 mm | 35 m3 | Wu 2024, Table 1 |
| Sheave radius r; crowd pinion pitch radius r1 | 1,296 mm; 340 mm | 35 m3 | Wu 2024, Table 1 |
| Boom plates | ribs 20 mm, top 22 mm, bottom 18 mm, side 22 mm, support panel 30 mm, lifting lug 60 mm, reinforcement 40 mm | 35 m3 | Wu 2024, Table 1 |
| Boom mass before optimisation | 34,505.6, unit not printed (kg by context) | 35 m3 | Wu 2024, Section 4.2.7, Eq. (8) and constraint g46 |
| Peak boom stress; hoist and crowd force in that analysis | 190.32 MPa; 2,126.04 kN and 862.56 kN | 35 m3 | Wu 2024, Table 4 |
| Boom material | not given | - | - |

## Scaled to the WK-20

These are ranges (LIT-scaled), not WK-20 values. Each range is widened by 15 % each way.

| Item | Scaling | Result |
|-|-|-|
| Boom girder | 35 m3 boom by length (15.5 / 17.678): L^3 23.3 t, L^2 26.5 t, by bending demand (hoist force x length) 21.9 t | 18.6-30.5 t |
| Handle | WK-55 handle by length (9.7 / 13.86): L^3 14.6 t, L^2 20.8 t | 12.4-23.9 t |
| Dipper | WK-55 dipper by capacity (20 / 58): linear 29.1 t, ^2/3 41.5 t | 24.7-47.7 t |
| Shipper shaft along the boom | 0.397 x 15.5 m | about 6.15 m |

## What it changes

1. **Shipper shaft.** The evidence lines up once the floor-level radius is set aside:
   - the 35 m3 proportion gives about 6.15 m along the boom;
   - fitting the WK-20 ranges *without* the floor-level radius gives 6.14 m (variant N2) and 6.50 m (N1);
   - the photo check gives 7.0-7.6 m (rough, +/- 1 m);
   - v04 had 5.5 m.
   - Only the floor-level radius pulls the shaft up to 8.7 m (fit A1). That would put the shaft 10.1 m up, as high as on the
     WK-55, a machine with a dipper three times bigger.
   - So the spec's floor-level radius (13.77 m) is very likely **not** "tooth tip on the floor at full crowd". It may be the
     radius of a floor the dipper can actually cut level (limited by the rope-to-handle angle), or measured to another point.
     `fit/front_end_fit.md`, variants L2, N1, N2.
2. **Front-end masses.** The literature-scaled priors (mass budget variant L0) give:
   - boom girder 24 t (19-30);
   - handle 18 t (13-23);
   - dipper 35 t (26-46);
   - handle + dipper 53 t (42-66), close to the M1 estimate of 56.5 t.
   - The base budget (B0) had boom 45 t (27-87) and handle + dipper 64 t (43-89); its plate priors were too heavy for the boom.
3. **Boom plates.** The 35 m3 boom's 18-22 mm skins and 20 mm ribs bound the WK-20 boom's plates for a shell model. They suggest
   the CAD's assumed boom plates should be checked against these.
4. **Stress level.** The 35 m3 boom reached 190 MPa in its worst case. That is a useful order-of-magnitude check for the WK-20
   stress study later, not a value to compare with.
5. **Prior art.** Strain-gauge monitoring of boom stress and damage is patented (Joy/P&H). A drive-signal-based method, with
   no strain gauges, would have to be positioned against these.

## Still to get

- Pages 2-4 of the WK-20 dipper paper (AMM 563:284-287, 2014). They hold the values of the side-profile parameters (lip,
  front-wall and back-wall heights, length, width, wall angles, radii), which are what the front-end fit still lacks. Routes:
  the library's document delivery, or the corresponding author's address printed on page 1.
- The full text of the 2019 WK-55 boom paper (plate thicknesses) and the 2020 handle-fatigue paper.
- These are ordinary literature requests, not NCL data.
